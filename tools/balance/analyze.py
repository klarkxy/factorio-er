"""Recalculate ground-game budgets and conditional timelines. Python 3.10+, standard library."""
import argparse
from collections import Counter
import json
from math import ceil, isfinite
from pathlib import Path

from economy import ACCEL, BASELINE, CORE, DATA, INFINITE, MATRIX, ORES, PACKS, ROUTES, WIN, Economy


DEFAULT_PLANS = ((100, 35, 5, .60, 1, 3), (20, 7, 1, .80, 3, 10))


def divide(counts, by):
    return {k: v / by for k, v in counts.items()}


def ramp(db, hours, start, reserve, uptime, wheels, labs, magazines=0):
    if not all(isfinite(x) for x in (hours, start, reserve, uptime, magazines)) or not (
            0 < uptime <= 1 and hours > start + reserve and start >= 0 and reserve >= 0
            and labs >= 1 and wheels >= 1 and magazines >= 0):
        raise ValueError("Use positive labs, wheels and active time, 0 < uptime <= 1 and nonnegative inputs")
    budget, packs, seconds = db.campaign()
    a, b = db.t[ACCEL], db.t[WIN]
    trial = db.trial(1)
    fixed = trial["items"][DATA]
    demand = packs[DATA] + fixed
    if a["count"] + b["count"] != packs[DATA] or a["packs"][DATA] != 1 or b["packs"][DATA] != 1:
        raise ValueError("The two-stage data schedule changed, re-evaluate gates")
    minutes = (hours - start - reserve) * 60 * uptime
    aim = demand / minutes
    speed = db.rate("shaft") * wheels
    lab_a, lab_b = (60 * labs / tech["seconds"] for tech in (a, b))
    # No stock before the particle gate. Other packs keep pace. Only data and research
    # overlap here. Setup and reserve cover structures, trial stock, final run and debugging.
    pre = max(a["count"] / speed, a["count"] / lab_a)
    post = max((b["count"] + fixed) / speed, b["count"] / lab_b)
    productive_h = (pre + post) / 60
    peak = max(min(lab_a, speed), min(lab_b, speed))
    remaining = max(0, minutes - pre)
    trial_ceiling = max(0, min(remaining * speed - fixed, remaining * lab_b))
    sweep = {str(n): start + reserve + (pre + max((n + fixed) / speed, n / lab_b)) / (60 * uptime)
             for n in (4500, 6000, 7000, 7200, 7500, 9000)}
    pair = db.bill({k: 1 for k in (*PACKS[:3], DATA)})
    gross = {k: n * aim * 60 for k, n in pair.raw.items()}
    ammo = db.bill({"firearm-magazine": magazines})
    raw_hour = divide(budget.raw, hours)
    work = {k: v * aim / 60 for k, v in pair.work.items()}
    lab_before = seconds - sum(t["count"] * t["seconds"] for t in (a, b))
    return {
        "hours": hours, "start": start, "reserve": reserve, "uptime": uptime,
        "active_minutes": minutes, "engineering_data": demand,
        "calendar_floor_per_min": demand / (hours * 60), "required_active_per_min": aim,
        "steady_wheels": ceil(aim / db.rate("shaft")), "steady_labs": ceil(aim * b["seconds"] / 60),
        "steady_optical_cells": ceil(aim / db.rate("optical_engineering-data")),
        "pre_data_lab_hours": lab_before / 3600,
        "example_wheels": wheels, "example_labs": labs, "data_capacity": speed,
        "lab_capacity_per_min": [lab_a, lab_b], "example_active_hours": productive_h,
        "example_calendar_hours": start + reserve + productive_h / uptime,
        "max_trial_research_in_budget": trial_ceiling, "trial_cost_sweep_hours": sweep,
        "example_peak_active_rate": peak,
        "example_peak_raw_per_hour": {k: n * peak * 60 for k, n in pair.raw.items()},
        "minimum_duty_for_example": productive_h / (hours - start - reserve),
        "raw_per_calendar_hour": raw_hour, "defense_extra_per_hour": dict(ammo.raw),
        "iron_per_hour_plus_ammo": raw_hour["iron-ore"] + ammo.raw["iron-ore"],
        "four_pack_raw_per_running_hour": gross, "four_pack_machine_equivalents": work,
        "four_pack_stone_furnace_fuel_per_running_hour": work["smelting"] * 3600 * 90000 / db.d["coal_joules"],
        "wheel_uptime_if_only_data_constrained": demand / (speed * (hours - start - reserve) * 60)
    }


