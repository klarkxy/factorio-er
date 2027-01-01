"""Create isolated native freeplay saves and verify ground industry in a companion mod."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MOD = "engineering-revolution"
PROBE = "er-line-check"


def configure(root, src, preset, scene):
    mods = root / "mods"
    probe = mods / PROBE
    profile = root / "profile"
    profile.mkdir(parents=True)
    shutil.copytree(HERE / "line", probe)
    if src.is_file() and src.suffix == ".zip":
        shutil.copyfile(src, mods / src.name)
    else:
        shutil.copytree(src, mods / MOD)
    (probe / "info.json").write_text(json.dumps(dict(
        name=PROBE, title="Ground line verification", version="1.0.0",
        factorio_version="2.1", author="ER", dependencies=["base", MOD]
    )), encoding="utf-8")
    (probe / "scene.lua").write_text(f'return "{scene}"\n', encoding="utf-8")
    names = ["base", "recycler", "quality", "elevated-rails", "space-age", MOD, PROBE]
    enabled = {"base", MOD, PROBE}
    if preset != "base":
        enabled.update(("recycler", "quality"))
    if preset == "space":
        enabled.update(["space-age", "elevated-rails"])
    (mods / "mod-list.json").write_text(json.dumps(
        {"mods": [dict(name=n, enabled=n in enabled) for n in names]}), encoding="utf-8")
    cfg = root / "config.ini"
    cfg.write_text(f"[path]\nread-data=__PATH__executable__/../../data\nwrite-data={profile}\n"
                   "[general]\nlocale=zh-CN\n[other]\ncheck-updates=false\n"
                   "[graphics]\nfull-screen=false\n", encoding="utf-8")
    return ["-c", str(cfg), "--mod-directory", str(mods)]


def run(exe, work, tag, args):
    log = work / (tag + ".log")
    with log.open("wb") as stream:
        p = subprocess.run([str(exe), *map(str, args)], cwd=work, stdout=stream,
                           stderr=subprocess.STDOUT, timeout=900,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                           env={**os.environ, "SteamAppId": "427520", "SteamGameId": "427520"})
    out = log.read_text(encoding="utf-8", errors="replace")
    for row in out.splitlines():
        if "[LINE]" in row or "Test passed at tick" in row:
            print(row, flush=True)
    if p.returncode or "Error " in out or (("--test-save" in args or "--test-scenario" in args) and "Test passed at tick" not in out):
        raise SystemExit(f"{tag} did not pass ({p.returncode})\n{out[-2200:]}")
    return out


def orbit_checkpoint(exe, work, flags, source, name):
    """2.1.28 ignores auto_save in --test-save. Use a private, local map writer."""
    import secrets
    import time
    import zipfile

    # Keep both the fresh map and the first checkpoint immutable on server exit.
    clone = work / f"{name}-input.zip"
    shutil.copyfile(source, clone)
    target = work / "profile" / "saves" / f"{name}.zip"
    target.parent.mkdir(exist_ok=True)
    ready = work / "profile" / "script-output" / f"{name}.ready"
    settings = work / "checkpoint-settings.json"
    settings.write_text(json.dumps({
        "name": "ER checkpoint", "description": "Local test", "tags": [],
        "visibility": {"public": False, "lan": False}, "auto_pause": False,
        "autosave_interval": 0, "require_user_verification": False,
        "game_password": secrets.token_hex(24), "max_players": 1,
    }), encoding="utf-8")
    log = work / f"save-{name}.log"
    cmd = [exe, *flags, "--server-settings", settings, "--bind", "127.0.0.1:0",
           "--start-server", clone]
    with log.open("wb") as stream:
        p = subprocess.Popen(list(map(str, cmd)), cwd=work, stdout=stream, stderr=subprocess.STDOUT,
                             stdin=subprocess.PIPE, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                             env={**os.environ, "SteamAppId": "427520", "SteamGameId": "427520"})
        try:
            deadline = time.monotonic() + 360
            while p.poll() is None and time.monotonic() < deadline:
                if ready.is_file() and zipfile.is_zipfile(target):
                    break
                time.sleep(0.25)
        finally:
            # A dedicated server stays alive after saving. Only stop our own
            # temporary writer. A fresh --test-save process must load the ZIP.
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    p.kill()
                    p.wait()
            # A closed input stream during startup is an engine error on Linux.
            # Keep the dedicated writer's pipe open through shutdown.
            p.stdin.close()
    out = log.read_text(encoding="utf-8", errors="replace")
    if "Error " in out or not ready.is_file() or not zipfile.is_zipfile(target):
        raise SystemExit(f"Missing or invalid checkpoint {target}\n{out[-2200:]}")
    print(f"Checkpoint {target}", flush=True)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True, help="Directory for new, unique run folders")
    parser.add_argument("--preset", choices=["base", "quality", "space"], default="base")
    parser.add_argument("--mode", choices=["freeplay", "orbit", "research", "industrial", "capture", "tour"], default="freeplay")
    parser.add_argument("--mod", type=Path, default=ROOT / "mod", help="Local source folder or player zip")
    parser.add_argument("--shot", choices=["ground", "orbit", "lineup"], default="ground")
    parser.add_argument("--movie", action="store_true", help="Save a PNG every two game ticks")
    parser.add_argument("--orbit-endurance", action="store_true",
                        help="Also run twelve automatic launches from ground stock in orbit mode")
    parser.add_argument("--industrial-soak", action="store_true", help="Run an hour at 60 UPS after changing the heat source")
    parser.add_argument("--industrial-recovery", action="store_true",
                        help="Set aside any starter shafts and heat pipes and rebuild them from natural deposits")
    args = parser.parse_args()
    if (args.industrial_soak or args.industrial_recovery) and args.mode != "industrial":
        parser.error("--industrial-soak and --industrial-recovery require --mode industrial")
    if args.orbit_endurance and args.mode != "orbit":
        parser.error("--orbit-endurance requires --mode orbit")
    if args.mode in ("orbit", "research") and args.preset == "space":
        parser.error("Orbit checks cover the base or quality ground victory only.")
    exe = args.factorio.resolve(strict=True)
    args.out.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix=args.mode + "-" + args.preset + "-", dir=args.out)).resolve()
    print(work, flush=True)
    flags = configure(work, args.mod.resolve(strict=True), args.preset, args.mode)

    ticks = 2100 if args.shot == "orbit" else 940
    if args.mode == "capture":
        camera = work / "mods" / PROBE / "camera.lua"
        camera.write_text(f'return {{scene="{args.shot}",record={str(args.movie).lower()},ticks={ticks}}}\n',
                          encoding="utf-8")

    def create(opts, name):
        save = work / (name + ".zip")
        run(exe, work, name, opts + ["--create", save, "--map-gen-seed", 427520])
        return save

    def check(opts, save, name, ticks):
        return run(exe, work, name, opts + ["--test-save", save, "--test-arg", name, "--test-ticks", ticks])

    save = create(flags, "fresh")
    check(flags, save, "freeplay", 300)
    if args.mode == "research":
        check(flags, save, "research", 130000)
    if args.mode == "tour":
        run(exe, work, "sandbox", flags + ["--test-scenario", MOD+"/er-sandbox",
                                          "--test-arg", "tour", "--test-ticks", "12000"])
    if args.mode == "orbit":
        check(flags, save, "twin", 40000)
        if args.orbit_endurance:
            check(flags, save, "endurance", 135000)
        # Run from a fresh save with a player, then from both intermediate
        # saves. The second save must itself descend from the first one.
        for mark in ("assembly", "launched"):
            check(flags, save, mark, 40000)
            save = orbit_checkpoint(exe, work, flags, save, mark)
        check(flags, save, "repeat", 40000)
    if args.mode == "industrial":
        name = "industrial-recovery" if args.industrial_recovery else "industrial"
        if args.industrial_soak:
            name += "-soak"
        out = check(flags, save, name, 340000 if args.industrial_soak else 50000)
        marker = " SOAK PASS " if args.industrial_soak else " PASS "
        if not any("[LINE]" in row and marker in row for row in out.splitlines()):
            raise SystemExit(f"{name} ended without its production summary. See {work / (name + '.log')}")
    if args.mode == "capture":
        check(flags, save, "preflight", ticks+15)
        expected = 12 + ((ticks-60)//2 if args.movie else 0)
        run(exe, work, "capture", flags + ["--benchmark-graphics", save, "--benchmark-ticks", ticks+15,
                                          "--window-size", "1280x720"])
        path = work / "profile" / "script-output" / "ground"
        images = list(path.glob("**/*.png"))
        print(f"{len(images)} in-game images", flush=True)
        if not (path/"finished.txt").is_file() or len(images) != expected:
            raise SystemExit(f"Incomplete client capture (expected {expected} frames)")
        for file in images:
            with file.open("rb") as f:
                f.seek(-8, 2)
                if f.read(4) != b"IEND":
                    raise SystemExit(f"Truncated frame {file}")


if __name__ == "__main__":
    main()
