"""Builds web/compendium.js from Rampagio's script-extracted compendium list (MIT). Run: python tools/build_compendium.py

Each entry is [stat item id, display name]. The game counts progress in stats whose permutation is the item id:
animals KILLED/SKINNED/TRACKED, fish CAUGHT, herbs PICK (confirmed by probing a save).
"""

import json
import pathlib
import re
import urllib.request

COMMIT = "7f055cb6a33647ce04bdd119afe2bfc6c507fe9f"
URL = f"https://raw.githubusercontent.com/Evasion3356/Rampagio/{COMMIT}/src/data/Compendium.inc"
OUT = pathlib.Path(__file__).resolve().parent.parent / "web" / "compendium.js"

FISH = {
    "bluegil": "Bluegill", "bullheadcatfish": "Bullhead Catfish", "chainpickerel": "Chain Pickerel",
    "channel_legendary": "Legendary Channel Catfish", "channelcatfish": "Channel Catfish", "lakesturgeon": "Lake Sturgeon",
    "largemouthbass": "Largemouth Bass", "longnosegar": "Longnose Gar", "muskie": "Muskie", "northernpike": "Northern Pike",
    "perch": "Perch", "rainbowtrout": "Rainbow Trout", "redfinpickerel": "Redfin Pickerel", "rockbass": "Rock Bass",
    "salmonsockeye": "Sockeye Salmon", "smallmouthbass": "Smallmouth Bass",
}

