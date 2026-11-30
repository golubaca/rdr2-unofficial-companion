"""Builds web/locations.js. Run: python tools/build_locations.py

Sources:
- jeanropke/RDOMap (Unlicense): shops and the Story Mode collectibles it covers.
- Evasion3356/Rampagio (MIT): legendary animal hunting zones, extracted from the game's hunting data.
- the0neWhoKnocks/red-dead-redemption-2-map (MIT; its markers were collected from IGN's RDR2 map): legendary
  fish, treasure, cigarette cards, unique weapons, hats, rare items and points of interest.
"""

import json
import pathlib
import re
import urllib.request

COMMIT = "edae49df624b98dcaf957d1b0b965005e2174d94"
BASE = f"https://raw.githubusercontent.com/jeanropke/RDOMap/{COMMIT}/"
RAMPAGIO = "https://raw.githubusercontent.com/Evasion3356/Rampagio/7f055cb/src/data/LegendaryZones.inc"
IGN_COMMIT = "77223796893256231effb7a472b3ac606b23ebec"
IGN = f"https://raw.githubusercontent.com/the0neWhoKnocks/red-dead-redemption-2-map/{IGN_COMMIT}/public/markers.default.json"
OUT = pathlib.Path(__file__).resolve().parent.parent / "web" / "locations.js"

# Online-only (or unsure in Story Mode) shop types are left out.
SHOPS = {
    "stable": "🐴", "general_store": "🏪", "gunsmith": "🔫", "butcher": "🥩", "trapper": "🦌",
    "fence": "💍", "doctor": "⚕️", "saloon": "🍺", "post_office": "✉️", "barber": "💈",
    "tailor": "🧵", "photo_studio": "📷", "tackle": "🎣",
}
COLLECTIBLES = {
    "sp_dino_bones": "🦴", "sp_dreamcatchers": "🕸️", "sp_rock_carvings": "🗿", "sp_graves": "🪦",
    "sp_orchid": "🌸", "sp_alligator_eggs": "🥚", "sp_wilderness_chests": "📦", "sp_crayfish_holes": "🦞",
}
# RDOMap's English names follow Online ("Gus") or its menus ("Exotics - ...").
NAMES = {"trapper": "Trapper", "sp_alligator_eggs": "Alligator Eggs", "sp_orchid": "Orchids"}
TOWNS = {
    "amd": "Armadillo", "asb": "Annesburg", "ben": "Benedict Point", "bgv": "Big Valley", "blk": "Blackwater",
    "cho": "Cholla Springs", "emr": "Emerald Ranch", "lag": "Lagras", "rgg": "Riggs Station", "rho": "Rhodes",
    "roa": "Roanoke Ridge", "scm": "Scarlett Meadows", "sdn": "Saint Denis", "str": "Strawberry",
    "tal": "Tall Trees", "tbl": "Tumbleweed", "thl": "Thieves' Landing", "val": "Valentine", "van": "Van Horn",
    "wal": "Wallace Station",
}
LEGENDARY = {  # hunting_zone_* script -> compendium name
    "bear_legendary": "Bharati Grizzly Bear", "beaver": "Legendary Beaver", "big_horn_ram": "Legendary Big Horn Ram",
    "bison": "Legendary White Bison", "boar": "Legendary Boar", "buck": "Legendary Buck",
    "buffalo_tatanka": "Legendary Tatanka Bison", "bullgator": "Legendary Bull Gator", "cougar": "Legendary Cougar",
    "coyote": "Legendary Coyote", "elk": "Legendary Elk", "fox": "Legendary Fox", "moose": "Legendary Moose",
    "panther_legendary": "Giaguaro Panther", "pronghorn": "Legendary Pronghorn", "wolf": "Legendary Wolf",
}
HUNT = "Hunting & Treasure"
# (group, key, name, icon, IGN marker types, keep(subtype) or None for all)
IGN_CATEGORIES = [
    (HUNT, "legendary_fish", "Legendary Fish", "🐠", ("Fish",), lambda t: t.startswith("Legendary")),
    (HUNT, "treasure", "Treasure & Gold", "💰", ("Treasure", "Treasure Map"), None),
    ("Collectibles", "cigarette_cards", "Cigarette Cards", "🃏", ("Cigarette Card",), None),
    ("Collectibles", "unique_weapons", "Unique Weapons", "🗡️", ("Weapon",), None),
    ("Collectibles", "hats", "Hats & Masks", "🎩", ("Hat",), None),
    ("Collectibles", "rare_items", "Rare Items", "💎", ("Rare Item",), None),
    ("Points of Interest", "mysteries", "Mysteries & Sights", "❓", ("Point of Interest",), None),
]
FALLBACK = {"Treasure": "Hidden item", "Treasure Map": "Treasure clue", "Rare Item": "Rare item"}


