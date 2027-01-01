"""Build 256px research icons and review them on the list and details backdrops.

python -B tools/art/research_check.py --pack RAW --sheets PREVIEWS
python -B tools/art/research_check.py --sheets PREVIEWS
python -B tools/art/research_check.py --preview RAW --sheets PREVIEWS

The first command packs a full Blender run. The second only inspects shipped
assets. --preview allows incomplete or low-sample studies without touching mod/.
These sheets approximate the colours and slot sizes in the technology UI.
"""
import argparse
import json
from hashlib import sha256
from itertools import combinations
from pathlib import Path
import re

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

if __package__:
    from . import icon_manifest
else:
    import icon_manifest

HERE = Path(__file__).resolve().parent
MOD = HERE.parents[1] / "mod"
OUTPUT = MOD / "graphics/research-art"
SIZE = 256


def catalog_names():
    source = (MOD / "prototypes/tech_catalog.lua").read_text(encoding="utf-8")
    ids = re.findall(r'^\s*name\s*=\s*"(er-[\w-]+)"', source, re.MULTILINE)
    if not ids or len(set(ids)) != len(ids):
        raise ValueError("Check research IDs in the technology catalog")
    return ids


def assignments():
    """Keep upgrade levels on the family illustration chosen by the data stage."""
    lua = (MOD / "prototypes/research_art.lua").read_text(encoding="utf-8")
    ranges = re.findall(r'^\s*\["([a-z0-9-]+)"\]\s*=\s*\{(\d+),\s*(\d+)\}', lua, re.MULTILINE)
    individual = re.findall(r'^\s*"([a-z0-9-]+)",?$', lua, re.MULTILINE)
    # These two modules register equipment technologies separately. Do not let
    # them quietly fall back to the old composite badge art when the DAG moves.
    extras = set()
    for path in ("armor.lua", "defense.lua"):
        module = (MOD / "prototypes" / path).read_text(encoding="utf-8")
        extras.update(re.findall(
            r'(?:research\(\s*|defensive_technology\(\s*|type\s*=\s*"technology",\s*name\s*=\s*)'
            r'"(er-[a-z0-9-]+)"', module,
        ))
    if extras != {key for key in individual if key.startswith("er-")}:
        raise ValueError("Check the armour and defence research assignments")
    singles = catalog_names() + individual
    names = singles + [family for family, _, _ in ranges]
    if not ranges or not individual or len(set(names)) != len(names):
        raise ValueError("Missing or overlapping research art families")
    mapping = dict(zip(singles, singles))
    for family, first, last in ranges:
        start = int(first)
        if start == 0:
            mapping[family] = family
            start = 2
        for level in range(start, int(last) + 1):
            mapping[f"{family}-{level}"] = family
    return names, mapping


def subjects():
    names, _ = assignments()
    models = icon_manifest.models("research")
    if sorted(models) != sorted(names):
        raise ValueError(f"Model/technology mismatch: {sorted(set(models) ^ set(names))}")
    return names


def verify_dump(path):
    _, wanted = assignments()
    installed = json.loads(path.read_text(encoding="utf8"))["technology"]
    missing = {name for name in wanted if name.startswith("er-")} - installed.keys()
    if missing:
        raise ValueError(f"Missing ER technologies: {sorted(missing)}")
    prefix = "__engineering-revolution__/graphics/research-art/"
    seen = set()
    count = 0
    for name, tech in installed.items():
        if tech.get("hidden"):
            continue
        if name not in wanted:
            if name.startswith("er-") or tech.get("icon", "").startswith(prefix):
                raise ValueError(f"Unexpected research art assignment: {name}")
            continue
        key = wanted[name]
        if (tech.get("icon") != prefix + key + ".png"
                or tech.get("icons") or tech.get("icon_size") != SIZE):
            raise ValueError(f"Expected {key} research art on {name}")
        seen.add(key)
        count += 1
    print(f"[research] {path}: {count} visible technologies, {len(seen)} illustrations")


def validate():
    """Check shipped paths, alpha bounds, content and list-size silhouettes."""
    names = subjects()
    paths = {name: (OUTPUT / f"{name}.png").resolve() for name in names}
    delta = set(paths.values()) ^ {path.resolve() for path in OUTPUT.rglob("*.png")}
    if delta:
        raise AssertionError(f"Check research-art coverage: {sorted(p.name for p in delta)}")
    signatures, masks = {}, {}
    for name, path in paths.items():
        with Image.open(path) as art:
            if (art.format, art.mode, art.size) != ("PNG", "RGBA", (SIZE, SIZE)):
                raise AssertionError(f"{name}: expected 256x256 RGBA PNG")
            alpha = art.getchannel("A")
            extent = alpha.point(lambda a: 255 if a >= 128 else 0).getbbox()
            if not extent or min(*extent[:2], SIZE-extent[2], SIZE-extent[3]) < 3:
                raise AssertionError(f"{name}: empty or clipped")
            left, top, right, bottom = extent
            if max(right-left, bottom-top) < 220:
                raise AssertionError(f"{name}: poorly fitted in the technology slot")
            icon = art.resize((64,64), Image.Resampling.LANCZOS)
            digest = sha256(icon.tobytes()).digest()
            if digest in signatures:
                raise AssertionError(f"{name}: repeats {signatures[digest]} at list size")
            signatures[digest] = name
            mask = icon.getchannel("A").point(lambda a: 255 if a >= 128 else 0, mode="1")
            bits = int.from_bytes(mask.tobytes(), "big")
            if not 500 < bits.bit_count() < 3500:
                raise AssertionError(f"{name}: insufficient or excessive visible area")
            masks[name] = bits
    # Detect trivial recolours and badge swaps independently of the RGB data.
    for first, second in combinations(names, 2):
        a, b = masks[first], masks[second]
        if (a & b).bit_count() > .94 * (a | b).bit_count():
            raise AssertionError(f"Check near-identical silhouettes: {first}, {second}")
    return set(paths.values())


