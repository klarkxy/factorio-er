"""Regression anchors for the bundled local base-game measurements."""
import json
import unittest
from collections import Counter
from copy import deepcopy

from analyze import long_term, ramp, report
from economy import ACCEL, BASELINE, CORE, DATA, Economy, FRAME, INFINITE, MATRIX, PACKS, ROUTES, WIN
from normalize import check_snapshot, encode, normalize, validate_capture


class BalanceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.db = Economy()
        cls.res = report(cls.db)

    def test_archive_reproducible(self):
        self.assertEqual(encode(self.db.d), BASELINE.read_text(encoding="utf-8"))
        self.assertEqual(normalize(self.db.d), self.db.d)
        self.assertEqual(len(self.db.d["benches"]), 21)
        for bench in self.db.d["benches"].values():
            self.assertEqual(len(bench["samples"]), 3)

    def test_price_drift_is_visible(self):
        altered = deepcopy(self.db.d)
        altered["techs"]["er-steam-power"]["seconds"] += 1
        again = normalize(altered)
        self.assertEqual(again["techs"]["er-steam-power"]["seconds"], 16)
        with self.assertRaisesRegex(ValueError, "techs"):
            check_snapshot(again, "baseline.json")
        altered["techs"]["er-steam-power"]["trigger"] = {"type": "build-entity"}
        with self.assertRaisesRegex(ValueError, "Steam power"):
            normalize(altered)

    def test_gates_and_no_double_count(self):
        order = self.db.audit()
        self.assertEqual((len(order), self.res["trigger_count"]), (22, 3))
        packs, seconds = self.db.research(tuple(order) + self.db.closure(ACCEL))
        self.assertEqual([packs[p] for p in PACKS], [10260, 10125, 8950, 0, 0, 7800, 0])
        self.assertEqual(seconds, 357625)
        self.assertNotIn("rocket-silo", order)
        self.assertNotIn("er-industrial-optics", order)
        self.assertNotIn("er-cryogenics", order)
        self.assertNotIn("er-work-suit", order)

    def test_first_data_requires_no_beam(self):
        early = self.db.feasible(self.db.closure("er-precision-engineering"))
        self.assertTrue({FRAME, DATA, "er-mechanical-assembler"} <= early)
        self.assertNotIn(MATRIX, early)
        self.assertNotIn("er-optical-processor", early)

    def test_selected_producers_unlocked(self):
        for path, (gates, equipment) in ROUTES.items():
            ids = self.db.closure(WIN, *gates)
            available = self.db.feasible(ids)
            self.assertTrue((set(CORE) | set(equipment)) <= available)
            enabled = {k for k, v in self.db.r.items() if v["start"]}
            for k in ids:
                enabled.update(self.db.t[k]["unlock"])
            self.assertFalse(set(self.res["routes"][path]["batches"]) - enabled)

    def test_trial_totals(self):
        a = self.db.trial(1)["items"]
        self.assertEqual(a, {"iron-plate": 360, "copper-plate": 360, "steel-plate": 120,
                             "iron-gear-wheel": 120, FRAME: 120, "processing-unit": 120,
                             MATRIX: 60, DATA: 60, "steam": 3600, "er-thermal-coolant": 2400})
        for tier in (1, 2, 3):
            self.assertEqual(self.db.trial(tier)["items"], {k: v * 2**(tier-1) for k, v in a.items()})

    def test_native_steam_price(self):
        steam = self.db.d["techs"]["er-steam-power"]
        self.assertNotIn("trigger", steam)
        self.assertEqual((steam["count"], steam["seconds"], steam["packs"]), (20, 15, {PACKS[0]: 1}))
        self.assertEqual(self.res["trace"]["steam_power"], steam)
        self.assertEqual(self.res["research"]["checkpoints"]["er-electrification"]["packs"][PACKS[0]], 185)

    def test_three_official_traces(self):
        self.assertEqual(self.res["trace"]["wins"], 3)
        self.assertEqual([r["tier"] for r in self.res["trials"]], [1, 2, 3])
        for trial in self.res["trials"]:
            self.assertEqual(trial["active_seconds"], 180)
            self.assertIn(trial["observation_lag_ticks"], (0, 1))
            prices = Counter()
            for i, phase in enumerate(trial["trace"], 1):
                self.assertEqual(phase["recipe"], f"er-joint-trial-t{trial['tier']}-p{i}")
                self.assertEqual(phase["draws"], 60)
                self.assertEqual(phase["last_draw"] - phase["first_draw"], 59 * 60)
                prices.update(phase["consumed"])
            self.assertEqual(dict(prices), trial["items"])
        with self.assertRaises(ValueError):
            self.db.trial(0)
        with self.assertRaises(ValueError):
            self.db.trial(4)

    def test_inconsistent_statistics_rejected(self):
        for path in (("wins",), ("trials", 2, "tier"), ("trials", 0, "elapsed"),
                     ("trials", 0, "transitions", 1, "consumed", "steam"),
                     ("trials", 1, "transitions", 0, "first_draw"),
                     ("trials", 2, "consumed", DATA), ("production", DATA, 0),
                     ("benches", "beam_data", "samples", 2)):
            with self.subTest(path=path):
                changed = deepcopy(self.db.d)
                item = changed
                for part in path[:-1]:
                    item = item[part]
                item[path[-1]] += 1
                with self.assertRaises(ValueError):
                    validate_capture(changed)

    def test_card_output_matches_engine_across_all_rigs(self):
        actual = self.res["trace"]["official_production"][DATA]
        lines = ("shaft", "shaft_pair", "shaft_triple", "optical_engineering-data", "beam_data", "tap_data")
        self.assertEqual(actual, [sum(self.db.d["benches"][name]["samples"][i] for name in lines)
                                  for i in range(3)])

    def test_smelting_and_data(self):
        item = self.db.bill({DATA: 1})
        self.assertEqual(item.raw["iron-ore"], 42)
        self.assertEqual(item.raw["copper-ore"], 29)
        self.assertAlmostEqual(item.raw["crude-oil"], 100 / .45)
        self.assertEqual(item.raw["coal"], 5)
        self.assertEqual(item.work["er-mechanical-crafting"], 18)
        self.assertEqual(self.res["four_pack"]["raw"]["iron-ore"], 61.5)
        self.assertEqual(self.res["four_pack"]["raw"]["copper-ore"], 39)

    def test_refining_mass_balance(self):
        raw = self.db.bill({"petroleum-gas": 97.5}, advanced=True)
        self.assertAlmostEqual(raw.raw["crude-oil"], 100)
        self.assertAlmostEqual(raw.raw["water"], 132.5)
        saved = self.db.bill({"petroleum-gas": 85, "lubricant": 25}, advanced=True)
        self.assertAlmostEqual(saved.raw["crude-oil"], 100)
        self.assertAlmostEqual(saved.cycles["heavy-oil-cracking"], 0)
        with self.assertRaises(ValueError):
            self.db.bill({"lubricant": 15})

    def test_branch_no_retroactive_gain(self):
        optics = self.res["routes"]["optics"]
        self.assertEqual(optics["extra_packs"][PACKS[2]], 450)
        self.assertGreater(optics["batches"]["advanced-circuit"], 0)
        self.assertAlmostEqual(self.db.bill({DATA: 1}, "optics").cycles["er-optical-engineering-data"], .8)
        beam = self.res["routes"]["beam"]
        self.assertEqual(beam["batches"]["er-shaft-endurance-test"], 1800)
        self.assertEqual(beam["batches"]["er-beam-engineering-data"], 1515)
        self.assertEqual(beam["throughput"][MATRIX], 1595)

    def test_window_rates_and_costs(self):
        for bench in ("shaft", "shaft_pair", "shaft_triple"):
            self.assertAlmostEqual(self.db.rate(bench), 60 / 9)
        self.assertEqual(self.db.rate("matrix_5"), 0)
        self.assertEqual(self.db.rate("matrix_6"), 8)
        self.assertEqual(self.db.rate("tap_matrix"), 8)
        self.assertEqual(self.db.rate("tap_data"), 32)
        self.assertEqual(self.db.d["linear_watts"], 20_000_000)

    def test_full_reference_total(self):
        goals = Counter(CORE) + Counter(self.db.trial(1)["items"]) + self.db.research(self.db.closure(WIN))[0]
        one = self.db.bill(goals)
        two = self.db.campaign()[0]
        for k in set(one.raw) | set(two.raw):
            self.assertAlmostEqual(one.raw[k], two.raw[k])
        self.assertAlmostEqual(two.raw["iron-ore"], 532437.4)
        self.assertEqual(two.gross[MATRIX], 80)
        self.assertEqual(two.gross[DATA], 7860)

    def test_windows_and_sensitivity(self):
        fast = ramp(self.db, 20, 7, 1, .8, 3, 10, 100)
        self.assertAlmostEqual(fast["required_active_per_min"], 7860 / 576)
        self.assertAlmostEqual(fast["max_trial_research_in_budget"], 7290)
        self.assertAlmostEqual(fast["defense_extra_per_hour"]["iron-ore"], 400)
        self.assertEqual((fast["steady_wheels"], fast["steady_labs"]), (3, 10))
        self.assertLess(fast["example_calendar_hours"], 20)
        self.assertGreater(ramp(self.db, 20, 7, 1, .8, 2, 10)["example_calendar_hours"], 20)
        with self.assertRaises(ValueError):
            ramp(self.db, 20, 18, 2, .8, 3, 10)

    def test_repeatable_levels(self):
        rates = long_term(self.db)
        self.assertEqual(self.db.t[INFINITE[0]]["prices"][:4], [500, 750, 1125, 1687])
        self.assertEqual(rates["rounds"][0]["nominal"], 2000)
        self.assertEqual(rates["rounds"][0]["with_lab_bonus"], 500 + 3 * 455)
        self.assertEqual((rates["no_bonus_rounds"], rates["lab_bonus_rounds"]), (13, 15))
        self.assertEqual(self.res["late_tech"]["extra_packs"][DATA], 14450)

    def test_survey(self):
        survey = json.loads(BASELINE.with_name("maps.json").read_text(encoding="utf-8"))
        self.assertTrue(all(survey[k] for k in ("pollution", "evolution", "expansion")))
        self.assertTrue(all(x == 1 for control in survey["controls"].values() for x in control.values()))
        self.assertEqual(len({r["seed"] for r in survey["maps"]}), 5)
        self.assertEqual(self.res["map_samples"][256]["solids_and_oil_presence"]["shaft"], 1)


if __name__ == "__main__":
    unittest.main()
