#!/usr/bin/env python3
"""Bake web/locations.js, compendium.js and models.js into the iOS and Android JSON resources.

Locations stay in the same source order as the dashboard. Their Leaflet lat/lng are
converted back to game-world x/y so the app never needs the dashboard's projection:

    lat = 0.01552 * y - 63.6
    lng = 0.01552 * x + 111.29

Run from the repo root: python3 tools/build_app_data.py
"""

import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB = ROOT / "web"
OUT = ROOT / "ios" / "RDR2Companion" / "Resources"
ANDROID_OUT = ROOT / "android" / "app" / "src" / "main" / "assets"


def literal(name: str, source: str):
    match = re.search(rf"const {name} = (\S.*?);\s*$", source, re.MULTILINE | re.DOTALL)
    if not match:
        raise SystemExit(f"could not find {name}")
    return json.loads(match.group(1))


def to_world(lat: float, lng: float) -> tuple[float, float]:
    return (
        round((lng - 111.29) / 0.01552, 1),
        round((lat + 63.6) / 0.01552, 1),
    )


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    ANDROID_OUT.mkdir(parents=True, exist_ok=True)

    locations = literal("LOCATIONS", (WEB / "locations.js").read_text(encoding="utf-8"))
    baked = []
    for category in locations:
        points = []
        for lat, lng, name in category["points"]:
            x, y = to_world(lat, lng)
            points.append([x, y, name])
        baked.append({
            "group": category["group"],
            "key": category["key"],
            "name": category["name"],
            "icon": category["icon"],
            "points": points,
        })
    locations_json = json.dumps(baked, separators=(",", ":")) + "\n"
    (OUT / "locations.json").write_text(locations_json, encoding="utf-8")
    (ANDROID_OUT / "locations.json").write_text(locations_json, encoding="utf-8")

    compendium = literal("COMPENDIUM", (WEB / "compendium.js").read_text(encoding="utf-8"))
    compendium_json = json.dumps(compendium, separators=(",", ":")) + "\n"
    (OUT / "compendium.json").write_text(compendium_json, encoding="utf-8")
    (ANDROID_OUT / "compendium.json").write_text(compendium_json, encoding="utf-8")

    models = literal("PED_MODELS", (WEB / "models.js").read_text(encoding="utf-8"))
    models_json = json.dumps(models, separators=(",", ":")) + "\n"
    (OUT / "ped_models.json").write_text(models_json, encoding="utf-8")
    (ANDROID_OUT / "ped_models.json").write_text(models_json, encoding="utf-8")

    points = sum(len(c["points"]) for c in baked)
    entries = sum(len(v) for v in compendium.values())
    print(f"locations: {len(baked)} categories, {points} points")
    print(f"compendium: {entries} entries")
    print(f"ped models: {len(models)} hashes")


if __name__ == "__main__":
    main()
