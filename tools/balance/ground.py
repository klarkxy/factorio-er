"""Ground-route accounting from a fresh Factorio industry scenario export.

Use only the loaded prototypes. Technologies, craft sizes, unlocks, route
availability and by-products matter. No mods or servers are contacted.
"""
import argparse
from collections import Counter
from dataclasses import dataclass, field
import json
from math import ceil
from fractions import Fraction
from pathlib import Path

LAUNCH = "er-launch-complex"
GATE = "er-continuous-logistics"
PLANT = ("er-rocket-assembly-bay", "er-propellant-umbilical",
         "er-launch-control-station", "er-launch-pad")
# A play order among eligible nodes, not additional prerequisites.
ORDER = ("practice-thermal", "continuous-logistics", "mechanical-transmission",
         "precision-machining", "mineral-beneficiation", "forced-airflow",
         "alloy-smelting", "practice-material", "steam-engineering",
         "practice-fluid", "electrification", "practice-electrical",
         "fluid-handling", "distillation-processing", "practice-chemical",
         "catalytic-chemistry", "electric-distribution", "electrochemistry",
         "industrial-electronics", "aerospace-structures", "rocket-propulsion",
         "launch-complex")
RAW = {"iron-ore", "copper-ore", "stone", "wood", "coal", "crude-oil", "water"}
ROUTES = {"er-quartz-sand": "er-crush-stone-quartz",
          "er-conditioned-propellant": "er-condition-propellant",
          "er-launch-pad-part": "er-launch-pad-integration",
          "petroleum-gas": "basic-oil-processing",
          "light-oil": "advanced-oil-processing",
          "heavy-oil": "advanced-oil-processing",
          "solid-fuel": "solid-fuel-from-light-oil"}
PRECISION = {"er-card-mechanical": "er-card-mechanical-precision",
             "iron-gear-wheel": "er-lathe-iron-gear",
             "er-steel-ball": "er-lathe-steel-ball-high",
             "er-precision-frame": "er-lathe-precision-frame"}
# Explicit example purchases excluding the gifted tools. Each entry is bought
# only after researching its node. Values are a comparison basket, not an
# assertion that every player builds exactly these ratios.
INVESTMENT = {
    "start": {"er-research-center": 1},
    GATE: {"transport-belt": 120, "er-mechanical-inserter": 24,
           "er-windmill": 10, "er-shaft": 50, "er-mechanical-assembler": 8,
           "er-mechanical-drill": 6, "er-firebox": 2, "er-basic-smelter": 6},
    "er-practice-thermal": {"er-heat-pipe": 10},
    "er-mineral-beneficiation": {"er-crusher-screener": 1},
    "er-forced-airflow": {"er-combustion-chamber": 2, "er-blower": 1},
    "er-alloy-smelting": {"er-central-smelter": 6},
    "er-steam-engineering": {"offshore-pump": 1, "er-heat-boiler": 2,
                             "er-steam-engine": 4, "pipe": 80},
    "er-electrification": {"er-generator": 4, "small-electric-pole": 16,
                           "er-research-center": 3},
    "er-distillation-processing": {"pumpjack": 2, "oil-refinery": 2, "chemical-plant": 5}
}


def progression(data):
    tech = data["tech"]
    closed = set()

    def visit(key, path):
        if key in path:
            raise ValueError(f"Cyclic technology {key}")
        if key in closed:
            return
        for pre in tech[key]["pre"]:
            visit(pre, path + (key,))
        closed.add(key)

    visit(LAUNCH, ())
    result = []
    priority = {f"er-{slug}": i for i, slug in enumerate(ORDER)}
    while closed:
        ready = [k for k in closed if not closed.intersection(tech[k]["pre"])]
        key = min(ready, key=lambda k: (priority.get(k, len(priority)), k))
        closed.remove(key)
        result.append(key)
    return result


def price(tech):
    if tech["researched"] or tech.get("trigger"):
        return Counter()
    return Counter({k: n * tech["count"] for k, n in tech["ingredients"].items()})