def ign_to_map(lat, lng):
    """IGN's tile grid -> this map's CRS.Simple units. Least-squares fit on the 61 dreamcatchers, rock carvings and
    dino bones both sources have (median error ~4 m), checked against Rampagio's legendary zones (all within 200 m)."""
    return round(0.7437975 * lat - 0.0606736, 4), round(0.7461169 * lng - 0.0050271, 4)


def world_to_map(x, y):
    return round(0.01552 * y - 63.6, 4), round(0.01552 * x + 111.29, 4)  # same formula as web/index.html


def fetch(url):
    with urllib.request.urlopen(url) as r:
        return r.read().decode("utf-8")


def get(path):
    return json.loads(fetch(BASE + path))


def main():
    names = get("langs/en.json")
    cats = {}

    for c in get("data/shops.json"):
        if c["key"] not in SHOPS:
            continue
        name = NAMES.get(c["key"]) or names.get(f"map.shops.{c['key']}.name", c["key"])
        pts = [[l["x"], l["y"], f"{name}, {TOWNS.get(l['text'].split('_')[1], '?')}"]
               for l in c["locations"] if not l["text"].endswith("_mp")]
        cats[c["key"]] = {"group": "Shops", "key": c["key"], "name": name, "icon": SHOPS[c["key"]], "points": pts}

    for c in get("data/singleplayer.json"):
        key = "sp_orchid" if c["key"].startswith("sp_orchid") else c["key"]
        if key not in COLLECTIBLES:
            continue
        cat = cats.setdefault(key, {
            "group": "Collectibles", "key": key, "icon": COLLECTIBLES[key], "points": [],
            "name": NAMES.get(key) or names.get(f"map.singleplayer.{key}.name", key),
        })
        cat["points"] += [[l["x"], l["y"], names.get(f"singleplayer.{l['text']}.name", cat["name"])]
                          for l in c["locations"]]

    zones = re.findall(r"\{ ([-\d.]+)f, ([-\d.]+)f, [-\d.]+f \}, //\s*\d+ hunting_zone_(\w+)", fetch(RAMPAGIO))
    cats["legendary_animals"] = {
        "group": HUNT, "key": "legendary_animals", "name": "Legendary Animals", "icon": "🏆",
        "points": [[*world_to_map(float(x), float(y)), LEGENDARY[z]] for x, y, z in zones],
    }
    assert len(cats["legendary_animals"]["points"]) == 16, "legendary zone format changed?"

    markers = json.loads(fetch(IGN))
    for group, key, name, icon, types, keep in IGN_CATEGORIES:
        pts = []
        for m in markers:
            d = m["data"]
            sub = (d.get("markerSubType") or "").strip()
            if d["markerType"] not in types or (keep and not keep(sub)):
                continue
            label = sub or FALLBACK.get(d["markerType"], name)
            if d.get("markerDescription", "").strip():
                label += f" ({d['markerDescription'].strip()})"
            pts.append([*ign_to_map(m["lat"], m["lng"]), label])
        cats[key] = {"group": group, "key": key, "name": name, "icon": icon, "points": pts}

    order = (list(SHOPS) + ["legendary_animals"] + [c[1] for c in IGN_CATEGORIES if c[0] == HUNT]
             + list(COLLECTIBLES) + [c[1] for c in IGN_CATEGORIES if c[0] != HUNT])
    data = [cats[k] for k in order if k in cats]
    assert all(c["points"] for c in data), "a category came back empty: source format changed?"
    OUT.write_text(
        f"// Generated by tools/build_locations.py from jeanropke/RDOMap@{COMMIT[:7]}, Evasion3356/Rampagio@7f055cb and\n"
        f"// the0neWhoKnocks/red-dead-redemption-2-map@{IGN_COMMIT[:7]} (licenses in the script).\n"
        "// points: [lat, lng, name] in the dashboard's Leaflet CRS.Simple map units.\n"
        f"const LOCATIONS = {json.dumps(data, ensure_ascii=False, separators=(',', ':'))};\n",
        encoding="utf-8",
    )
    print(f"{OUT}: {len(data)} categories, {sum(len(c['points']) for c in data)} points")


if __name__ == "__main__":
    main()