def long_term(db, rate=60, hours=360, uptime=0.7):
    if not (isfinite(rate) and isfinite(hours) and rate > 0 and hours > 0 and 0 < uptime <= 1):
        raise ValueError("Positive SPM, hours and a valid duty factor are required")
    pack_set = {p: 1 for p in PACKS[:6]}
    for key in INFINITE:
        if db.t[key]["packs"] != pack_set:
            raise ValueError("Infinite pack mix changed")
    capacity = hours * 60 * uptime * rate
    rows, paid, nominal, bonus, speed = [], 0, 0, 0.0, 0.0
    for level, costs in enumerate(zip(*(db.t[k]["prices"] for k in INFINITE)), 1):
        for key, count in zip(INFINITE, costs):
            # An explicit sensitivity model. Bonuses take effect only on the next research.
            paid += ceil(count / (1 + bonus) - 1e-9)
            nominal += count
            bonus += db.t[key].get("laboratory-productivity", 0)
            speed += db.t[key].get("laboratory-speed", 0)
        rows.append({"level": level, "nominal": nominal, "with_lab_bonus": paid,
                     "base_hours": nominal / (60 * rate * uptime),
                     "bonus_hours": paid / (60 * rate * uptime), "speed_bonus_after": speed})
    if capacity >= rows[-1]["with_lab_bonus"]:
        raise ValueError("Increase the number of levels sampled in capture.lua")
    bill = db.bill(pack_set, advanced=True)
    return {"rate": rate, "productive_fraction": uptime, "scheduled_hours": hours, "capacity_per_pack": capacity,
            "no_bonus_rounds": sum(r["nominal"] <= capacity for r in rows),
            "lab_bonus_rounds": sum(r["with_lab_bonus"] <= capacity for r in rows),
            "six_pack_raw_each": dict(bill.raw),
            "six_pack_raw_per_running_hour": {k: n * 60 * rate for k, n in bill.raw.items()},
            "six_pack_equivalents": {k: n * rate / 60 for k, n in bill.work.items()},
            "rounds": rows}


def survey_summary(db, routes, path):
    survey = json.loads(path.read_text(encoding="utf-8"))
    if survey["base"] != db.d["mods"]["base"] or survey["mod"] != db.d["mods"]["engineering-revolution"]:
        return {"warning": "Map survey and supplied capture versions differ"}
    result = {}
    for i, area in enumerate(survey["maps"][0]["areas"]):
        rows = [m["areas"][i] for m in survey["maps"]]
        def enough(r, raw):
            return (r["iron"] >= raw["iron-ore"] and r["copper"] >= raw["copper-ore"]
                    and r["stone"] >= raw["stone"] and r["coal"] >= raw["coal"])
        result[area["radius"]] = {
            "maps": len(rows), "with_oil": sum(bool(r["oil_wells"]) for r in rows),
            "nest_range": [min(r["nests"] for r in rows), max(r["nests"] for r in rows)],
            "solids_cover": {k: sum(enough(r, route["raw"]) for r in rows) for k, route in routes.items()},
            "solids_and_oil_presence": {k: sum(enough(r, route["raw"]) and r["oil_wells"] > 0 for r in rows)
                                        for k, route in routes.items()}}
    return result