@dataclass
class Ledger:
    gross: Counter = field(default_factory=Counter)
    raw: Counter = field(default_factory=Counter)
    operations: Counter = field(default_factory=Counter)
    machine_seconds: Counter = field(default_factory=Counter)
    available: Counter = field(default_factory=Counter)
    joules: Counter = field(default_factory=Counter)


class Factory:
    """Integer batches. Reuse inventory between milestones and charge each input once."""

    def __init__(self, data, precision=False, *, continuous=False, cracking=False):
        self.continuous = continuous
        self.cracking = cracking
        if cracking and not continuous:
            raise ValueError("Cracking comparison requires steady-state batches")
        self.data = data
        self.precision = precision
        self.recipes = data["recipes"]
        self.book = Ledger()
        self.unlocked = {n for n, r in self.recipes.items() if r["start"]}
        self.finished = set()
        self.stage = "start"
        self.stage_rows = []

    def require(self, name):
        if name not in self.unlocked:
            raise ValueError(f"{self.stage} cannot use {name} before unlock")

    def machine(self, recipe, row):
        cats = set(row["categories"])
        if recipe == "er-launch-pad-integration":
            return "er-launch-pad"
        if "smelting" in cats:
            if recipe == "steel-plate":
                self.require("er-combustion-chamber")
            return "er-central-smelter" if "er-central-smelter" in self.unlocked else "er-basic-smelter"
        if GATE not in self.finished and "crafting" in cats:
            return "character"
        for name in ("er-mechanical-assembler", "er-crusher-screener", "er-precision-lathe",
                     "chemical-plant", "oil-refinery", "er-rocket-assembly-bay",
                     "er-propellant-umbilical"):
            if name in self.unlocked and cats.intersection(self.data["machines"][name]["categories"]):
                return name
        raise ValueError(f"{self.stage} has no accessible machine for {recipe} {cats}")

    def crack(self, need, path):
        """Balance all side cuts for a petroleum-only research demand.

        Keep the real first-flight order separate: rocket fuel needs light oil
        and the bay needs lubricant, so cracking every cut there would be wrong.
        """
        factors = {}
        flow = Counter()
        for route, feed in (("advanced-oil-processing", None),
                            ("heavy-oil-cracking", "heavy-oil"),
                            ("light-oil-cracking", "light-oil")):
            self.require(route)
            row = self.recipes[route]
            copies = Fraction(flow[feed], row["inputs"][feed]) if feed else Fraction(1)
            factors[route] = copies
            for key, n in row["outputs"].items():
                flow[key] += copies*n
            for key, n in row["inputs"].items():
                flow[key] -= copies*n
        if flow["heavy-oil"] or flow["light-oil"] or flow["petroleum-gas"] <= 0:
            raise ValueError("Cannot balance oil cracking")
        scale = Fraction(need, flow["petroleum-gas"])
        for route, copies in factors.items():
            row = self.recipes[route]
            machine = self.machine(route, row)
            cycles = copies*scale
            self.book.operations[route] += cycles
            self.book.machine_seconds[machine] += cycles*row["seconds"]/self.data["machines"][machine]["speed"]
            for key, n in row["outputs"].items():
                self.book.gross[key] += n*cycles
        for key, n in flow.items():
            if n < 0:
                self.spend(key, -n*scale, path+("petroleum-gas",))

    def spend(self, item, amount, path=()):
        if item in path:
            raise ValueError(f"Cycle producing {item} from {path}")
        b = self.book
        use = min(b.available[item], amount)
        b.available[item] -= use
        need = amount - use
        if not need:
            return
        if item in RAW:
            if item == "crude-oil":
                self.require("pumpjack")
            if item == "water":
                self.require("offshore-pump")
            b.raw[item] += need
            return
        if item == "steam":
            self.require("er-heat-boiler")
            self.spend("water", need)
            b.gross[item] += need
            b.joules["steam"] += self.data["steam_j"] * need
            return
        if self.cracking and item == "petroleum-gas":
            self.crack(need, path)
            return
        route = ROUTES.get(item, item)
        if self.precision and PRECISION.get(item) in self.unlocked:
            route = PRECISION[item]
        self.require(route)
        spec = self.recipes[route]
        size = spec["outputs"][item]
        count = Fraction(need, size) if self.continuous else ceil(need / size)
        machine = self.machine(route, spec)
        if machine != "character":
            self.require(machine)
            meta = self.data["machines"][machine]
            if not set(spec["categories"]).intersection(meta["categories"]):
                raise ValueError(f"{machine} cannot make {route}")
        else:
            meta = {"speed": 1, "watts": 0}
        seconds = count * spec["seconds"] / meta["speed"]
        b.operations[route] += count
        b.machine_seconds[machine] += seconds
        if machine in {"er-basic-smelter", "er-central-smelter"}:
            b.joules["hearth"] += seconds * meta["watts"]
        for key, units in sorted(spec["inputs"].items()):
            self.spend(key, count * units, path + (item,))
        for key, units in spec["outputs"].items():
            b.gross[key] += count * units
            b.available[key] += count * units
        b.available[item] -= need

    def order(self, bill):
        for name, n in bill.items():
            self.spend(name, n)

    def practice(self, trigger):
        kind = trigger["type"]
        if kind == "build-entity":
            name = trigger["entity"]["name"]
            if not self.book.gross[name]:
                self.spend(name, 1)
        else:
            if kind == "craft-fluid":
                name, n = trigger["fluid"], trigger["amount"]
            elif kind == "craft-item":
                name, n = trigger["item"]["name"], trigger["count"]
            else:
                raise ValueError(f"Unknown practice {trigger}")
            short = n - self.book.gross[name]
            if short > 0:
                # The practice target stays available to downstream production.
                self.spend(name, short)
                self.book.available[name] += short

    def buy(self, key):
        demand = dict(INVESTMENT.get(key, {}))
        if key == "start":
            self.book.available["er-shaft"] = 6
        if key == "er-precision-machining" and self.precision:
            # Buy the lathe via the old route before using it.
            self.precision = False
            self.spend("er-precision-lathe", 1)
            self.precision = True
        self.order(demand)

    def record(self):
        self.stage_rows.append({"stage": self.stage, "cumulative_raw": dict(self.book.raw),
                                "work_s": {k: round(v, 2) for k, v in self.book.machine_seconds.items()},
                                "heat_mj": round(self.book.joules.total() / 1e6, 2)})

    def research_only(self):
        """Common comparison boundary: card inputs, excluding plant, fuel and flights."""
        stages = []
        for key in progression(self.data):
            self.stage = key
            tech = self.data["tech"][key]
            demand = price(tech)
            before = self.book.raw.copy()
            self.order(demand)
            self.unlocked.update(tech["unlock"])
            self.finished.add(key)
            raw = self.book.raw - before
            stages.append({"tech": key, "cards": dict(demand),
                           "raw": {k: round(float(v), 5) for k, v in raw.items()}})
        raw = self.book.raw
        return {"raw": {k: round(float(v), 5) for k, v in raw.items()},
                "solids": float(sum(n for k, n in raw.items() if k not in {"water", "crude-oil"})),
                "batches": {k: round(float(v), 5) for k, v in self.book.operations.items()},
                "stages": stages}

    def plan(self, flights=1):
        self.buy("start")
        for key in progression(self.data):
            self.stage = key
            tech = self.data["tech"][key]
            if trigger := tech.get("trigger"):
                self.practice(trigger)
            self.order(price(tech))
            self.unlocked.update(tech["unlock"])
            self.finished.add(key)
            self.buy(key)
            self.record()
        self.stage = "launch-site"
        self.order(dict.fromkeys(PLANT, 1))
        self.record()
        flight = {"er-launch-pad-part": self.data["parts"], "er-orbital-payload": 1}
        for i in range(flights):
            self.stage = f"flight-{i+1}"
            self.order(flight)
            self.record()
        return self.report()

    def report(self):
        return {"stages": self.stage_rows, "raw": dict(self.book.raw),
                "surplus": {k: v for k, v in self.book.available.items() if v},
                "station_hours": {k: round(v / 3600, 4) for k, v in self.book.machine_seconds.items()},
                "coal_equivalent": {k: round(v / self.data["coal_j"], 2)
                                    for k, v in self.book.joules.items()},
                "batches": dict(self.book.operations)}