# Rampagio uses short script names, reversed words and concatenations for many
# animals. Keep the compendium IDs (they are the stat permutations), but show
# the name players see in game and expect to search for.
ANIMAL_NAMES = {
    "gator": "Alligator",
    "gator_bull": "Bull Alligator",
    "turtle_snap": "Alligator Snapping Turtle",
    "turtle_sea": "Sea Turtle",
    "armadillo": "Nine-Banded Armadillo",
    "badger": "American Badger",
    "bat": "Little Brown Bat",
    "bear_black": "Black Bear",
    "bear_grizzly": "Grizzly Bear",
    "bear_legendary": "Legendary Bharati Grizzly Bear",
    "beaver": "North American Beaver",
    "beaver_legendary": "Legendary Beaver",
    "boar": "Wild Boar",
    "boar_legendary": "Legendary Boar",
    "buck": "Whitetail Buck",
    "buck_legendary": "Legendary Buck",
    "buffalo": "Bison (Buffalo)",
    "buffalo_legendary": "Legendary White Bison",
    "buffalo_tatanka": "Tatanka Bison",
    "bull_angus": "Angus Bull",
    "bull_devon": "Devon Bull",
    "bull_hereford": "Hereford Bull",
    "chicken": "Dominique Chicken",
    "chicken_java": "Java Chicken",
    "chipmunk": "Western Chipmunk",
    "chicken_leghorn": "Leghorn Chicken",
    "chicken_prairie": "Greater Prairie Chicken",
    "rooster": "Dominique Rooster",
    "rooster_java": "Java Rooster",
    "rooster_leghorn": "Leghorn Rooster",
    "cormorant": "Double-crested Cormorant",
    "cormorant_neo": "Neotropic Cormorant",
    "cougar_legendary": "Legendary Cougar",
    "coyote": "California Valley Coyote",
    "coyote_legendary": "Legendary Coyote",
    "crab": "Cuban Land Crab",
    "crane": "Whooping Crane",
    "crane_sand": "Sandhill Crane",
    "crayfish": "Red Swamp Crayfish",
    "deer": "Whitetail Deer",
    "dog_australian": "Australian Shepherd",
    "dog_bloodhound": "Bloodhound",
    "dog_bluetick": "Bluetick Coonhound",
    "dog_border": "Border Collie",
    "dog_catahoula": "Catahoula Cur",
    "dog_chesapeake": "Chesapeake Bay Retriever",
    "dog_foxhound": "American Foxhound",
    "dog_husky": "Siberian Husky",
    "dog_lab": "Labrador Retriever",
    "dog_mutt": "Mutt",
    "dog_poodle": "Poodle",
    "duck": "Mallard Duck",
    "duck_pekin": "Pekin Duck",
    "eagle": "Bald Eagle",
    "eagle_golden": "Golden Eagle",
    "egret": "Reddish Egret",
    "egret_little": "Little Egret",
    "egret_snowy": "Snowy Egret",
    "elk_bull": "Bull Elk",
    "elk_legendary": "Legendary Elk",
    "fox": "Red Fox",
    "fox_gray": "Gray Fox",
    "fox_silver": "Silver Fox",
    "fox_legendary": "Legendary Fox",
    "goose": "Canada Goose",
    "hawk_red": "Red-tailed Hawk",
    "hawk_rough": "Rough-legged Hawk",
    "iguana": "Green Iguana",
    "iguana_desert": "Desert Iguana",
    "heron": "Great Blue Heron",
    "heron_tri": "Tricolored Heron",
    "loon": "Common Loon",
    "loon_pacific": "Pacific Loon",
    "loon_yellow": "Yellow-billed Loon",
    "moose_bull": "Bull Moose",
    "moose_legendary": "Legendary Moose",
    "oriole": "Baltimore Oriole",
    "oriole_hooded": "Hooded Oriole",
    "owl": "Great Horned Owl",
    "owl_cali": "Californian Horned Owl",
    "owl_north": "Coastal Horned Owl",
    "ox": "Angus Ox",
    "ox_devon": "Devon Ox",
    "panther_legendary": "Legendary Giaguaro Panther",
    "parrot": "Blue-and-yellow Macaw",
    "parrot_green": "Great Green Macaw",
    "parrot_scarlet": "Scarlet Macaw",
    "pelican": "American White Pelican",
    "pelican_brown": "Brown Pelican",
    "pheasant": "Ring-necked Pheasant",
    "pheasant_chinese": "Chinese Ring-necked Pheasant",
    "pig": "Berkshire Pig",
    "pig_china": "Big China Pig",
    "pig_spot": "Old Spot Pig",
    "pigeon": "Rock Pigeon",
    "pigeon_band": "Band-tailed Pigeon",
    "possum": "Virginia Opossum",
    "pronghorn_baja": "Baja California Pronghorn",
    "pronghorn_sono": "Sonoran Pronghorn",
    "pronghorn_legendary": "Legendary Pronghorn",
    "quail": "California Quail",
    "rabbit": "Black-tailed Jackrabbit",
    "raccoon": "North American Raccoon",
    "ram_desert": "Desert Bighorn Ram",
    "ram_rocky": "Rocky Mountain Bighorn Ram",
    "ram_sierra": "Sierra Nevada Bighorn Ram",
    "ram_legendary": "Legendary Bighorn Ram",
    "ramsheep_desert": "Desert Bighorn Sheep",
    "ramsheep_rocky": "Rocky Mountain Bighorn Sheep",
    "ramsheep_sierra": "Sierra Nevada Bighorn Sheep",
    "rat": "Brown Rat",
    "rat_black": "Black Rat",
    "raven": "Western Raven",
    "seagull": "Herring Gull",
    "seagull_laugh": "Laughing Gull",
    "seagull_ring": "Ring-billed Gull",
    "sheep": "Merino Sheep",
    "skunk": "Striped Skunk",
    "snake_black": "Black-tailed Rattlesnake",
    "snake_boa": "Red Boa Snake",
    "snake_boa_rainbow": "Rainbow Boa Snake",
    "snake_boa_sun": "Sunglow Boa Snake",
    "snake_copper_north": "Northern Copperhead",
    "snake_copper_south": "Southern Copperhead",
    "snake_cotton": "Cottonmouth",
    "snake_diamond": "Diamondback Rattlesnake",
    "snake_ferdelance": "Fer-de-Lance",
    "songbird": "Western Tanager",
    "songbird_scarlet": "Scarlet Tanager",
    "sparrow": "American Tree Sparrow",
    "sparrow_euro": "Eurasian Tree Sparrow",
    "sparrow_gold": "Golden-crowned Sparrow",
    "squirrel": "Western Gray Squirrel",
    "squirrel_black": "Black Squirrel",
    "squirrel_red": "Red Squirrel",
    "toad": "Western Toad",
    "toad_desert": "Sonoran Desert Toad",
    "turkey": "Eastern Wild Turkey",
    "turkey_rio": "Rio Grande Wild Turkey",
    "vulture": "Turkey Vulture",
    "vulture_east": "Eastern Turkey Vulture",
    "wolf": "Gray Wolf",
    "wolf_timber": "Timber Wolf",
    "wolf_legendary": "Legendary Wolf",
    "woodpecker_pileated": "Pileated Woodpecker",
    "woodpecker_red": "Red-bellied Woodpecker",
    "bluejay": "Blue Jay",
    "bullfrog": "American Bullfrog",
    "californiacondor": "Californian Condor",
    "carolinaparakeet": "Carolina Parakeet",
    "cedarwaxwing": "Cedar Waxwing",
    "gilamonster": "Gila Monster",
    "redfootedbooby": "Red-footed Booby",
    "rosespoonbill": "Roseate Spoonbill",
    "cardinal": "Northern Cardinal",
    "cat": "American Domestic Cat",
    "cow": "Florida Cracker Cow",
    "donkey": "Standard Donkey",
    "goat": "Alpine Goat",
    "muskrat": "American Muskrat",
    "robin": "American Robin",
    "javelina": "Javelina (Collared Peccary)",
}


def pretty(rest):
    return " ".join(w.capitalize() for w in rest.split("_"))


def main():
    with urllib.request.urlopen(URL) as r:
        rows = re.findall(r'\{ "(\w+)", "(\w+)" \}', r.read().decode())
    animals, fish, herbs = [], [], []
    for kind, item in rows:
        if kind == "Herb":
            herbs.append([item, pretty(item.removeprefix("herb_"))])
        elif kind == "Animal" and item.startswith("at_f") and item[4:] in FISH:
            fish.append([item, FISH[item[4:]]])
        elif kind == "Animal":
            short = item.removeprefix("at_")
            animals.append([item, ANIMAL_NAMES.get(short, pretty(short))])
    missing = set(FISH) - {i[4:] for i, _ in fish}
    assert not missing and animals and herbs, f"source format changed? missing fish: {missing}"
    data = {"animals": animals, "fish": fish, "herbs": herbs}
    OUT.write_text(
        f"// Generated by tools/build_compendium.py from Evasion3356/Rampagio@{COMMIT[:7]} (MIT).\n"
        f"const COMPENDIUM = {json.dumps(data, separators=(',', ':'))};\n",
        encoding="utf-8",
    )
    print(f"{OUT}: {len(animals)} animals, {len(fish)} fish, {len(herbs)} herbs")


if __name__ == "__main__":
    main()
