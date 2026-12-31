"""Check drivetrain work in Factorio 2.1, keeping logs and actual benchmark saves.

python3 -B tools/tests/shaft_check.py --factorio /path/to/factorio --out /path/to/temp
Add --layout grid --cells 256 --runs 3 for a connected, benchmarked factory.
Use --layout rows for isolated lines, or --layout idle / reconnect for controls.
With --compare-mod /path/to/reference --runs 2, time reference, candidate,
candidate, reference on one save. --cycles 900 adds one simulated hour.
The balance suite provides inputs and removes output, never writes craft progress.
"""

import argparse
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import statistics
import subprocess
import tempfile
import time
import zipfile


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MOD = "engineering-revolution"


def configure(work, args, source):
    mods = work / "mods"
    profile = work / "profile"
    scenario = profile / "scenarios" / "er-shaft"
    scenario.mkdir(parents=True)
    (profile / "saves").mkdir()
    script = "shaft_balance.lua" if args.layout == "balance" else "shaft_scale.lua"
    shutil.copyfile(HERE / script, scenario / "control.lua")
    (scenario / "layout.lua").write_text(
        f'return {{name = "{args.layout}", cells = {args.cells}, cycles = {args.cycles}}}\n',
        encoding="utf-8")
    shutil.copytree(source, mods / MOD)
    enabled = {
        "base": True,
        "quality": args.preset != "base",
        "elevated-rails": args.preset == "space",
        "space-age": args.preset == "space",
        MOD: True,
    }
    listing = [dict(name=name, enabled=value) for name, value in enabled.items()]
    (mods / "mod-list.json").write_text(json.dumps({"mods": listing}), encoding="utf-8")
    config = work / "config.ini"
    config.write_text(
        "[path]\nread-data=__PATH__executable__/../../data\n"
        f"write-data={profile.as_posix()}\n[other]\ncheck-updates=false\n",
        encoding="utf-8",
    )
    return [args.factorio, "-c", config, "--mod-directory", mods]


def execute(cmd, work, label, *options, benchmark=False):
    path = work / f"{label}.log"
    with path.open("wb") as stream:
        result = subprocess.run(
            [*cmd, *map(str, options)], stdout=stream, stderr=subprocess.STDOUT,
            cwd=ROOT, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            timeout=1800,
        )
    log = path.read_text(encoding="utf-8", errors="replace")
    for line in log.splitlines():
        if any(word in line for word in ("Factorio ", "[SHAFT]", "Test passed at tick", "updates in", "avg:")):
            print(line, flush=True)
    complete = ("Performed " in log and "avg:" in log) if benchmark else (
        "[SHAFT] PASS" in log and "Test passed at tick" in log)
    if result.returncode != 0 or not complete:
        raise SystemExit(f"{label} incomplete, exit={result.returncode}, see {path}\n{log[-2000:]}")
    return log


