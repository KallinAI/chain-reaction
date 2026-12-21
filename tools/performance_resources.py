#!/usr/bin/env python3
"""List eager screen assets so navigation can load them individually across frames."""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "data/screen_resources.json"
RESOURCE = re.compile(r'"(res://assets/[^"%\n]+\.(?:glb|res|png|jpg|webp))"')
PRELOAD = re.compile(r'preload\("(res://[^"\n]+)"\)')


def resources(path, seen):
    if path in seen:
        return []
    seen.add(path)
    found = []
    source = (ROOT / path.removeprefix("res://")).read_text()
    for target in PRELOAD.findall(source):
        if target.endswith(".gd"):
            found.extend(resources(target, seen))
        if target not in found:
            found.append(target)
    return list(dict.fromkeys(found + RESOURCE.findall(source)))


def generate():
    return json.dumps({path.stem: resources("res://" + path.relative_to(ROOT).as_posix(), set())
                       for path in sorted((ROOT / "scripts/screens").glob("*.gd"))}, indent=2) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = generate()
    if args.check:
        if not OUTPUT.exists() or OUTPUT.read_text() != data:
            raise SystemExit("Screen resource list is stale; run tools/performance_resources.py")
    else:
        OUTPUT.write_text(data)
    print(f"Screen resources: {len(json.loads(data))} screens")