def report(db, maps=BASELINE.with_name("maps.json")):
    main = db.audit()
    packs, secs = db.research(main)
    pre = db.closure(*(t for t in INFINITE), "er-field-engineering-1")
    extra = set(pre) - set(main) - set(INFINITE)
    extra_packs, extra_secs = db.research(extra)
    field = db.t["er-field-engineering-1"]
    # The first level was counted by research(). Complete both remaining finite levels.
    later_levels = sum(field["prices"][1:])
    extra_secs += later_levels * field["seconds"]
    extra_packs.update({k: n * later_levels for k, n in field["packs"].items()})
    schedules = [ramp(db, *row) for row in DEFAULT_PLANS]
    supplied = db.trial(1)["items"]
    needed_matrix = db.r["er-joint-trial-hub"]["ins"][MATRIX] + supplied[MATRIX]
    beam_qty = db.t[WIN]["count"] + supplied[DATA]
    batch = db.r["er-beam-engineering-data"]
    matrix_input = beam_qty / batch["outs"][DATA] * batch["ins"][MATRIX]
    beam_minutes = beam_qty / db.rate("beam_data")
    matrix_minutes = (matrix_input + needed_matrix) / db.rate("matrix_6")
    routes = {}
    for path in ROUTES:
        ledger, totals, seconds = db.campaign(path)
        routes[path] = {"science": dict(totals), "lab_hours": seconds / 3600,
                        "extra_packs": dict(totals - packs), **ledger.report(db)}
    options = {}
    for name in ("advanced-oil-processing", "er-continuous-metallurgy", "er-industrial-optics",
                 "er-superconductivity", "er-work-suit", "er-field-roboport", "er-steam-defense",
                 "er-induction-ammunition", "gun-turret", "stone-wall", "electric-mining-drill"):
        selected = set(db.closure(name)) - set(main)
        cost, seconds = db.research(selected)
        options[name] = {"new_tech": sorted(selected), "packs": dict(cost), "lab_hours": seconds / 3600}
    checkpoints = {}
    for key in ("er-electrification", "chemical-science-pack", "er-precision-engineering",
                "er-electromagnetism", ACCEL, WIN):
        values, s = db.research(db.closure(key))
        checkpoints[key] = {"packs": dict(values), "lab_hours": s / 3600}
    return {
        "versions": db.d["mods"], "tech_order": main, "map_samples": survey_summary(db, routes, maps),
        "trigger_count": sum(bool(db.t[key].get("trigger")) for key in main),
        "research": {"packs": dict(packs), "lab_hours": secs / 3600,
                     "only": db.bill(packs).report(db), "checkpoints": checkpoints},
        "options": options, "routes": routes, "reference_hardware": CORE,
        "trials": [db.trial(i) for i in (1, 2, 3)],
        "trace": {"schema": db.d["schema"], "wins": db.d["wins"], "warmup_ticks": db.d["warmup"],
                  "window_ticks": db.d["window"], "official_production": db.d["production"],
                  "steam_power": db.t["er-steam-power"]},
        "field_rates_per_min": {key: db.rate(key) for key in db.d["benches"]},
        "per_data": {k: db.bill({DATA: 1}, k).report(db) for k in ROUTES},
        "four_pack": db.bill({k: 1 for k in (*PACKS[:3], DATA)}).report(db),
        "beam": {"watts": db.d["linear_watts"], "minimum_matrix": needed_matrix,
                 "matrix_minutes": needed_matrix / db.rate("matrix_6"), "after_gate_data": beam_qty,
                 "matrix_for_data": matrix_input, "single_target_minutes": matrix_minutes + beam_minutes,
                 "parallel_tap_floor_minutes": max((matrix_input + needed_matrix) / db.rate("tap_matrix"),
                                                   beam_qty / db.rate("tap_data"))},
        "schedules": schedules,
        "defense": {k: db.bill({k: 100}).report(db) for k in (
            "firearm-magazine", "piercing-rounds-magazine", "er-induction-magazine", "stone-wall", "gun-turret")},
        "late_tech": {"extra_packs": dict(extra_packs), "lab_hours": extra_secs / 3600,
                      "extra_tech": sorted(extra), "exosuit": db.bill({"er-engineering-exosuit": 1}).report(db)},
        "infinite": [long_term(db, rate) for rate in (30, 60, 120, 240)]
    }