def laboratory(data, labs=4, lines=1, buffer=True):
    """Deterministic lab/line queue, independent of the costed workshop.

    Each unit reserves its full set of cards when a lab starts it. One
    dedicated standard-speed line per card type per copy, each line runs
    at its normal batch size from unlock. Before logistics there is just
    one hand line and one lab. Inputs, placement and practice are immediate.
    """
    if labs < 1 or lines < 1:
        raise ValueError("Need positive lab and line counts")
    ready = {k: 0 for k, row in data["recipes"].items() if row["start"]}
    use = Counter()
    total, seconds, clock = Counter(), 0, 0
    stages, online = [], False
    for key in progression(data):
        tech = data["tech"][key]
        bill = price(tech)
        total.update(bill)
        begin = clock
        if bill:
            slots = [clock] * (labs if online else 1)
            ingredients = tech["ingredients"]
            for _ in range(tech["count"]):
                arrival = clock
                for name, qty in ingredients.items():
                    if name not in ready:
                        raise ValueError(f"{key} requires unavailable {name}")
                    recipe = data["recipes"][name]
                    use[name] += qty
                    per_round = recipe["outputs"][name] * (lines if online else 1)
                    release = ready[name] + ceil(use[name] / per_round) * recipe["seconds"]
                    arrival = max(arrival, release)
                free = min(range(len(slots)), key=slots.__getitem__)
                slots[free] = max(slots[free], arrival) + tech["seconds"]
            clock = max(slots)
            seconds += tech["seconds"] * tech["count"]
        if key == GATE or not buffer:
            # No speculative hand-crafting or front-loading locked card types.
            for name in ready:
                ready[name] = clock
            use.clear()
        if key == GATE:
            online = True
        for name in tech["unlock"]:
            ready.setdefault(name, clock)
        stages.append({"tech": key, "cards": bill.total(), "duration": round(clock-begin, 2)})
    return {"labs": labs, "lines_per_type": lines, "buffer": buffer,
            "work_s": seconds, "elapsed_s": clock, "stages": stages, "cards": dict(total)}


