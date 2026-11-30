"""Builds web/models.js (animal/horse model hash -> readable name) from the game's ped model list
in femga/rdr3_discoveries. Run: python tools/build_models.py"""

import functools
import json
import pathlib
import re
import urllib.request

COMMIT = "477aaaccadb7f0c042286611d9939009636cff12"
URL = f"https://raw.githubusercontent.com/femga/rdr3_discoveries/{COMMIT}/peds/peds_list.lua"
OUT = pathlib.Path(__file__).resolve().parent.parent / "web" / "models.js"

BREEDS = {
    "americanpaint": "American Paint", "americanstandardbred": "American Standardbred", "andalusian": "Andalusian",
    "appaloosa": "Appaloosa", "arabian": "Arabian", "ardennes": "Ardennes", "belgian": "Belgian Draft",
    "breton": "Breton", "criollo": "Criollo", "dutchwarmblood": "Dutch Warmblood", "gypsycob": "Gypsy Cob",
    "hungarianhalfbred": "Hungarian Half-bred", "kentuckysaddle": "Kentucky Saddler", "kladruber": "Kladruber",
    "missourifoxtrotter": "Missouri Fox Trotter", "morgan": "Morgan", "mustang": "Mustang", "nokota": "Nokota",
    "norfolkroadster": "Norfolk Roadster", "shire": "Shire", "suffolkpunch": "Suffolk Punch",
    "tennesseewalker": "Tennessee Walker", "thoroughbred": "Thoroughbred", "turkoman": "Turkoman",
    "murfreebrood": "Murfree Brood",
}
# Model names glue words together ("silvertailbuckskin"); split them with this vocabulary.
WORDS = set("""
black grey gray white red rose blue dark light silver gold golden amber sable steel iron strawberry blond mealy
flaxen liver chocolate sooty seal brown chestnut bay roan dapple dappled buckskin palomino perlino cremello
champagne overo tovero tobiano splashed pinto piebald skewbald blagdon sabino marble frame brindle warped leopard
blanket snowflake few spotted speckled tricolor sorrel dun grullo tiger striped wild mahogany rabicano raven blood
reverse reversed buttermilk tail mange
bear bighorn ram blue jay boar buck buffalo bull california condor cardinal carolina parakeet cat cedar waxwing
chicken chipmunk cormorant cougar cow coyote crab crane whooping crawfish crow deer dog american fox hound
australian sheperd bluetick coon catahoula cur retriever collie hobo husky lab lion poodle rufus street
donkey duck eagle egret elk bullhead channel catfish lake sturgeon large mouth bass long nose gar muskie northern
pike perch rainbow trout redfin pickerel rock salmon sockeye small frog gila chain monster goat goose canada hawk heron
iguana desert javelina loon moose muskrat oriole owl ox panther parrot pelican pheasant pigeon pig possum prairie
pronghorn quail rabbit raccoon rat redfooted booby robin rooster roseate spoonbill seagull shark hammerhead sheep
skunk snake tail rattle ferdelance boa water songbird sparrow squirrel toad turkey turtle sea snapping vulture
wolf medium woodpecker armadillo badger bat beaver alligator bluegil
""".split())
ANIMALS = {  # where the split words read badly
    "bearblack": "Black Bear", "boarlegendary": "Legendary Boar", "buffalo_tatanka": "Legendary Tatanka Bison",
    "buffalo": "Bison", "goosecanada": "Canada Goose", "cranewhooping": "Whooping Crane", "frogbull": "Bullfrog",
    "turkeywild": "Wild Turkey", "lionmangy": "Mangy Lion", "iguanadesert": "Desert Iguana",
    "snakeblacktailrattle": "Black-tailed Rattlesnake", "snakeferdelance": "Fer-de-lance", "snakeredboa": "Red Boa",
    "snakeredboa10ft": "Red Boa (10 ft)", "snakewater": "Water Snake", "snake": "Snake",
    "turtlesea": "Sea Turtle", "turtlesnapping": "Snapping Turtle", "sharkhammerhead": "Hammerhead Shark",
    "sharktiger": "Tiger Shark", "redfootedbooby": "Red-footed Booby", "roseatespoonbill": "Roseate Spoonbill",
    "fishbluegil": "Bluegill", "fishbullheadcat": "Bullhead Catfish", "fishchannelcatfish": "Channel Catfish",
    "fishlargemouthbass": "Largemouth Bass", "fishsmallmouthbass": "Smallmouth Bass",
    "fishlongnosegar": "Longnose Gar", "fishsalmonsockeye": "Sockeye Salmon", "dogchesbayretriever": "Chesapeake Bay Retriever",
    "dogbluetickcoonhound": "Bluetick Coonhound", "dogaustraliansheperd": "Australian Shepherd",
    "wolf_medium": "Wolf", "wolf_small": "Wolf (small)", "pigeon": "Pigeon", "cow": "Cow",
}


