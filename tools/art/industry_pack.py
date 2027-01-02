"""Pack/verify Blender inventory renders and produce review sheets.

python -B tools/art/industry_pack.py --raw RAW --preview OUT --install
python -B tools/art/industry_pack.py --check --verify-raw RAW --preview OUT

Use --targets for subset previews. OUT/industry-sprites.json contains entries
for graphics/manifest.json's sprites object. This tool never rewrites shared
manifests. --check compares the installed set to the models and Lua bindings.
"""
import argparse
import json
import os
import re
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
MOD = HERE.parents[1] / "mod"
ART = MOD / "graphics" / "industry-art"
if __package__:
    from . import icon_manifest
else:
    import icon_manifest

TABS = ["tab-logistics", "tab-engineering-revolution", "tab-er-thermal-process",
        "tab-production", "tab-intermediate-products", "tab-combat"]
START = ["er-hand-crank", "er-windmill", "er-shaft", "er-mechanical-drill",
         "er-mechanical-assembler", "er-research-center", "er-firebox",
         "er-heat-pipe", "er-basic-smelter"]


def catalog():
    return icon_manifest.models("industry")


def bindings(names):
    lua = (MOD / "prototypes" / "industry_art.lua").read_text(encoding="utf8")
    rows = re.findall(r'\["([\w-]+)"\]\s*=\s*"([\w-]+)"', lua)
    bound = dict(rows)
    if len(bound) != len(rows):
        raise ValueError("Duplicate Lua inventory binding")
    if bound.keys() != set(names):
        raise ValueError(f"Lua model mismatch: {sorted(bound.keys() ^ set(names))}")
    return bound


