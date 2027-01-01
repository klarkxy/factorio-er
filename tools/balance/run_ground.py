"""Export the loaded ground tree and measure real cold smelting.

The test uses a new private profile under --out and never reads personal
saves or the player's mod directory. Requires Factorio 2.1 and Python 3.10+.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from ground import GATE, Factory, progression, study

HERE = Path(__file__).resolve().parent
MOD = "engineering-revolution"


def run(exe, work, mod, mode, level):
    directory = work / mode
    profile = directory / "profile"
    scene = profile / "scenarios" / level
    mods = directory / "mods"
    if not mods.exists():
        mods.mkdir(parents=True)
        if mode != "vanilla":
            if mod.is_dir():
                shutil.copytree(mod, mods / MOD)
            else:
                shutil.copyfile(mod, mods / mod.name)
    shutil.copytree(HERE / level, scene)
    enabled = {"base"}
    if mode != "vanilla":
        enabled.add(MOD)
    if mode in ("quality", "space"):
        enabled.update(("recycler", "quality"))
    if mode == "space":
        enabled.update(("space-age", "elevated-rails"))
    names = ["base", "recycler", "quality", "elevated-rails", "space-age", MOD]
    (mods / "mod-list.json").write_text(json.dumps({
        "mods": [{"name": k, "enabled": k in enabled} for k in names]
    }), encoding="utf-8")
    cfg = directory / "config.ini"
    cfg.write_text("[path]\nread-data=__PATH__executable__/../../data\n"
                   f"write-data={profile}\n[other]\ncheck-updates=false\n", encoding="utf-8")
    log = directory / f"{level}.log"
    ticks = 216100 if level == "measure" else 10
    with log.open("wb") as stream:
        result = subprocess.run(
            [str(exe), "-c", str(cfg), "--mod-directory", str(mods), "--check-unused-prototype-data",
             "--test-scenario", level, "--test-ticks", str(ticks)], cwd=directory,
            env={**os.environ, "SteamAppId": "427520", "SteamGameId": "427520"},
            stdout=stream, stderr=subprocess.STDOUT, timeout=1800,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    output = log.read_text(encoding="utf-8", errors="replace")
    if result.returncode or "Test passed at tick" not in output:
        raise RuntimeError(f"Check {log}\n{output[-1400:]}")
    file = "iron.json" if level == "measure" else "industry.json"
    return json.loads((profile / "script-output" / file).read_text(encoding="utf-8"))


def check(condition, message):
    if not condition:
        raise ValueError(message)


def check_iron(base, er):
    def amounts(report, line):
        rows = report[line]["checkpoints"]
        check([x["plates"] for x in rows] == [1, 10, 100, 1000], f"{line} incomplete")
        return rows
    old, new = amounts(base, "starter"), amounts(er, "starter")
    long, central = amounts(er, "long"), amounts(er, "central")
    check(er["one-coal"]["done"]["plates"] >= base["one-coal"]["done"]["plates"] >= 1,
          "Starter network no longer gives at least one stone furnace coal's worth of plates")
    check(new[0]["seconds"] <= 10 and new[1]["seconds"] < old[1]["seconds"],
          "A cold short branch is too slow to start")
    for i in (2, 3):
        check(new[i]["seconds"] < old[i]["seconds"] and new[i]["coal"] <= old[i]["coal"],
              "First line loses throughput or fuel economy at scale")
    check(long[0]["seconds"] > new[0]["seconds"] and long[0]["coal"] > new[0]["coal"],
          "Pipe length should affect startup")
    check(abs((long[3]["seconds"]-long[2]["seconds"]) - (new[3]["seconds"]-new[2]["seconds"])) <= 1,
          "A moderately long line should sustain a single hearth after charging")
    check(central[3]["seconds"] < new[3]["seconds"] and central[3]["coal"] < new[3]["coal"],
          "Industrial furnace must improve sustained throughput and fuel economy")
    paused = er["interrupt"]
    check(abs(paused["idle"]["coal"] - paused["restock"]["coal"]) < 1e-4
          and paused["done"]["seconds"] - paused["restock"]["seconds"] < 20,
          "Empty line consumes fuel at equilibrium or fails to resume")
    m = er["mining"]
    check(m["producing"]["plates"] >= 65 and m["removed"] == 100
          and m["paused"]["plates"] == m["blocked"]["plates"] == 100,
          "Wind drill failed to feed or block on a real destination")
    check(m["paused"]["demand"] == 0 and
          abs(m["blocked"]["coal"] - m["paused"]["coal"]) < 1e-4
          and m["resumed"]["plates"] >= 135 and m["resumed"]["demand"] > 0,
          "Blocked drill did not shed load, or failed to restart")


def check_route(data, result):
    tree = data["tech"]
    check(len(progression(data)) == 22, "Review the structural change to the launch route")
    q = result["queue"][0]
    last = {"er-aerospace-structures", "er-rocket-propulsion", "er-launch-complex"}
    late = sum(row["cards"] for row in q["stages"] if row["tech"] in last)
    check(2*late < sum(q["cards"].values()), "Three final projects consume half the ground curriculum")
    check(result["standard"]["raw"]["iron-ore"] > result["precision"]["raw"]["iron-ore"],
          "Lathe no longer pays back before the first launch")
    check(tree[GATE]["count"] <= 5 and data["recipes"]["er-card-mechanical"]["seconds"] <= 5,
          "First hand-crafted logistics research regressed")
    for item in ("er-firebox", "er-basic-smelter"):
        recipe = data["recipes"][item]
        check(recipe["start"] and recipe["inputs"] == {"stone": 5}
              and "crafting" in recipe["categories"], "Lost kit cannot be rebuilt from stone")
    straight, refined = result["science"], result["science_cracking"]
    check(straight["solids"] == refined["solids"] and
          straight["raw"]["crude-oil"] > refined["raw"]["crude-oil"] > 0 and
          straight["raw"]["water"] < refined["raw"]["water"],
          "Cracking should conserve ore and trade water for crude")
    check(sum(n["cards"] for n in q["stages"]) == sum(q["cards"].values()) and
          sum(q["cards"].values()) == sum(sum(n["cards"].values()) for n in straight["stages"]),
          "Lab demand and workshop orders disagree")
    check(result["queue"][3]["elapsed_s"] < result["queue"][2]["elapsed_s"],
          "Additional card capacity no longer improves the eight-lab plan")
    # Check a repeat flight from carried inventory; do not charge the site twice.
    f = Factory(data)
    f.plan()
    before = f.book.operations.copy()
    f.order({"er-launch-pad-part": data["parts"], "er-orbital-payload": 1})
    check(f.book.operations["er-rocket-stage"] - before["er-rocket-stage"] == data["parts"]
          and f.book.operations["er-launch-pad"] == 1, "Unexpected flight budget")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", type=Path, required=True)
    parser.add_argument("--mod", type=Path, default=HERE.parents[1] / "mod")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--preset", choices=("base", "quality", "space"), default="base")
    parser.add_argument("--flights", type=int, default=1)
    parser.add_argument("--skip-iron", action="store_true", help="Only export and price the research and launch route")
    args = parser.parse_args()
    exe = args.factorio.resolve(strict=True)
    mod = args.mod.resolve(strict=True)
    args.out.mkdir(exist_ok=True, parents=True)
    work = Path(tempfile.mkdtemp(prefix="ground-", dir=args.out.resolve()))
    print(work, flush=True)
    data = run(exe, work, mod, args.preset, "industry")
    result = study(data, args.flights)
    check_route(data, result)
    if not args.skip_iron:
        base = run(exe, work, mod, "vanilla", "measure")
        er = run(exe, work, mod, args.preset, "measure")
        check_iron(base, er)
        result["iron"] = {"stone": base, "engineering": er}
    (work / "budget.json").write_text(json.dumps(result, indent=2, sort_keys=True), encoding="utf-8")
    print("Ground route passed", result["standard"]["raw"])


if __name__ == "__main__":
    main()
