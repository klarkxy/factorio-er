"""Select the ground-game subset of a completed headless capture; keep the engine values."""
import argparse
import json
from pathlib import Path


def validate_trial(raw, tier, trial):
    """Check every phase against both its five-second recipe and the force's total debits."""
    phases = trial["transitions"]
    if trial["tier"] != tier or len(phases) != 3:
        raise ValueError(f"Missing or misplaced trial tier {tier}")
    # on_tick in the scenario can observe the mod's settlement one tick later.
    lag = phases[0]["first_draw"] - 60
    if lag not in (0, 1):
        raise ValueError(f"Unexpected observer lag for tier {tier}")
    total = {}
    for index, trace in enumerate(phases):
        key = f"er-joint-trial-t{tier}-p{index + 1}"
        start = index * 3600
        if trace["recipe"] != key or trace["tick"] != (start + lag if index else 0):
            raise ValueError(f"Unexpected phase transition for {key}")
        if (trace["draws"] != 60 or trace["first_draw"] != start + 60 + lag
                or trace["last_draw"] != start + 3600 + lag):
            raise ValueError(f"Unexpected settlement timing for {key}")
        recipe = raw["recipes"][key]
        expected = {name: qty * trace["draws"] / recipe["seconds"] for name, qty in recipe["ins"].items()}
        if trace["consumed"] != expected:
            raise ValueError(f"Official withdrawals do not match the recipe for {key}")
        for name, qty in trace["consumed"].items():
            total[name] = total.get(name, 0) + qty
    if trial["elapsed"] != phases[-1]["last_draw"] or total != trial["consumed"]:
        raise ValueError(f"Official cumulative statistics disagree with the trace for tier {tier}")


def validate_capture(raw):
    """Use the same checks on fresh exports and when loading the offline data."""
    if raw.get("schema") != 2 or "space-age" in raw["mods"] or "quality" in raw["mods"]:
        raise ValueError("Expected a base-game capture of schema 2")
    if raw["rpm_cap"] != 0 or raw["step"] != 15 or raw["peaceful"]:
        raise ValueError("Expected default ER settings and a non-peaceful map")
    if raw.get("wins") != 3 or len(raw["trials"]) != 3:
        raise ValueError("Capture must finish exactly the three standard trials")
    for tier, trial in enumerate(raw["trials"], 1):
        validate_trial(raw, tier, trial)
    steam = raw["techs"]["er-steam-power"]
    if steam.get("trigger") or not steam["packs"] or steam["seconds"] <= 0:
        raise ValueError("Steam power must be captured as research with a card cost")
    if raw["warmup"] != 600 or raw["window"] != 10800 or len(raw["benches"]) != 21:
        raise ValueError("Expected all 21 production lines and the full capture window")
    totals = {}
    for name, line in raw["benches"].items():
        samples = line["samples"]
        products = raw["recipes"][line["recipe"]]["outs"]
        if len(samples) != 3 or len(products) != 1:
            raise ValueError(f"Incomplete production trace for {name}")
        sums = totals.setdefault(next(iter(products)), [0, 0, 0])
        for i, count in enumerate(samples):
            if type(count) is not int or count < 0 or (count == 0) != (name == "matrix_5"):
                raise ValueError(f"Unexpected output on {name} in window {i + 1}")
            sums[i] += count
    if raw["production"] != totals:
        raise ValueError("Collected items disagree with the game's per-window production statistics")


def normalize(raw):
    validate_capture(raw)
    techs = raw["techs"]
    todo = [k for k in techs if k.startswith("er-")]
    todo.extend(("advanced-oil-processing", "stone-wall", "gun-turret", "automation-2",
                 "electric-mining-drill", "steam-power", "research-speed-3"))
    selected = {}
    while todo:
        key = todo.pop()
        if key in selected:
            continue
        row = dict(techs[key])
        row["pre"] = sorted(row["pre"])
        row["unlock"] = sorted(row["unlock"])
        selected[key] = row
        todo.extend(row["pre"])
    unlocked = {item for row in selected.values() for item in row["unlock"]}
    recipes = {k: v for k, v in raw["recipes"].items()
               if (k in unlocked or v["start"]) and not k.startswith("parameter-")
               and not k.endswith("-barrel")}
    for row in selected.values():
        row["unlock"] = [k for k in row["unlock"] if k in recipes]
    data = {**raw, "recipes": recipes, "techs": selected,
            "machines": {k: v for k, v in raw["machines"].items() if k in recipes}}
    validate_capture(data)
    return data


def encode(data):
    # One line per tech or recipe keeps balance edits easy to review in a diff.
    def dump(value):
        return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"))

    groups = []
    for key, value in sorted(data.items()):
        if key in ("recipes", "techs", "machines", "benches", "production"):
            rows = ",\n".join("    " + dump(k) + ": " + dump(v) for k, v in sorted(value.items()))
            text = "{\n" + rows + "\n  }"
        elif key == "trials":
            text = "[\n    " + ",\n    ".join(map(dump, value)) + "\n  ]"
        else:
            text = dump(value)
        groups.append("  " + dump(key) + ": " + text)
    return "{\n" + ",\n".join(groups) + "\n}\n"


def check_snapshot(actual, filename):
    expected = json.loads(Path(__file__).with_name(filename).read_text(encoding="utf-8"))
    changed = sorted(key for key in set(actual) | set(expected)
                     if key not in actual or key not in expected or actual[key] != expected[key])
    if changed:
        raise ValueError(f"{filename} differs in {', '.join(changed)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path, help="The scenario's script-output/er-balance.json")
    parser.add_argument("output", nargs="?", type=Path, help="Write a new normalized JSON file")
    parser.add_argument("--check", action="store_true", help="Compare against baseline.json without writing")
    parser.add_argument("--maps", type=Path, help="Also compare fresh er-map-samples.json against maps.json")
    args = parser.parse_args()
    if args.check == bool(args.output):
        parser.error("Specify an output file or --check")
    if args.maps and not args.check:
        parser.error("--maps requires --check")
    try:
        data = normalize(json.loads(args.capture.read_text(encoding="utf-8")))
        if args.check:
            check_snapshot(data, "baseline.json")
            if args.maps:
                check_snapshot(json.loads(args.maps.read_text(encoding="utf-8")), "maps.json")
            print("Matched baseline.json" + (" and maps.json" if args.maps else ""))
        else:
            with args.output.open("x", encoding="utf-8", newline="\n") as stream:
                stream.write(encode(data))
    except (OSError, KeyError, ValueError, TypeError) as exc:
        parser.error(f"Cannot verify capture: {exc}")
    print(f"{len(data['techs'])} technologies, {len(data['recipes'])} recipes, "
          f"{len(data['benches'])} lines, {len(data['production'])} products, "
          f"{data['wins']} completed trials")