@functools.cache
def _split(s):
    """(cost, words): fewest known words; text left unknown costs far more than any split."""
    if not s:
        return 0, ()
    best = (10, (s,))
    for n in range(1, len(s) + 1):
        if s[:n] in WORDS:
            cost, rest = _split(s[n:])
            best = min(best, (cost + 1, (s[:n], *rest)))
    return best


def split(s):
    return list(_split(s)[1])


def words(s):
    return " ".join(w.capitalize() for w in split(s))


def name(model):
    """(kind, display name) for an a_c_* model."""
    m = model[len("a_c_"):]
    if m.startswith(("horse", "mule")):
        if m.startswith("mule"):
            return "horse", "Painted Mule" if "painted" in m else "Mule"
        parts = m.removeprefix("horse_").removesuffix("_pc").split("_")
        if parts[0] == "gang":
            return "horse", f"{parts[1].capitalize()}'s horse"
        if parts[0] in BREEDS:
            coat = " ".join(words(p) for p in parts[1:] if not p.isdigit())
            return "horse", f"{BREEDS[parts[0]]} · {coat}" if coat else BREEDS[parts[0]]
        return "horse", "Horse"  # story-only variants (buell_warvets, eagleflies, winter02_01, ...)
    kind = "fish" if m.startswith("fish") else "animal"
    m = re.sub(r"_(\d+|ms|sm|lg|xl|ml|pelt)(?=_|$)", "", m)
    if m in ANIMALS:
        return kind, ANIMALS[m]
    base = m.removeprefix("fish").removeprefix("dog")
    label = words(base)
    return kind, f"{label} (dog)" if m.startswith("dog") else label


def main():
    with urllib.request.urlopen(URL) as r:
        lua = r.read().decode("utf-8")
    models = {}
    for h, model in re.findall(r'\{0x([0-9A-Fa-f]{8}),"(a_c_[a-z0-9_]+)"', lua):
        models[int(h, 16)] = name(model)
    assert len(models) > 250, "ped list format changed?"
    OUT.write_text(
        f"// Generated by tools/build_models.py from femga/rdr3_discoveries@{COMMIT[:7]} peds/peds_list.lua.\n"
        "// model hash (unsigned) -> [kind: horse | animal | fish, display name]\n"
        f"const PED_MODELS = {json.dumps(models, ensure_ascii=False, separators=(',', ':'))};\n",
        encoding="utf-8",
    )
    print(f"{OUT}: {len(models)} models")


if __name__ == "__main__":
    assert split("silvertailbuckskin") == ["silver", "tail", "buckskin"], split("silvertailbuckskin")
    assert name("a_c_horse_arabian_redchestnut_pc") == ("horse", "Arabian · Red Chestnut")
    assert name("a_c_horse_gang_dutch") == ("horse", "Dutch's horse")
    assert name("a_c_fishrainbowtrout_01_lg") == ("fish", "Rainbow Trout")
    assert name("a_c_bighornram_01") == ("animal", "Bighorn Ram")
    assert name("a_c_horse_nokota_reversedappleroan") == ("horse", "Nokota · Reverse Dapple Roan")
    main()
