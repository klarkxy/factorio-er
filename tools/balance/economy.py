"""Explicit production routes and sequential research checks for the ER ground game.

All counts are fractional steady-state bill-of-material equivalents unless an integer
operation is stated. Raw coal is a recipe ingredient. Furnace fuel is separate.
"""
from collections import Counter
from dataclasses import dataclass, field
import json
from pathlib import Path

from normalize import validate_capture

BASELINE = Path(__file__).with_name("baseline.json")
WIN = "er-ground-joint-trial"
ACCEL = "er-particle-acceleration"
DATA = "er-engineering-data"
MATRIX = "er-high-energy-matrix"
FRAME = "er-precision-frame"
WIRE = "er-superconducting-wire"
COOLANT = "er-thermal-coolant"
PACKS = ("automation-science-pack", "logistic-science-pack", "chemical-science-pack",
         "production-science-pack", "utility-science-pack", DATA, "military-science-pack")
ORES = ("iron-ore", "copper-ore", "coal", "stone", "crude-oil", "water", "steam", "wood")
PETRO = ("petroleum-gas", "heavy-oil", "light-oil")
INFINITE = tuple("er-infinite-" + v for v in (
    "mechanical-efficiency", "thermal-recovery", "optical-focus", "beam-luminosity"))

# A priced equipment list, not a claim that these are sufficient machines for an entire factory.
# The starter waterwheel/assemblers are not bought again. Power plant and logistics are separate.
CORE = {"er-combustion-chamber": 1, "er-heat-boiler": 1, "offshore-pump": 1,
        "pumpjack": 1, "chemical-plant": 1, "oil-refinery": 1, "lab": 1,
        "er-magnet-pole": 1, "er-magnetic-sorter": 1, "er-particle-injector": 1,
        "er-accelerator-cavity": 6, "er-particle-target": 1, "er-joint-trial-hub": 1}
OPTICAL = {"er-laser-emitter": 4, "er-focusing-lens": 4, "er-optical-processor": 4}
MELT = {"er-blast-furnace": 3, "er-casting-machine": 4, "er-rolling-mill": 1}
ROUTES = {
    "shaft": ((), {}),
    "oil": (("advanced-oil-processing",), {"chemical-plant": 2}),
    "melt": (("er-continuous-metallurgy",), MELT),
    "optics": (("er-industrial-optics",), OPTICAL),
    "beam": ((ACCEL,), {"er-particle-target": 1, "er-beam-extractor": 1}),
    "oil_optics": (("advanced-oil-processing", "er-industrial-optics"), {**OPTICAL, "chemical-plant": 2}),
}


@dataclass
class Ledger:
    raw: Counter = field(default_factory=Counter)
    work: Counter = field(default_factory=Counter)
    cycles: Counter = field(default_factory=Counter)
    gross: Counter = field(default_factory=Counter)
    surplus: Counter = field(default_factory=Counter)

    def include(self, other):
        for name in vars(self):
            getattr(self, name).update(getattr(other, name))
        return self

    def report(self, db):
        # Local 2.1.28 stone furnace = 90 kW at speed 1 with unit burner efficiency.
        return {"raw": dict(self.raw), "work_hours_at_1x": {k: v / 3600 for k, v in self.work.items()},
                "stone_furnace_coal": self.work["smelting"] * 90000 / db.d["coal_joules"],
                "batches": dict(self.cycles), "throughput": dict(self.gross), "surplus": dict(self.surplus)}


