"""Exercise the resolved crafting menu, blueprints and 5x5 drill in Factorio.

python -B tools/tests/industry_layout_check.py --factorio PATH --temp-root TEMP
"""

import argparse
import json
from pathlib import Path
import shutil
import tempfile

from line_check import run


HERE = Path(__file__).resolve().parent
MOD = HERE.parents[1] / "mod"
PROBE = "er-layout-check"

# The sprite definition is data-stage only. The level also mines a deposit at
# the corner so a correctly configured preview alone cannot make the test pass.
DATA_CHECK = """
local drills = data.raw["mining-drill"]
local drill, reference = drills["er-mechanical-drill"], drills["electric-mining-drill"]
local actual = assert(drill.radius_visualisation_picture, "Missing drill coverage preview")
local native = assert(reference.radius_visualisation_picture)
assert(actual.filename == native.filename and actual.width == native.width and actual.height == native.height,
  "Coverage preview is different from the native drill")
"""


def verify(exe, root, preset, locale):
    info = json.loads((MOD / "info.json").read_text(encoding="utf-8"))
    mods = root / "mods"
    probe = mods / PROBE
    profile = root / "profile"
    scenario = profile / "scenarios" / PROBE
    scenario.mkdir(parents=True)
    shutil.copyfile(HERE / "industry_layout.lua", scenario / "control.lua")
    shutil.copytree(MOD, mods / info["name"])
    probe.mkdir()
    manifest = dict(name=PROBE, title="Crafting layout checks", author="ER",
                    version=info["version"], factorio_version=info["factorio_version"],
                    dependencies=["base", info["name"]])
    (probe / "info.json").write_text(json.dumps(manifest), encoding="utf-8")
    (probe / "data-final-fixes.lua").write_text(DATA_CHECK, encoding="utf-8")
    enabled = {"base": True, info["name"]: True, PROBE: True,
               "recycler": preset != "base", "quality": preset != "base", "elevated-rails": preset == "space", "space-age": preset == "space"}
    listing = [{"name": name, "enabled": on} for name, on in enabled.items()]
    (mods / "mod-list.json").write_text(json.dumps({"mods": listing}), encoding="utf-8")
    cfg = root / "config.ini"
    cfg.write_text("[path]\nread-data=__PATH__executable__/../../data\n"
                   f"write-data={profile.as_posix()}\n[general]\nlocale={locale}\n"
                   "[other]\ncheck-updates=false\n", encoding="utf-8")
    log = run(exe, root, "layout", [
        "-c", cfg, "--mod-directory", mods, "--test-scenario", scenario.name,
        "--check-unused-prototype-data", "--test-ticks", 900,
    ])
    if "[ER-LAYOUT] PASS" not in log:
        raise SystemExit("Layout test did not finish")
    for line in log.splitlines():
        if "[ER-LAYOUT]" in line:
            print(preset, line, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", required=True, type=Path)
    parser.add_argument("--temp-root", required=True, type=Path)
    parser.add_argument("--preset", choices=("base", "quality", "space", "all"), default="all")
    parser.add_argument("--locale", choices=("zh-CN", "en"), default="zh-CN")
    args = parser.parse_args()
    exe = args.factorio.resolve(strict=True)
    parent = args.temp_root.resolve(strict=True)
    if not parent.is_dir() or parent.is_relative_to(MOD):
        parser.error("Choose an existing test directory outside the mod")
    presets = ("base", "quality", "space") if args.preset == "all" else (args.preset,)
    for preset in presets:
        with tempfile.TemporaryDirectory(dir=parent, prefix=f"er-layout-{preset}-") as directory:
            verify(exe, Path(directory), preset, args.locale)


if __name__ == "__main__":
    main()
