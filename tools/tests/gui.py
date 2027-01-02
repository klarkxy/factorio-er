"""Run the standalone GUI scenario against an isolated copy of the current mod."""

import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parents[1] / "mod"
MARKER = "[ER-GUI] PASS"


def run(args, directory):
    mods = directory / "mods"
    data = directory / "data"
    scenario = data / "scenarios" / "er-gui-tests"
    scenario.mkdir(parents=True)
    shutil.copyfile(HERE / "gui.lua", scenario / "control.lua")

    # A snapshot avoids writing to the checkout or reusing an installed mod.
    name = json.loads((MOD / "info.json").read_text(encoding="utf-8"))["name"]
    shutil.copytree(MOD, mods / name)
    enabled = {
        "base": True,
        "recycler": bool(args.dlc or args.quality_only),
        "quality": bool(args.dlc or args.quality_only),
        "elevated-rails": bool(args.dlc),
        "space-age": bool(args.dlc),
        name: True,
    }
    listing = [{"name": key, "enabled": value} for key, value in enabled.items()]
    (mods / "mod-list.json").write_text(json.dumps({"mods": listing}), encoding="utf-8")
    config = directory / "config.ini"
    config.write_text(
        "[path]\nread-data=__PATH__executable__/../../data\n"
        f"write-data={data.as_posix()}\n[general]\nlocale={args.locale}\n"
        "[other]\ncheck-updates=false\n",
        encoding="utf-8",
    )
    command = [
        args.factorio, "-c", str(config), "--mod-directory", str(mods),
        "--test-scenario", scenario.name, "--test-ticks", "900",
    ]
    result = subprocess.run(
        command, cwd=directory, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        timeout=180, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )
    saved = data / "factorio-current.log"
    log = (saved.read_text(encoding="utf-8", errors="replace") if saved.is_file()
           else result.stdout.decode("utf-8", errors="replace"))
    # An early exit or a tick limit must never count as a completed test.
    if result.returncode or MARKER not in log:
        print("\n".join(log.splitlines()[-30:]))
        raise SystemExit(f"GUI regression did not complete (Factorio exit {result.returncode})")
    for line in log.splitlines():
        if "[ER-GUI]" in line:
            print(line)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", default="factorio", help="Factorio 2.1 executable")
    parser.add_argument("--locale", choices=["zh-CN", "en"], default="zh-CN")
    preset = parser.add_mutually_exclusive_group()
    preset.add_argument("--quality-only", action="store_true", help="Enable only the Quality optional mod")
    preset.add_argument("--dlc", action="store_true", help="Enable all Space Age dependencies")
    parser.add_argument("--temp-root", type=Path, help="Existing parent for a unique test directory")
    args = parser.parse_args()
    executable = shutil.which(args.factorio)
    if not executable:
        parser.error("Pass the executable path with --factorio or put factorio on PATH.")
    args.factorio = str(Path(executable).resolve())
    root = (args.temp_root or Path(tempfile.gettempdir())).resolve()
    if not root.is_dir() or root.is_relative_to(MOD):
        parser.error("Choose an existing temporary directory outside mod/.")
    with tempfile.TemporaryDirectory(prefix="erpanel-gui-", dir=root) as temp:
        run(args, Path(temp))


if __name__ == "__main__":
    main()