def brief(res):
    print("Factorio", res["versions"]["base"], "Engineering Revolution", res["versions"]["engineering-revolution"])
    print("Ground trial:", len(res["tech_order"]), "nodes,", res["trigger_count"], "triggers")
    print("Research:", res["research"]["packs"], "lab-hours", round(res["research"]["lab_hours"], 3))
    for trial in res["trials"]:
        print(f"Tier {trial['tier']} | {trial['active_seconds']} s settled | "
              f"{trial['observation_lag_ticks']} tick observer lag | {trial['items'][DATA]} engineering data cards")
    print("Per minute:", {k: round(v, 3) for k, v in res["field_rates_per_min"].items()})
    print("Route           ", " ".join(f"{v:>11}" for v in ORES[:-1]), "  furnace-coal  lab-h")
    for k, v in res["routes"].items():
        raw = " ".join(f"{v['raw'].get(col, 0):11.1f}" for col in ORES[:-1])
        print(f"{k:16} {raw} {v['stone_furnace_coal']:13.1f} {v['lab_hours']:7.2f}")
    if "warning" in res["map_samples"]:
        print(res["map_samples"]["warning"])
    for r, counts in res["map_samples"].items():
        if isinstance(counts, dict):
            print(f"+/-{r} tiles: {counts['with_oil']}/{counts['maps']} with oil, "
                  f"{counts['solids_and_oil_presence']['shaft']} with ledger solids and an oil well")
    for plan in res["schedules"]:
        print(f"Goal {plan['hours']:g}h, need {plan['required_active_per_min']:.3f} data/min while active,"
              f" {plan['steady_wheels']} independent wheels + {plan['steady_labs']} labs for a steady rate."
              f" Conditional schedule {plan['example_calendar_hours']:.2f}h")
        print("  Min duty:", f"{plan['minimum_duty_for_example']:.1%}", "T1 research ceiling:",
              round(plan["max_trial_research_in_budget"], 2))
        print("  Calendar raw/h:", {k: round(v, 2) for k, v in plan["raw_per_calendar_hour"].items()})
        print("  Iron/h including ammunition:", round(plan["iron_per_hour_plus_ammo"], 2))
        print("  Four-pack running raw/h:", {k: round(v, 2) for k, v in plan["four_pack_raw_per_running_hour"].items()})
    for post in res["infinite"]:
        print(f"{post['rate']:g} SPM for {post['scheduled_hours']:g}h at {post['productive_fraction']:.0%}:"
              f" {post['capacity_per_pack']:,.0f} sets, {post['no_bonus_rounds']} / {post['lab_bonus_rounds']}"
              " full rounds without / with laboratory productivity")
    print("All times are models. Use --json for stages, routes, trials, assumptions and machine work.")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--snapshot", type=Path, default=BASELINE)
    cli.add_argument("--maps", type=Path, default=BASELINE.with_name("maps.json"), help="Headless survey export")
    cli.add_argument("--json", action="store_true")
    cli.add_argument("--plan", nargs=6, type=float, metavar=("HOURS", "START", "RESERVE", "UPTIME", "WHEELS", "LABS"),
                     help="Replace the examples with one conditional shaft schedule")
    cli.add_argument("--ammo", type=float, default=0, help="Extra regular magazines per calendar hour")
    cli.add_argument("--late", nargs=3, type=float, metavar=("SPM", "HOURS", "UPTIME"))
    args = cli.parse_args()
    try:
        engine = Economy(args.snapshot)
        result = report(engine, args.maps)
        plans = [args.plan] if args.plan else DEFAULT_PLANS
        if any(w != int(w) or l != int(l) for *_, w, l in plans):
            raise ValueError("Use whole numbers for wheels and labs")
        if args.plan or args.ammo:
            result["schedules"] = [ramp(engine, *row, magazines=args.ammo) for row in plans]
        if args.late:
            result["infinite"] = [long_term(engine, *args.late)]
    except (OSError, KeyError, ValueError, TypeError, OverflowError) as exc:
        cli.error(str(exc))
    if args.json:
        print(json.dumps(result, indent=2, sort_keys=True, allow_nan=False))
    else:
        brief(result)