def prepare(path, size):
    with Image.open(path) as src:
        if src.mode != "RGBA" or src.width != src.height or src.width < size*2:
            raise ValueError(f"Expected an oversampled RGBA render: {path}")
        box = src.getbbox()
        if not box or min(box[:2]) == 0 or max(box[2:]) == src.width:
            raise ValueError(f"Empty or clipped render: {path}")
        # Fit an unscaled square around the full silhouette, then resample
        # once with premultiplied alpha. The game supplies the GUI shadow.
        w, h = box[2]-box[0], box[3]-box[1]
        side = round(max(w, h)*1.067)
        canvas = Image.new("RGBA", (side, side))
        canvas.paste(src.crop(box), ((side-w)//2, (side-h)//2))
        image = canvas.resize((size, size), Image.Resampling.LANCZOS)
    alpha = image.getchannel("A").point(lambda a: a if a > 5 else 0)
    image = ImageEnhance.Color(image).enhance(1.21)
    image = ImageEnhance.Contrast(image).enhance(1.16)
    image = image.filter(ImageFilter.UnsharpMask(.83, 63, 4))
    image.putalpha(alpha)
    image.paste((0, 0, 0, 0), (0, 0, size, size), alpha.point(lambda a: 0 if a else 255))
    return image


def pack(path, output, size):
    prepare(path, size).save(output, optimize=True)


def sheet(images, out, px, cols, *, labels=False, background="#262527"):
    if not images:
        return
    cols = min(cols, len(images))
    w, h = (max(148, px+12), px+35) if labels else (px+px//4, px+px//4)
    rows = (len(images)+cols-1)//cols
    canvas = Image.new("RGB", (cols*w+12, rows*h+12), "#171619")
    draw = ImageDraw.Draw(canvas)
    for i, (name, image) in enumerate(images.items()):
        x, y = 6+i % cols*w, 6+i//cols*h
        draw.rectangle((x, y, x+w-3, y+h-3), fill=background)
        im = image.resize((px, px), Image.Resampling.LANCZOS)
        dx, dy = x+(w-px)//2-1, y+(6 if labels else (h-px)//2-1)
        canvas.paste(im, (dx, dy), im)
        if labels:
            draw.text((x+w//2, y+px+18), name.removeprefix("er-").removeprefix("tab-"),
                      fill="#f3deb8", anchor="mm", font=ImageFont.load_default())
    canvas.save(out)


def startup(images, out):
    keys = [k for k in START if k in images]
    if not keys:
        return
    canvas = Image.new("RGB", (max(440, 44*len(keys)+20), 200), "#1d1c1e")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    for i, key in enumerate(keys):
        model = "shaft-10" if key == "er-shaft" else key[3:]
        old_path = MOD / "graphics" / "works" / model / "icon.png"
        if not old_path.exists():
            old_path = MOD / "graphics" / "icons" / (key+".png")
        old = Image.open(old_path).convert("RGBA") if old_path.exists() else None
        for row, img in enumerate((old, images[key], images[key], images[key])):
            x, y = 13+i*44, 12+row*46
            draw.rectangle((x, y, x+39, y+39), fill=("#272527", "#272527", "#272527", "#ffc444")[row])
            if img:
                tile = img.resize((32, 32), Image.Resampling.LANCZOS)
                if row == 3:
                    tile = ImageEnhance.Brightness(tile).enhance(.84)
                canvas.paste(tile, (x+4, y+4), tile)
            if row == 2:
                draw.text((x+37, y+36), str((3, 1, 15, 1, 8, 1, 1, 2, 1)[i]),
                          fill="white", font=font, anchor="rs", stroke_width=1, stroke_fill="black")
    canvas.save(out)


def layout_sheet(images, out):
    """Display the actual current main tabs and shaft rows at inventory scale."""
    layout_path = MOD / "prototypes" / "industry_layout.lua"
    if not all(name in images for name in TABS) or not layout_path.exists():
        return
    layout = layout_path.read_text(encoding="utf8")
    rows = ("er-shaft-sources", "er-shaft-loads", "er-transmission", "er-shaft-auxiliaries")
    canvas = Image.new("RGB", (446, 269), "#262426")
    draw = ImageDraw.Draw(canvas)
    for i, key in enumerate(TABS):
        x = 7+72*i
        draw.rectangle((x, 6, x+70, 77), fill="#ffbe49" if i == 1 else "#8d8987")
        im = images[key].resize((64, 64), Image.Resampling.LANCZOS)
        canvas.paste(im, (x+3, 9), im)
    for j, row in enumerate(rows):
        match = re.search(r'arrange\("' + row + r'",\s*\{([^}]+)\}', layout)
        if not match:
            continue
        names = re.findall(r'"([\w-]+)"', match.group(1))
        for i in range(10):
            x, y = 10+i*43, 89+j*43
            draw.rectangle((x, y, x+39, y+39), fill="#201e20", outline="#151315")
            if i < len(names) and names[i] in images:
                im = images[names[i]].resize((32, 32), Image.Resampling.LANCZOS)
                canvas.paste(im, (x+4, y+4), im)
    canvas.save(out)


def verify_dump(path, bindings):
    """Check a real Factorio --dump-data result. Never launch a shared profile."""
    raw = json.loads(path.read_text(encoding="utf8"))
    prefix = "__engineering-revolution__/graphics/industry-art/"
    items = {}
    for kind in ("item", "item-with-entity-data", "rail-planner"):
        items.update({n: it for n, it in raw.get(kind, {}).items() if it.get("place_result")})
    missing = {n for n in items if n.startswith("er-")} - bindings.keys()
    if missing:
        raise ValueError(f"New ER placeables need original inventory art: {sorted(missing)}")
    checked = {"items": 0, "entities": 0, "recipes": 0, "groups": 0, "alternates": 0,
               "badges": 0, "ammo_categories": 0}

    def check(prototype, stem, what, size=64):
        wanted = prefix+stem+".png"
        if (not prototype or prototype.get("icon") != wanted or
                prototype.get("icon_size") != size or prototype.get("icons")):
            raise ValueError(f"{path.name}: expected {wanted} at {size}px on {what}")
        checked[what] += 1

    for name, kind in bindings.items():
        if name.startswith("tab-"):
            group = raw["item-group"].get(kind)
            if group or name in TABS:
                check(group, name, "groups", 128)
            continue
        item = items.get(name)
        if not item:
            if name.startswith("er-"):
                raise ValueError(f"Missing ER item {name}")
            continue  # optional prototype
        check(item, name, "items")
        check(raw[kind][item["place_result"]], name, "entities")
        if item["type"] == "rail-planner":
            for rail in item["rails"]:
                if rail not in {item["place_result"], "rail-ramp"}:
                    check(raw[rail.removeprefix("er-water-")][rail], name, "entities")
        if name in raw["recipe"]:
            check(raw["recipe"][name], name, "recipes")
    for name, recipe in raw["recipe"].items():
        if not name.startswith("er-") or name.endswith("-recycling"):
            continue
        results = recipe.get("results")
        if not isinstance(results, list) or len(results) != 1:
            continue
        result = results[0].get("name")
        if result == name or result not in bindings:
            continue
        layers = recipe.get("icons") or [recipe]
        if layers[0].get("icon") != prefix+result+".png" or len(layers) < 2:
            raise ValueError(f"Check alternate product art and route marker on {name}")
        checked["alternates"] += 1
    # The equipment grid has a sprite of its own. The other four references
    # live outside item/recipe/tool and can be missed by a layer refresh.
    for name, model in (("er-mod-thermal-insulation", "er-heat-pipe"),
                        ("er-mod-precision-metrology", "er-focusing-lens")):
        layers = raw["module"][name]["icons"]
        if len(layers) != 2 or layers[1].get("scale") != .25 or layers[1].get("shift") != [8, 8]:
            raise ValueError(f"Check module badge placement on {name}")
        check(layers[1], model, "badges")
    for name, model in (("er-steam", "er-steam-turret"), ("er-cryo", "er-cryo-turret")):
        category = raw["ammo-category"][name]
        layers = category.get("icons") or [category]
        if len(layers) != 1:
            raise ValueError(f"Check ammo category icon on {name}")
        check(layers[0], model, "ammo_categories")
    sprite = raw["battery-equipment"]["er-flywheel-cell"]["sprite"]
    if (sprite["filename"] != prefix + "er-flywheel.png"
            or sprite["size"] != 64 or sprite["scale"] != .5):
        raise ValueError("Check the flywheel cell equipment sprite")
    checked["equipment"] = 1
    actual = sorted(TABS, key=lambda t: raw["item-group"][t[4:]]["order"])
    if actual != TABS:
        raise ValueError(f"Unexpected main tab order: {actual}")
    print(f"[industry] {path}: {checked}")


def main():
    # The catalog is also imported by offline tests without the full build tool.
    sys.path.insert(0, str(HERE.parent))
    from build_sprites import validate_png

    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--raw", type=Path)
    mode.add_argument("--check", action="store_true")
    parser.add_argument("--preview", type=Path)
    parser.add_argument("--verify-raw", type=Path, help="Compare installed pixels with existing renders in memory")
    parser.add_argument("--targets")
    parser.add_argument("--install", action="store_true")
    parser.add_argument("--dump", type=Path, action="append", help="Check a Factorio data-raw-dump.json")
    args = parser.parse_args()
    if args.verify_raw and not args.check:
        parser.error("--verify-raw requires --check")
    if args.install and (args.check or args.targets):
        parser.error("--install requires a full set of renders")
    if args.raw and not (args.preview or args.install):
        parser.error("Supply --preview or --install")
    if args.dump and (not args.check or args.targets):
        parser.error("--dump requires --check on the complete model set")
    names = catalog()
    partial = args.targets is not None
    if partial:
        selected = args.targets.split(",")
        if set(selected) - set(names):
            parser.error(f"Unknown targets {sorted(set(selected)-set(names))}")
        names = selected
    output = ART if args.install or args.check else args.preview / "packed"
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
    if args.check and not partial:
        disk = {path.stem for path in ART.glob("*.png")}
        if disk != set(names):
            raise ValueError(f"Installed model mismatch: {sorted(disk ^ set(names))}")
        ids = bindings(names)
        for path in args.dump or ():
            verify_dump(path, ids)
    images, entries = {}, icon_manifest.entries("industry", names)
    if args.raw:
        output.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=output.parent, prefix=".industry-pack-") as stage_dir:
            stage = Path(stage_dir)
            for name in names:
                size = entries["industry-"+name]["width"]
                path = stage / (name+".png")
                pack(args.raw / path.name, path, size)
                validate_png(path, size, size)
                with Image.open(path) as image:
                    images[name] = image.copy()
            if len({im.tobytes() for im in images.values()}) != len(names):
                raise ValueError("Identical raster used for multiple industry icons")
            output.mkdir(parents=True, exist_ok=True)
            for name in names:
                os.replace(stage / (name+".png"), output / (name+".png"))
    else:
        for name in names:
            size = entries["industry-"+name]["width"]
            path = output / (name+".png")
            validate_png(path, size, size)
            with Image.open(path) as image:
                images[name] = image.copy()
            if args.verify_raw:
                expected = prepare(args.verify_raw / path.name, size)
                if images[name].tobytes() != expected.tobytes():
                    raise ValueError(f"Installed pixels differ from the source render: {name}")
        if args.verify_raw:
            print(f"[industry] {len(names)} pixel matches from {args.verify_raw}")
        if len({im.tobytes() for im in images.values()}) != len(names):
            raise ValueError("Identical raster used for multiple industry icons")
    groups = {n: images[n] for n in TABS if n in images}
    groups.update({n: i for n, i in images.items() if n.startswith("tab-")})
    items = {n: i for n, i in images.items() if n not in groups}
    print(f"[industry] checked {len(items)} items and {len(groups)} groups in {output}")
    if args.preview:
        folder = args.preview
        sheet(items, folder/"items-32.png", 32, 12)
        sheet(items, folder/"items-64.png", 64, 8, labels=True)
        sheet(groups, folder/"groups-64.png", 64, 6, background="#8e8984")
        sheet(groups, folder/"groups-128.png", 128, 6, labels=True)
        layout_sheet(images, folder/"shaft-layout.png")
        startup(items, folder/"startup.png")
        (folder/"industry-sprites.json").write_text(json.dumps(entries, indent=2)+"\n", encoding="utf8")


if __name__ == "__main__":
    main()
