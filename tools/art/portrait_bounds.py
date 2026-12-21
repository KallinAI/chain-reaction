#!/usr/bin/env python3
"""Bake portrait framing without GPU readbacks during menu or HUD drawing.

Run after changing creature atlases or evolution layouts. Bounds use the same
one-pixel gutters, alpha threshold and fractional cells as the game renderer.
"""
import argparse
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "data/portrait_bounds.json"


def bounds(image, region):
    x, y, width, height = region
    left, top = int(x), int(y)
    cell = image.crop((left, top, left + int(width), top + int(height)))
    box = cell.getchannel("A").point(lambda alpha: 255 if alpha >= 8 else 0).getbbox()
    if box is None:
        return [0, 0, 1, 1]
    x1, y1, x2, y2 = box
    return [(x1 + left - x) / width, (y1 + top - y) / height,
            (x2 - x1) / width, (y2 - y1) / height]


def merge(rects):
    x = min(r[0] for r in rects)
    y = min(r[1] for r in rects)
    return [x, y, max(r[0] + r[2] for r in rects) - x,
            max(r[1] + r[3] for r in rects) - y]


def generate():
    images = {}
    result = {}
    for path in sorted((ROOT / "data/creatures").glob("*.json")):
        if path.name.startswith("_"):
            continue
        creature = json.loads(path.read_text())
        forms = creature.get("evolutions", []) or [{"look": {}}]
        rows = []
        for tier, form in enumerate(forms):
            look = creature.get("look", {}) | form.get("look", {})
            animation = creature.get("animation", {})
            atlas = animation.get("atlas", look.get("atlas"))
            if not atlas:
                rows.append({"idle": [0, 0, 1, 1], "motion": [0, 0, 1, 1]})
                continue
            if atlas not in images:
                with Image.open(ROOT / "assets/art" / atlas) as image:
                    images[atlas] = image.convert("RGBA")
            image = images[atlas]
            columns = 8 if animation else look.get("atlas_columns", 4)
            count = len(forms) if animation else look.get("atlas_rows", 2)
            w, h = image.width / columns, image.height / count
            indices = range(tier * 8, tier * 8 + 8) if animation else [look.get("sprite", 0)]
            rects = [bounds(image, ((index % columns) * w + 1,
                                   (index // columns) * h + 1, w - 2, h - 2))
                     for index in indices]
            rows.append({"idle": rects[0], "motion": merge(rects)})
        result[creature["id"]] = rows
    return json.dumps(result, separators=(",", ":"), sort_keys=True) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = generate()
    if args.check:
        if not OUTPUT.exists() or OUTPUT.read_text() != data:
            raise SystemExit("Portrait bounds are stale; run tools/art/portrait_bounds.py")
    else:
        OUTPUT.write_text(data)
    print(f"Portrait bounds: {len(json.loads(data))} creatures, {len(data)} bytes")
