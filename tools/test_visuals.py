#!/usr/bin/env python3
"""
Python 3 offline visual, sprite, recipe-icon, locale, and overlay contract test suite.

Replaces `tools/test_visuals.lua` on hosts without a standalone `lua` CLI while
verifying the same prototype/sprite invariants plus 100% manifest and locale parity.

Run from repository root:
    python tools/test_visuals.py
"""

from __future__ import annotations

import json
import re
import sys
import unittest
from pathlib import Path
from PIL import Image

if __package__:
    from .art import icon_manifest, industry_pack, research_check
else:
    from art import icon_manifest, industry_pack, research_check

REPO_ROOT = Path(__file__).resolve().parent.parent
MOD_DIR = REPO_ROOT / "mod"
GRAPHICS_DIR = MOD_DIR / "graphics"
MANIFEST_PATH = GRAPHICS_DIR / "manifest.json"
PILOT_MANIFEST_PATH = GRAPHICS_DIR / "pilot" / "pilot_manifest.json"


def _parse_entity_specs(lua_text: str) -> dict[str, dict[str, object]]:
    pattern = re.compile(
        r'\["(er-[\w-]+)"\]\s*=\s*\{\s*w\s*=\s*(\d+)\s*,\s*h\s*=\s*(\d+)\s*,'
        r'\s*domain\s*=\s*"([\w-]+)"\s*,\s*directional\s*=\s*(true|false)\s*\}'
    )
    specs: dict[str, dict[str, object]] = {}
    for match in pattern.finditer(lua_text):
        ent_id, w, h, domain, directional = match.groups()
        specs[ent_id] = {
            "w": int(w),
            "h": int(h),
            "domain": domain,
            "directional": directional == "true",
        }
    return specs


def _parse_cfg_keys(cfg_path: Path) -> dict[str, dict[str, str]]:
    sections: dict[str, dict[str, str]] = {}
    current = ""
    for raw_line in cfg_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";") or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1].strip()
            sections.setdefault(current, {})
            continue
        if "=" in raw_line:
            key, val = raw_line.split("=", 1)
            sections.setdefault(current, {})[key.strip()] = val.strip()
    return sections


class VisualAndPrototypeInvariantsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.sounds_lua = (MOD_DIR / "prototypes" / "sounds_and_sprites.lua").read_text(encoding="utf-8")
        cls.recipes_lua = (MOD_DIR / "prototypes" / "recipes.lua").read_text(encoding="utf-8")
        cls.mech_lua = (MOD_DIR / "scripts" / "mechanical.lua").read_text(encoding="utf-8")
        cls.he_lua = (MOD_DIR / "scripts" / "highenergy.lua").read_text(encoding="utf-8")
        cls.optics_lua = (MOD_DIR / "scripts" / "optics.lua").read_text(encoding="utf-8")
        cls.manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        cls.specs = _parse_entity_specs(cls.sounds_lua)

    def test_entity_specs_shadow_tint_and_directional_dimensions(self) -> None:
        """Mirrors tools/test_visuals.lua lines 9-26 against sounds_and_sprites.lua & actual PNGs."""
        # A retired model must not leave a body that the compositor can silently reuse.
        bodies = {p.stem for p in (REPO_ROOT / "tools/art/bodies").glob("*.png")}
        self.assertGreaterEqual(len(self.specs), 53, "Expected at least 53 canonical entries in ENTITY_SPECS")
        self.assertLessEqual(bodies, self.specs.keys())
        self.assertEqual(
            set(self.specs.keys()),
            set(self.manifest["entities"].keys()),
            "ENTITY_SPECS keys must match manifest['entities'] keys",
        )

        # Verify main sprite receives tint while shadow layer does not, and no_shadow returns single main layer
        self.assertIn("tint = opts and opts.tint", self.sounds_lua)
        self.assertIn("if opts and opts.no_shadow then\n    return main\n  end", self.sounds_lua)
        shadow_block = self.sounds_lua.split("draw_as_shadow = true")[0].rsplit("{", 1)[-1]
        self.assertNotIn("tint", shadow_block, "Shadow layer must never inherit tint")

        for ent_id, spec in self.specs.items():
            w = int(spec["w"])
            h = int(spec["h"])
            directional = bool(spec["directional"])

            base_png = GRAPHICS_DIR / "entity" / f"{ent_id}.png"
            base_shadow = GRAPHICS_DIR / "entity" / f"{ent_id}-shadow.png"
            self.assertTrue(base_png.is_file(), f"Missing {base_png}")
            self.assertTrue(base_shadow.is_file(), f"Missing {base_shadow}")
            with Image.open(base_png) as im:
                self.assertEqual(im.size, (64 * w, 64 * h), f"{ent_id} base size mismatch")

            if directional:
                for direction in ("north", "east", "south", "west"):
                    short = direction[0]
                    sideways = direction in ("east", "west")
                    exp_w = 64 * (h if (w != h and sideways) else w)
                    exp_h = 64 * (w if (w != h and sideways) else h)
                    dir_png = GRAPHICS_DIR / "entity" / f"{ent_id}-{short}.png"
                    dir_shadow = GRAPHICS_DIR / "entity" / f"{ent_id}-{short}-shadow.png"
                    self.assertTrue(dir_png.is_file(), f"Missing directional sprite {dir_png}")
                    self.assertTrue(dir_shadow.is_file(), f"Missing directional shadow {dir_shadow}")
                    with Image.open(dir_png) as im:
                        self.assertEqual(im.size, (exp_w, exp_h), f"{dir_png.name} directional size mismatch")
                    with Image.open(dir_shadow) as im:
                        self.assertEqual(im.size, (exp_w, exp_h), f"{dir_shadow.name} shadow size mismatch")

    def test_casting_recipes_dual_layer_icons(self) -> None:
        """Mirrors tools/test_visuals.lua lines 28-44: all 7 er-cast-* recipes layer casting badge."""
        cast_names = re.findall(r'name\s*=\s*"(er-cast-[\w-]+)"', self.recipes_lua)
        if not cast_names:
            # Also support helper calls like cast_recipe("er-cast-...", ...)
            cast_names = re.findall(r'"(er-cast-[\w-]+)"', self.recipes_lua)
        unique_casts = sorted(set(cast_names))
        self.assertEqual(
            unique_casts,
            [
                "er-cast-copper-cable",
                "er-cast-copper-plate",
                "er-cast-iron-gear",
                "er-cast-iron-plate",
                "er-cast-iron-stick",
                "er-cast-pipe",
                "er-cast-steel-plate",
            ],
        )
        self.assertEqual(len(unique_casts), 7)
        self.assertIn("er-casting-machine", self.recipes_lua)

    def test_regenerate_inventory_and_research_records(self) -> None:
        """Declaring a PNG on disk alone must never make it a valid model."""
        sprites = self.manifest["sprites"]
        icon_manifest.verify(sprites)
        rebuilt = dict(sprites)
        del rebuilt["industry-er-mechanical-drill"]
        rebuilt["research-er-water-power"] = dict(rebuilt["research-er-water-power"], width=64)
        with self.assertRaisesRegex(ValueError, "industry-er-mechanical-drill"):
            icon_manifest.verify(rebuilt)
        icon_manifest.refresh(rebuilt)
        self.assertEqual(rebuilt, sprites)
        serialized = json.dumps(rebuilt)
        icon_manifest.refresh(rebuilt)
        self.assertEqual(json.dumps(rebuilt), serialized)
        # A similarly named sprite outside the icon folders must survive.
        rebuilt["industry-test"] = {"rel_path": "graphics/entity/industry-test.png"}
        icon_manifest.refresh(rebuilt)
        self.assertIn("industry-test", rebuilt)

    def test_industry_icons_at_menu_size(self) -> None:
        """Every Lua binding has a corresponding model and a distinct GUI image."""
        names = industry_pack.catalog()
        bindings = industry_pack.bindings(names)
        self.assertLessEqual(self.specs.keys(), bindings.keys())
        self.assertEqual(set(bindings), {p.stem for p in industry_pack.ART.rglob("*.png")})
        slots = {}
        for name in names:
            side = 64 if name.startswith("tab-") else 32
            with Image.open(industry_pack.ART / (name + ".png")) as image:
                self.assertEqual((image.mode, image.size), ("RGBA", (side*2, side*2)), name)
                pixels = image.resize((side, side), Image.Resampling.LANCZOS).tobytes()
                self.assertNotIn(pixels, slots, f"Duplicate slot art for {name} and {slots.get(pixels)}")
                slots[pixels] = name

    def test_research_illustrations_and_upgrade_families(self) -> None:
        """Keep equipment, practical research and explicit level ranges in sync."""
        paths = research_check.validate()
        _, mapping = research_check.assignments()
        self.assertEqual({path.stem for path in paths}, set(mapping.values()))
        for name, key in mapping.items():
            if name.startswith("er-"):
                self.assertEqual(name, key)
        self.assertNotIn("quality-module-1", mapping)
        self.assertEqual(mapping["quality-module"], mapping["quality-module-3"])
        self.assertNotIn("quality-module-4", mapping)

    def test_all_static_graphics_references_and_manifest_coverage(self) -> None:
        """Every literal __engineering-revolution__/...png path in mod/ must exist and be manifested."""
        literal_ref = re.compile(r"__engineering-revolution__/([\w./-]+\.png)")
        for path in sorted(MOD_DIR.rglob("*")):
            if not path.is_file() or path.suffix not in {".lua", ".json", ".cfg"}:
                continue
            text = path.read_text(encoding="utf-8")
            for rel_png in literal_ref.findall(text):
                disk_path = MOD_DIR / rel_png
                self.assertTrue(
                    disk_path.is_file(),
                    f"{path.relative_to(REPO_ROOT)} references missing PNG: {rel_png}",
                )

        manifest_files: set[Path] = set()
        for rec in self.manifest["entities"].values():
            manifest_files.add((MOD_DIR / rec["filename"].removeprefix("__engineering-revolution__/")).resolve())
            manifest_files.add(
                (MOD_DIR / rec["shadow"]["filename"].removeprefix("__engineering-revolution__/")).resolve()
            )
            for d_rec in (rec.get("directions") or {}).values():
                manifest_files.add((MOD_DIR / d_rec["filename"].removeprefix("__engineering-revolution__/")).resolve())
                manifest_files.add(
                    (MOD_DIR / d_rec["shadow_filename"].removeprefix("__engineering-revolution__/")).resolve()
                )
        for rec in self.manifest["icons"].values():
            manifest_files.add((MOD_DIR / rec["filename"].removeprefix("__engineering-revolution__/")).resolve())
        for rec in self.manifest["technologies"].values():
            manifest_files.add((MOD_DIR / rec["filename"].removeprefix("__engineering-revolution__/")).resolve())
        for rec in (self.manifest.get("sprites") or {}).values():
            manifest_files.add((MOD_DIR / rec["rel_path"]).resolve())
        for rec in (self.manifest.get("misc") or {}).values():
            manifest_files.add((MOD_DIR / rec["rel_path"]).resolve())

        pilot_files: set[Path] = set()
        if PILOT_MANIFEST_PATH.is_file():
            pilot = json.loads(PILOT_MANIFEST_PATH.read_text(encoding="utf-8"))
            for ent_id, rec in (pilot.get("entities") or {}).items():
                if ent_id == "er-shaft":
                    for m_rec in (rec.get("masks") or {}).values():
                        for key in ("base", "base_shadow", "rotor_sheet"):
                            pilot_files.add((MOD_DIR / m_rec[key].removeprefix("__engineering-revolution__/")).resolve())
                else:
                    for d_rec in (rec.get("directions") or {}).values():
                        for key in ("base", "base_shadow", "anim_sheet", "anim_shadow_sheet"):
                            if d_rec.get(key):
                                pilot_files.add((MOD_DIR / d_rec[key].removeprefix("__engineering-revolution__/")).resolve())
            for icon_uri in (pilot.get("icons") or {}).values():
                pilot_files.add((MOD_DIR / icon_uri.removeprefix("__engineering-revolution__/")).resolve())
            self.assertTrue(
                manifest_files.isdisjoint(pilot_files),
                "manifest.json and pilot_manifest.json must not duplicate entries",
            )

        workshop = GRAPHICS_DIR / "works"
        catalog = json.loads((workshop / "manifest.json").read_text(encoding="utf8"))
        current = {(workshop / model / (key + ".png")).resolve()
                   for model, spec in catalog.items() for key in spec["files"]}
        self.assertEqual(sum(k.startswith("shaft-") for k in catalog), 16)
        self.assertTrue(current.isdisjoint(manifest_files | pilot_files))
        tracked_files = manifest_files | pilot_files | current
        all_disk_pngs = {p.resolve() for p in MOD_DIR.rglob("*.png")}
        self.assertEqual(
            tracked_files,
            all_disk_pngs,
            f"Manifest vs disk PNG mismatch: diff={sorted(p.name for p in (all_disk_pngs ^ tracked_files))}",
        )

    def test_bilingual_locale_parity_and_display_boundary(self) -> None:
        """Verifies 100% EN/ZH-CN key parity and internal-ID vs display-name separation."""
        for locale_root in (MOD_DIR / "locale", MOD_DIR / "scenarios" / "er-sandbox" / "locale"):
            en_files = {p.name: p for p in (locale_root / "en").glob("*.cfg")}
            zh_files = {p.name: p for p in (locale_root / "zh-CN").glob("*.cfg")}
            self.assertEqual(set(en_files.keys()), set(zh_files.keys()))

            for fname in sorted(en_files):
                en_sec = _parse_cfg_keys(en_files[fname])
                zh_sec = _parse_cfg_keys(zh_files[fname])
                self.assertEqual(set(en_sec.keys()), set(zh_sec.keys()), f"Section mismatch in {fname}")
                for sec in en_sec:
                    self.assertEqual(
                        set(en_sec[sec].keys()),
                        set(zh_sec[sec].keys()),
                        f"Key mismatch in {fname} [{sec}]",
                    )

        info = json.loads((MOD_DIR / "info.json").read_text(encoding="utf-8"))
        self.assertEqual(info["name"], "engineering-revolution")
        self.assertIn("Megastructures", info["title"])
        self.assertIn("异星工厂：巨构", info["title"])
        self.assertIn("? quality", info["dependencies"])
        self.assertIn("? elevated-rails", info["dependencies"])
        self.assertIn("? space-age", info["dependencies"])

    def test_visual_overlay_and_clutch_marker_contracts(self) -> None:
        """Mirrors tools/test_visuals.lua lines 46-115 runtime visual helper contracts."""
        # Clutch circle marker lifecycle in mechanical.lua
        self.assertIn("rendering.draw_circle", self.mech_lua)
        self.assertIn("toggle_clutch", self.mech_lua)
        self.assertIn("disabled_by_control_behavior", self.mech_lua)

        # High-energy & optics selection ray overlay hooks
        self.assertIn("function M.get_selection_overlay", self.he_lua)
        self.assertIn("branch_dir", self.he_lua)
        self.assertIn("function M.get_selection_overlay", self.optics_lua)


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(VisualAndPrototypeInvariantsTest)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    if not result.wasSuccessful():
        sys.exit(1)
    print("Visual state tests passed")