def prepare(path, size=SIZE):
    with Image.open(path) as raw:
        if raw.mode != "RGBA" or raw.width != raw.height or raw.width < size:
            raise ValueError(f"Expected a square RGBA render of at least {size}px: {path}")
        # Pillow resamples RGBA in premultiplied space, including the edges.
        face = raw.resize((size, size), Image.Resampling.LANCZOS)
    metal = ImageEnhance.Color(face.convert("RGB")).enhance(1.12)
    metal = metal.filter(ImageFilter.UnsharpMask(radius=1.6, percent=48, threshold=8))
    alpha = face.getchannel("A")
    metal.putalpha(alpha)
    # A half-pixel keyline at 64px separates bright emitters from the red
    # and amber technology cells. It follows the outline, with no backdrop.
    edge = alpha.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.95))
    art = Image.new("RGBA", face.size, "#151922")
    art.putalpha(edge.point(lambda a: round(.78*a)))
    art.alpha_composite(metal)
    return art


def sheet(entries, path, size, columns, *, list_view=False, plain=False):
    cols = min(columns, len(entries))
    cell = 70 if list_view else size+18
    height = 85 if list_view else size+18
    rows = (len(entries) + cols-1) // cols
    board = Image.new("RGB", (cell*cols + 8, height*rows+8), "#282527")
    draw = ImageDraw.Draw(board)
    for i, (_, icon) in enumerate(entries):
        x = 4 + i % cols * cell
        y = 4 + i // cols * height
        if not plain:
            bg, edge = ("#c5ac74", "#f8e5a6") if i % cols < 2 else ("#ce5054", "#ed797c")
            margin = 69 if list_view else cell-1
            draw.rectangle((x,y,x+margin,y+margin), fill=bg, outline="#46282c")
            draw.line((x+1,y+1,x+margin-1,y+1),edge,width=2)
            if list_view:
                draw.rectangle((x+1,y+70,x+68,y+83), "#67500b" if i%cols <2 else "#80261f")
        tile = icon.resize((size, size), Image.Resampling.LANCZOS)
        pos = (x+(cell-size)//2,y+(cell-size)//2)
        board.paste(tile, pos, mask=tile.getchannel("A"))
    board.save(path)


def review(entries, directory):
    if not entries:
        raise ValueError("No research renders")
    directory.mkdir(parents=True, exist_ok=True)
    sheet(entries, directory / "list.png", 64, 7, list_view=True)
    sheet(entries, directory / "detail.png", 128, 7)
    sheet(entries, directory / "compact.png", 40, 10, plain=True)
    for start in range(0, len(entries), 16):
        sheet(entries[start:start+16], directory / f"large-{1+start//16}.png",
              256, 4, plain=True)
    (directory / "order.txt").write_text(
        "".join(f"{i+1:3} {name}\n" for i, (name, img) in enumerate(entries)),
        encoding="utf-8",
    )


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--preview", type=Path)
    group.add_argument("--pack", type=Path)
    group.add_argument("--verify-raw", type=Path, help="Compare installed pixels with existing renders in memory")
    parser.add_argument("--dump", type=Path, action="append", help="Check a Factorio data-raw-dump.json")
    parser.add_argument("--sheets", type=Path)
    args = parser.parse_args()
    if args.preview:
        if args.dump:
            parser.error("--dump checks installed research icons only")
        if not args.sheets:
            parser.error("--preview requires --sheets")
        renders = {p.stem: p for p in args.preview.glob("*.png")}
        # A complete preview and an installed review must use identical slots.
        ordered = list(dict.fromkeys(assignments()[0] + sorted(renders)))
        review([(name, prepare(renders[name])) for name in ordered if name in renders], args.sheets)
        return
    if args.pack:
        packed = {name: prepare(args.pack / f"{name}.png") for name in subjects()}
        OUTPUT.mkdir(parents=True, exist_ok=True)
        for name, face in packed.items():
            face.save(OUTPUT / f"{name}.png", optimize=True)
    print(f"Verified {len(validate())} research subjects")
    for path in args.dump or ():
        verify_dump(path)
    if args.verify_raw or args.sheets:
        entries = []
        for name in subjects():
            with Image.open(OUTPUT / f"{name}.png") as image:
                if args.verify_raw:
                    expected = prepare(args.verify_raw / f"{name}.png")
                    if image.tobytes() != expected.tobytes():
                        raise ValueError(f"Installed pixels differ from the source render: {name}")
                entries.append((name, image.copy()))
        if args.verify_raw:
            print(f"[research] {len(entries)} pixel matches from {args.verify_raw}")
        if args.sheets:
            review(entries, args.sheets)


if __name__ == "__main__":
    main()