def study(data, flights=1):
    if data["schema"] != 1 or flights < 1:
        raise ValueError("Use a schema 1 export and at least one flight")
    runs = [laboratory(data, n, m, fill) for n, m, fill in
            [(1, 1, True), (4, 1, True), (8, 1, True), (8, 2, True), (8, 1, False)]]
    return {"mods": data["mods"], "flights": flights, "queue": runs,
            "science": Factory(data, continuous=True).research_only(),
            "science_cracking": Factory(data, continuous=True, cracking=True).research_only(),
            "standard": Factory(data).plan(flights),
            "precision": Factory(data, precision=True).plan(flights)}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("snapshot", type=Path)
    cli.add_argument("--flights", type=int, default=1)
    cli.add_argument("--json", action="store_true")
    args = cli.parse_args()
    report = study(json.loads(args.snapshot.read_text(encoding="utf8")), args.flights)
    if args.json:
        print(json.dumps(report, indent=2, sort_keys=True))
        return
    q = report["queue"][0]
    print(f"{len(q['stages'])} technologies, {sum(q['cards'].values())} cards, "
          f"{q['work_s']} lab-seconds, {args.flights} flight(s)")
    print("Cards", q["cards"])
    print("Cards alone, fractional batches", report["science"]["raw"],
          "solids", report["science"]["solids"])
    print("Cards alone, full cracking", report["science_cracking"]["raw"])
    for run in report["queue"]:
        print(f"  {run['labs']} lab(s), {run['lines_per_type']} line(s) per card, "
              f"prebuild={run['buffer']}: {run['elapsed_s']/60:.1f} min (lab queue only)")
    for route in ("standard", "precision"):
        print(route, report[route]["raw"], "additional operating coal equivalents",
              report[route]["coal_equivalent"])


if __name__ == "__main__":
    main()
