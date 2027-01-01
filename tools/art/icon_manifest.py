"""Generate the two icon sets from the renderer registries, without importing bpy.

A PNG on disk cannot register itself. Each miniature needs a literal decorator
in a module that its Blender entry point actually imports.
"""
import ast
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
DECORATORS = {"industry": "icon", "research": "subject"}


def models(kind):
    renderer = HERE / f"{kind}_render.py"
    source = ast.parse(renderer.read_text(encoding="utf8"), str(renderer))
    imports = {alias.name for node in source.body if isinstance(node, ast.Import)
               for alias in node.names}
    names = []
    for path in sorted(HERE.glob(f"{kind}_*.py")):
        tree = ast.parse(path.read_text(encoding="utf8"), str(path))
        for node in tree.body:
            for decorator in getattr(node, "decorator_list", ()):
                if (not isinstance(decorator, ast.Call)
                        or getattr(decorator.func, "id", None) != DECORATORS[kind]):
                    continue
                if path.stem not in imports:
                    raise ValueError(f"{renderer.name} does not import {path.name}")
                name = ast.literal_eval(decorator.args[0])
                if not re.fullmatch(r"[a-z0-9-]+", name) or name in names:
                    raise ValueError(f"Invalid or duplicate {kind} model: {name}")
                names.append(name)
    if not names:
        raise ValueError(f"Missing {kind} models")
    return names


def entries(kind, names):
    """The original icons and technologies tables assume other directories."""
    result = {}
    for name in sorted(names):
        size = 256 if kind == "research" else 128 if name.startswith("tab-") else 64
        path = f"graphics/{kind}-art/{name}.png"
        result[f"{kind}-{name}"] = {
            "filename": "__engineering-revolution__/" + path,
            "rel_path": path, "width": size, "height": size, "is_shadow": False,
        }
    return result


def generated():
    return {key: value for kind in DECORATORS
            for key, value in entries(kind, models(kind)).items()}


def _managed(record):
    return record["rel_path"].startswith(("graphics/industry-art/", "graphics/research-art/"))


def refresh(sprites):
    """Replace just the two icon sets. Preserve other sprite records and order."""
    expected = generated()
    for key in expected.keys() & sprites.keys():
        if not _managed(sprites[key]):
            raise ValueError(f"Existing sprite would be overwritten: {key}")
    for key in [key for key, record in sprites.items() if _managed(record)]:
        del sprites[key]
    sprites.update(expected)


def verify(sprites):
    expected = generated()
    current = {key: value for key, value in sprites.items()
               if key in expected or _managed(value)}
    changed = sorted(k for k in current.keys() | expected.keys() if current.get(k) != expected.get(k))
    if changed:
        raise ValueError(f"Icon manifest differs from the models: {changed}. "
                         "Run tools/build_sprites.py --refresh-icon-manifest.")