def checkpoint(cmd, work):
    # --test-scenario in 2.1.28 silently ignores game.auto_save. A loopback-only
    # server writes an actual mid-run save. No LAN listing or remote players.
    config = work / "server.json"
    config.write_text(json.dumps({
        "name": "ER shaft checkpoint", "description": "Local test", "tags": [],
        "visibility": {"public": False, "lan": False}, "auto_pause": False,
        "autosave_interval": 0, "require_user_verification": False,
        "game_password": secrets.token_hex(24), "max_players": 1,
    }), encoding="utf-8")
    target = work / "profile" / "saves" / "shaft.zip"
    log = work / "checkpoint.log"
    with log.open("wb") as stream:
        server = subprocess.Popen(
            [*cmd, "--server-settings", config, "--bind", "127.0.0.1:0",
             "--start-server-load-scenario", "er-shaft"],
            cwd=ROOT, stdin=subprocess.DEVNULL if os.name == "nt" else subprocess.PIPE,
            stdout=stream, stderr=subprocess.STDOUT,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
        try:
            limit = time.monotonic() + 240
            while server.poll() is None and time.monotonic() < limit:
                if zipfile.is_zipfile(target):
                    break
                time.sleep(0.25)
        finally:
            if server.poll() is None:
                try:
                    if server.stdin is None:
                        # The Windows binary closes its input handle when launched
                        # without a console. Only stop our private checkpoint writer.
                        server.terminate()
                    else:
                        server.stdin.write(b"/quit\n")
                        server.stdin.flush()
                    server.wait(timeout=10)
                except (subprocess.TimeoutExpired, OSError):
                    server.kill()
                    server.wait()
            if server.stdin is not None:
                server.stdin.close()
    trace = log.read_text(encoding="utf-8", errors="replace")
    if "Error " in trace or not zipfile.is_zipfile(target):
        raise SystemExit(f"Failed to save {target}.\n{trace[-1800:]}")
    return target


def summarize(log, args, work):
    averages = [float(t) for t in re.findall(r"avg:\s*([\d.]+)\s*ms", log)]
    checksums = re.findall(r"^\s*checksum:\s*(\d+)", log, re.MULTILINE)
    if len(averages) != args.runs or len(checksums) != args.runs or len(set(checksums)) != 1:
        raise SystemExit("Incomplete or differing benchmark runs")
    # --benchmark-verbose uses nanoseconds and starts counting at zero on
    # each load. The saved tick is 180. Offset 15 excludes 30/60-tick work.
    samples, updates, changes = [], [], []
    for line in log.splitlines():
        if line.startswith("tick,"):
            script_column = line.split(",").index("scriptUpdate")
        elif re.match(r"^t\d+,", line):
            fields = line.split(",")
            tick = int(fields[0][1:]) + 181
            ms = int(fields[script_column]) / 1e6
            samples.append(ms)
            if tick % 30 == 15:
                updates.append(ms)
            if args.layout == "reconnect" and tick % 120 == 0:
                changes.append(ms)
    if len(samples) != args.runs * args.ticks:
        raise SystemExit("Missing per-tick measurements")
    data = {
        "checksum": checksums[0],
        "whole_update_means_ms": averages,
        "all_scripts_mean_ms": statistics.mean(samples),
        "all_scripts_median_at_offset_15_ms": statistics.median(updates),
        "all_scripts_median_on_link_change_ms": statistics.median(changes) if changes else None,
    }
    (work / "timings.json").write_text(json.dumps(data, indent=2), encoding="utf-8")
    print(f"Mean update {statistics.mean(averages):.3f} ms ({args.runs} runs, {args.ticks} ticks each)")
    print(f"All scripts, median on tick 15 of 30: {statistics.median(updates):.3f} ms")
    if changes:
        print(f"All scripts, median on link change: {statistics.median(changes):.3f} ms")
    return data


def compare_factories(args, save, candidate, reference):
    # Alternate order within pairs. Keep every individual log and use the very
    # same save, including construction order, ore seed and the native buffers.
    setups = [reference, candidate] if reference else [candidate]
    traces, logs = {}, {}
    flags = ["--benchmark", save, "--benchmark-ticks", args.ticks,
             "--benchmark-verbose", "wholeUpdate,scriptUpdate", "--benchmark-consistency"]
    for folder, cmd in setups:
        trace = execute(cmd, folder, "resume", "--test-save", save, "--test-ticks",
                        12000 + args.cycles * 240, "--test-arg", "resume")
        if f"tick={450 + args.cycles * 240} layout={args.layout} cells={args.cells} " not in trace:
            raise SystemExit("Replay checkpoint does not match --layout, --cells or --cycles.")
        traces[folder] = [s.split("[SHAFT] ")[1] for s in trace.splitlines() if "[SHAFT] tick=" in s]
        logs[folder] = []
    runs = 1 if reference else args.runs
    for i in range(args.runs if reference else 1):
        for folder, cmd in (reversed(setups) if i % 2 else setups):
            label = f"benchmark-{i+1}" if reference else "benchmark"
            log = execute(cmd, folder, label, *flags, "--benchmark-runs", runs, benchmark=True)
            logs[folder].append(log)
    results = []
    for folder, _ in setups:
        print(folder, flush=True)
        results.append(summarize("\n".join(logs[folder]), args, folder))
    if reference:
        if traces[reference[0]] != traces[candidate[0]] or results[0]["checksum"] != results[1]["checksum"]:
            raise SystemExit("Production or benchmark checksum changed. Compare both sets of logs.")
        print("Matching factory readings and engine checksum.")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--factorio", required=True, type=Path)
    cli.add_argument("--out", required=True, type=Path, help="Parent of a unique test profile")
    cli.add_argument("--mod", type=Path, default=ROOT / "mod", help="Source mod directory")
    cli.add_argument("--compare-mod", type=Path, help="Alternate scale runs against this source mod")
    cli.add_argument("--preset", choices=("base", "quality", "space"), default="base")
    cli.add_argument("--layout", choices=("balance", "grid", "rows", "idle", "reconnect"), default="balance")
    cli.add_argument("--cells", type=int, default=128, help="Number of factory cells for scale runs")
    cli.add_argument("--ticks", type=int, default=1800, help="Ticks per benchmark run")
    cli.add_argument("--runs", type=int, default=3)
    cli.add_argument("--cycles", type=int, default=0,
                     help="Extend the resumed factory test by this many 240-tick cycles")
    cli.add_argument("--save", type=Path, help="Replay a matching scale checkpoint instead of creating one")
    args = cli.parse_args()
    args.factorio = args.factorio.resolve(strict=True)
    args.mod = args.mod.resolve(strict=True)
    args.out = args.out.resolve()
    if args.compare_mod:
        args.compare_mod = args.compare_mod.resolve(strict=True)
    if args.out.is_relative_to(args.mod) or args.out.is_relative_to(ROOT) or (
            args.compare_mod and args.out.is_relative_to(args.compare_mod)):
        cli.error("Choose a temporary directory outside the source tree.")
    if not (1 <= args.cells <= 4096 and args.ticks >= 120 and args.runs > 0):
        cli.error("Need 1..4096 cells, at least 120 ticks and positive runs.")
    if args.cycles < 0 or (args.layout == "balance" and (args.cycles or args.save or args.compare_mod)):
        cli.error("Use non-negative --cycles, --save and --compare-mod only with factory scale tests.")
    args.out.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix=f"shaft-{args.layout}-", dir=args.out))
    print(work, flush=True)
    (work / "options.json").write_text(json.dumps(vars(args), default=str, indent=2), encoding="utf-8")
    cmd = configure(work, args, args.mod)
    if args.layout == "balance":
        execute(cmd, work, "scenario", "--test-scenario", "er-shaft", "--test-ticks", 12000)
        save = checkpoint(cmd, work)
        execute(cmd, work, "resume", "--test-save", save, "--test-ticks", 12000, "--test-arg", "resume")
        return
    reference = None
    if args.compare_mod:
        ref_work = work / "reference"
        reference = (ref_work, configure(ref_work, args, args.compare_mod))
    if args.save:
        save = args.save.resolve(strict=True)
    elif reference:
        save = checkpoint(reference[1], reference[0])
    else:
        save = checkpoint(cmd, work)
    compare_factories(args, save, (work, cmd), reference)


if __name__ == "__main__":
    main()