class Economy:
    def __init__(self, path=BASELINE):
        self.d = json.loads(Path(path).read_text(encoding="utf-8"))
        validate_capture(self.d)
        self.t, self.r = self.d["techs"], self.d["recipes"]

    def rate(self, bench):
        samples = self.d["benches"][bench]["samples"]
        return sum(samples) * 3600 / (len(samples) * self.d["window"])

    def closure(self, *targets):
        order, active = {}, set()

        def visit(key):
            if key in active:
                raise ValueError("Cyclic technology " + key)
            if key in order:
                return
            active.add(key)
            for pre in self.t[key]["pre"]:
                visit(pre)
            order[key] = True
            active.remove(key)

        for target in targets:
            visit(target)
        return tuple(order)

    def research(self, ids):
        packs, seconds = Counter(), 0
        for key in sorted(set(ids)):
            tech = self.t[key]
            if tech["researched"] or tech.get("trigger"):
                continue
            for name, n in tech["packs"].items():
                packs[name] += tech["count"] * n
            seconds += tech["count"] * tech["seconds"]
        return packs, seconds

    def feasible(self, ids):
        """Optimistic material reachability, not a layout or temperature simulation."""
        recipes = {name for name, r in self.r.items() if r["start"]}
        for key in ids:
            recipes.update(self.t[key]["unlock"])
        stock = {"iron-ore", "copper-ore", "stone", "wood", "coal"}
        cats = {"basic-crafting", "crafting"}
        while True:
            before = len(stock)
            for name in sorted(recipes):
                r = self.r[name]
                if set(r["ins"]) <= stock and cats.intersection(r["categories"]):
                    stock.update(r["outs"])
                    for product in r["outs"]:
                        cats.update(self.d["machines"].get(product, ()))
            if "offshore-pump" in stock:
                stock.add("water")
            if "pumpjack" in stock:
                stock.add("crude-oil")
            if {"water", "er-heat-boiler", "er-combustion-chamber"} <= stock:
                stock.add("steam")
            if len(stock) == before:
                return stock

    def audit(self):
        # Require each tech's *own* predecessors to cover its costs. No help from sibling research.
        main = self.closure(WIN)
        problems = []
        for key in main:
            t = self.t[key]
            stock = self.feasible(self.closure(*t["pre"]))
            required = set(t["packs"])
            if required:
                required.add("lab")
            if not set(t["packs"]) <= set(self.d["lab_inputs"]):
                problems.append(key + " uses a non-lab pack")
            trigger = t.get("trigger", {})
            if trigger.get("type") in ("craft-item", "build-entity"):
                required.add((trigger.get("item") or trigger["entity"])["name"])
            elif trigger.get("type") == "mine-entity":
                required.update(trigger["entities"])
            elif trigger:
                problems.append(key + " unknown trigger")
            if not t["enabled"] or required - stock:
                problems.append(f"{key} unavailable or missing {sorted(required - stock)}")
        required = set(CORE) | set(self.trial(1)["items"]) | {"er-waterwheel", "er-mechanical-assembler"}
        missing = required - self.feasible(main)
        if missing:
            problems.append("T1 inputs missing " + str(sorted(missing)))
        if set(main) & {"rocket-silo", "space-science-pack", *PACKS[3:5], "military-science-pack"}:
            problems.append("Unexpected science or launch gate")
        if problems:
            raise ValueError("; ".join(problems))
        return list(main)

    def trial(self, tier):
        """Use actual per-force withdrawals. Normalization verified the phase recipe and timing."""
        if tier not in (1, 2, 3):
            raise ValueError("Select trial tier 1, 2 or 3")
        measured = self.d["trials"][tier - 1]
        trace = measured["transitions"]
        phases = [{k: v / phase["draws"] for k, v in phase["consumed"].items()} for phase in trace]
        active = sum(phase["draws"] for phase in trace)
        return {"tier": tier, "nominal_phase_seconds": trace[0]["draws"], "active_seconds": active,
                "observed_seconds": measured["elapsed"] / 60, "observation_lag_ticks": measured["elapsed"] - active * 60,
                "items": measured["consumed"], "phases": phases, "trace": trace,
                "peak_per_second": {k: max(p.get(k, 0) for p in phases) for k in measured["consumed"]}}

    def bill(self, goals, route="shaft", advanced=False):
        """Expand an acyclic selection of deterministic recipes, then balance refinery coproducts."""
        if route not in ROUTES:
            raise ValueError(route)
        book, oil = Ledger(), Counter()
        recipes = {DATA: "er-shaft-endurance-test", WIRE: "er-mag-superconducting-wire",
                   COOLANT: "er-make-thermal-coolant", MATRIX: "er-beam-high-energy-matrix"}
        gains = {}
        if route in ("optics", "oil_optics"):
            for item, suffix in ((DATA, "engineering-data"), (FRAME, "precision-frame"),
                                 ("advanced-circuit", "advanced-circuit"), ("processing-unit", "processing-unit")):
                recipes[item] = "er-optical-" + suffix
                gains[item] = self.d["benches"]["optical_" + suffix]["productivity"]
        if route == "beam":
            recipes[DATA] = "er-beam-engineering-data"
        if route == "melt":
            recipes.update({"iron-plate": "er-cast-iron-plate", "iron-gear-wheel": "er-cast-iron-gear",
                            "copper-plate": "er-cast-copper-plate", "copper-cable": "er-cast-copper-cable",
                            "steel-plate": "er-roll-steel-plate", "er-molten-iron": "er-melt-iron-ore",
                            "er-molten-copper": "er-melt-copper-ore", "er-molten-steel": "er-melt-steel"})

        def batch(rid, n):
            recipe = self.r[rid]
            book.cycles[rid] += n
            category = recipe["categories"][0]
            if category in ("crafting", "advanced-crafting", "crafting-with-fluid"):
                category = "assembly"
            book.work[category] += n * recipe["seconds"]
            return recipe

        def need(item, n, active=()):
            if n < 0 or item in active:
                raise ValueError(f"Negative or cyclic requirement {item}: {active}")
            if not n:
                return
            book.gross[item] += n
            if item in ORES:
                book.raw[item] += n
            elif item in PETRO:
                oil[item] += n
            else:
                rid = recipes.get(item, item)
                out = self.r[rid]["outs"]
                if set(out) != {item}:
                    raise ValueError("Provide an explicit coproduct treatment for " + rid)
                qty = n / out[item] / (1 + gains.get(item, 0))
                for ing, amount in batch(rid, qty)["ins"].items():
                    need(ing, amount * qty, (*active, item))

        for item, qty in sorted(goals.items()):
            need(item, qty)
        gas, heavy, light = (oil[k] for k in PETRO)
        if not advanced and route not in ("oil", "oil_optics"):
            if heavy or light:
                raise ValueError("A heavy or light oil demand needs advanced refining")
            rid = "basic-oil-processing"
            cycles = gas / self.r[rid]["outs"]["petroleum-gas"]
            for item, amount in batch(rid, cycles)["ins"].items():
                need(item, amount * cycles)
        else:
            # Reserve lubricant feed first. Crack the remaining fractions, count water exactly once.
            a, b, c = "advanced-oil-processing", "heavy-oil-cracking", "light-oil-cracking"
            g, h, l = (self.r[a]["outs"][k] for k in PETRO)
            h_in = self.r[b]["ins"]["heavy-oil"]
            l_in = self.r[c]["ins"]["light-oil"]
            h_to_l = self.r[b]["outs"]["light-oil"] / h_in
            l_to_g = self.r[c]["outs"]["petroleum-gas"] / l_in
            cycles = max(heavy / h, (light + heavy * h_to_l) / (l + h * h_to_l),
                         (gas + (light + heavy * h_to_l) * l_to_g) / (g + (l + h * h_to_l) * l_to_g))
            hc = max(0, cycles * h - heavy)
            lc = max(0, cycles * l + hc * h_to_l - light)
            for rid, n in ((a, cycles), (b, hc / h_in), (c, lc / l_in)):
                row = batch(rid, n)
                for key, amount in row["ins"].items():
                    if key not in PETRO:
                        need(key, n * amount)
            extra = cycles * g + lc * l_to_g - gas
            if extra > 1e-7:
                book.surplus["petroleum-gas"] = extra
        return book

    def campaign(self, route="shaft"):
        """Pay for optional tech and new conversion rigs before applying their savings."""
        gates, upgrades = ROUTES[route]
        early = self.closure(*gates)
        targets = self.closure(WIN, *gates)
        packs, seconds = self.research(targets)
        early_packs, _ = self.research(early)
        early_stock = early_packs + Counter(upgrades)
        # Pay the chamber, pumpjack, refinery and other fixed gear at ordinary costs.
        # The trial hub and T1 supplies follow the selected production route.
        equipment = Counter(CORE)
        del equipment["er-joint-trial-hub"]
        budget = self.bill(early_stock + equipment)
        later = (packs - early_packs) + Counter({"er-joint-trial-hub": 1}) + Counter(self.trial(1)["items"])
        budget.include(self.bill(later, route))
        return budget, packs, seconds
