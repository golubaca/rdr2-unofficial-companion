#!/usr/bin/env node
// Builds the game guide in data/v1 (bundled by both apps, served by GitHub Pages) from openly licensed community data:
//
//   Northy151-91/RDR2-field-ledger (MIT)
//     animal clean-kill/habitat notes, Trapper sets, Trapper/Pearson/Fence items,
//     camp recipes and material usage graph.
//
//   LukyVj/rdr2-naturalist-almanac
//     animal/plant/fish prose and (where available) Rockstar compendium photos.
//
// Run from the repo root: node tools/build_guide_data.mjs
// The generated JSON is committed; rerunning needs network access.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const OUT = path.join(ROOT, "data", "v1");
const LEDGER_URL = "https://raw.githubusercontent.com/Northy151-91/RDR2-field-ledger/main/index.html";
const NATURALIST = "https://raw.githubusercontent.com/LukyVj/rdr2-naturalist-almanac/master";
const ROCKSTAR_PHOTO = "https://s.rsg.sc/sc/images/games/RDR2/compendium/CMPNDM_ANIMALS";

fs.mkdirSync(OUT, { recursive: true });

const ledgerHtml = await text(LEDGER_URL);
const naturalistAll = JSON.parse(await text(`${NATURALIST}/data/all.json`));
const naturalistFish = JSON.parse(await text(`${NATURALIST}/data/animal-fishes.json`));
const naturalistPlants = JSON.parse(await text(`${NATURALIST}/data/plants.json`));

function literal(name) {
  const token = `const ${name}=`;
  const start = ledgerHtml.indexOf(token);
  if (start < 0) throw new Error(`missing ${name}`);
  const from = ledgerHtml.indexOf("=", start) + 1;
  let i = from;
  let depth = 0;
  let inString = false;
  let quote = "";
  let escaped = false;
  for (; i < ledgerHtml.length; i++) {
    const c = ledgerHtml[i];
    if (inString) {
      if (escaped) escaped = false;
      else if (c === "\\") escaped = true;
      else if (c === quote) inString = false;
      continue;
    }
    if (c === '"' || c === "'" || c === "`") {
      inString = true;
      quote = c;
      continue;
    }
    if (c === "{" || c === "[") depth++;
    else if (c === "}" || c === "]") {
      depth--;
      if (depth === 0) return JSON.parse(ledgerHtml.slice(from, i + 1));
    }
  }
  throw new Error(`unterminated ${name}`);
}

const DATA = literal("DATA");
const ANIMALS = literal("ANIMAL_COMPENDIUM");
const SETS = literal("TRAPPER_SETS");
const LOCATIONS = literal("ANIMAL_LOCATIONS");
const HORSES = literal("HORSES");

async function text(url) {
  const response = await fetch(url, { headers: { "User-Agent": "rdr2-companion" } });
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return response.text();
}

const webCompendium = fs.readFileSync(path.join(ROOT, "web", "compendium.js"), "utf8");
const compendiumMatch = webCompendium.match(/const COMPENDIUM = (\{.*\});/s);
if (!compendiumMatch) throw new Error("could not read web/compendium.js");
const COMPENDIUM = JSON.parse(compendiumMatch[1]);

// ---------------------------------------------------------------------------
// Name matching

const STOP = new Set([
  "the", "a", "an", "legendary", "american", "wild", "domestic", "common",
  "northern", "southern", "eastern", "western", "small", "large", "little",
  "adult", "male", "female", "of", "and",
]);

function normalized(value) {
  return value
    .toLowerCase()
    .replace(/\(.*?\)/g, " ")
    .replace(/&/g, " and ")
    .replace(/[^a-z0-9]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function tokens(value) {
  return new Set(normalized(value).split(" ").filter((word) => word && !STOP.has(word)));
}

function nameScore(left, right) {
  const a = normalized(left);
  const b = normalized(right);
  if (a === b) return 1;

  // Compendium names often run words together ("Bluejay", "Cedarwaxwing")
  // while the field ledger writes them separately ("Blue Jays").
  const compact = (value) => value.replace(/\s+/g, "").replace(/s$/, "");
  const ca = compact(a);
  const cb = compact(b);
  if (ca && ca === cb) return 0.99;
  if (ca && cb && (ca.includes(cb) || cb.includes(ca))) {
    const ratio = Math.min(ca.length, cb.length) / Math.max(ca.length, cb.length);
    if (ratio > 0.72) return 0.72 + ratio * 0.2;
  }

  const ta = tokens(left);
  const tb = tokens(right);
  if (!ta.size || !tb.size) return 0;
  let intersection = 0;
  for (const word of ta) if (tb.has(word)) intersection++;
  const union = ta.size + tb.size - intersection;
  let score = intersection / union;
  if (a.includes(b) || b.includes(a)) score += 0.2;
  return score;
}

function bestMatch(name, candidates, key = "name", threshold = 0.48) {
  let best = null;
  let score = 0;
  for (const candidate of candidates) {
    const candidateName = candidate[key] || candidate;
    let next = nameScore(name, candidateName);
    // A normal animal should never be shadowed by its legendary variant.
    if (/legendary/i.test(candidateName) && !/legendary/i.test(name)) next -= 0.25;
    if (next > score) {
      score = next;
      best = candidate;
    }
  }
  return score >= threshold ? best : null;
}

function slug(value) {
  return value.toLowerCase().replace(/&/g, "and").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
}

// ---------------------------------------------------------------------------
// Naturalist descriptions and photos

function rockstarPhoto(name) {
  if (!name || name === "foo") return null;
  if (/^https?:\/\//.test(name)) return name;
  if (/^[A-Z0-9_]+$/.test(name)) return `${ROCKSTAR_PHOTO}/${name}.jpg`;
  return null;
}

const naturalist = naturalistAll.filter((entry) => entry.type !== "plants");
const naturalistPlantsByName = naturalistPlants;

function naturalistFor(name) {
  return bestMatch(name, naturalist, "name", 0.5);
}

function plantFor(name) {
  return bestMatch(name, naturalistPlantsByName, "name", 0.48);
}

function yieldsFrom(shortDescription) {
  if (!shortDescription) return null;
  const cut = shortDescription.search(/Use a |Use an |Use the |Use rifle|Use Bow/i);
  return (cut > 0 ? shortDescription.slice(0, cut) : shortDescription).trim();
}

function cleanKillFrom(shortDescription) {
  if (!shortDescription) return null;
  const match = shortDescription.match(/Use[^.]*clean kill\./i);
  return match ? match[0].trim() : null;
}

// ---------------------------------------------------------------------------
// Crafting items

function parseIngredients(text) {
  if (!text || typeof text !== "string") return [];
  return text
    .split(/\n|\u2022/)
    .map((line) => line.trim())
    .filter(Boolean)
    .map((line) => {
      const match = line.match(/^(\d+)\s*[×x]\s*(.+)$/i);
      if (match) return { name: match[2].trim(), quantity: Number(match[1]) };
      return { name: line.replace(/^[•\-\s]+/, "").trim(), quantity: 1 };
    })
    .filter((item) => item.name);
}

function itemSymbol(name, fallback = "hanger") {
  const lower = name.toLowerCase();
  if (/hat|cap|sombrero|headwear/.test(lower)) return "graduationcap.fill";
  if (/coat|jacket|vest|shirt|cloak|dress|outfit/.test(lower)) return "tshirt.fill";
  if (/glove|gauntlet/.test(lower)) return "hand.raised.fill";
  if (/boot|moccasin|shoe|sandal/.test(lower)) return "figure.walk";
  if (/chaps|roper|pants|trouser/.test(lower)) return "figure.walk";
  if (/saddle|stirrup/.test(lower)) return "figure.equestrian.sports";
  if (/blanket/.test(lower)) return "bed.double.fill";
  if (/satchel|bag|pouch/.test(lower)) return "bag.fill";
  if (/trinket|talisman|charm|accessory/.test(lower)) return "sparkles";
  if (/coffee|meal|meat|fish|cook|recipe|tonic|provision|food/.test(lower)) return "fork.knife";
  if (/horse/.test(lower)) return "figure.equestrian.sports";
  return fallback;
}

function parseItem(row, source) {
  let requirements = row.requirements || row.ingredients || "";
  let price = (requirements.match(/\$[\d.,]+/) || [null])[0];

  if (source === "fence") {
    const [requirementPart, pricePart] = requirements.split("•").map((part) => part.trim());
    requirements = requirementPart || requirements;
    price = pricePart || price;
  }

  const ingredients = parseIngredients(requirements);
  return {
    id: `${source}-${slug(row.name)}`,
    name: row.name,
    source,
    category: row.category || null,
    benefit: row.benefit || null,
    set: row.set || null,
    requirementsText: requirements,
    ingredients,
    price,
    symbol: itemSymbol(row.name, source === "recipe" ? "fork.knife" : "hanger"),
  };
}

const setForItem = {};
for (const [setName, itemNames] of Object.entries(SETS)) {
  for (const name of itemNames) setForItem[name] = setName;
}

const trapper = DATA.trapper.map((row) => parseItem({ ...row, set: setForItem[row.name] || null }, "trapper"));
const camp = DATA.camp.map((row) => parseItem(row, "camp"));
const talismans = DATA.talismans.map((row) => parseItem(row, "fence"));
const recipes = DATA.recipes.map((row) => parseItem(
  { ...row, requirements: row.ingredients },
  "recipe",
));

const itemByName = new Map();
for (const item of [...trapper, ...camp, ...talismans]) itemByName.set(`${item.source}|${item.name}`, item);

const trapperSets = Object.entries(SETS).map(([name, itemNames]) => {
  const items = itemNames.map((itemName) => trapper.find((item) => item.name === itemName)).filter(Boolean);
  return {
    id: `set-${slug(name)}`,
    name,
    itemNames,
    ingredients: items.flatMap((item) => item.ingredients),
  };
});

// ---------------------------------------------------------------------------
// Animal groups

function groupUses(group) {
  const keys = new Set();
  for (const key of group.craftKeys || []) keys.add(key);
  for (const species of group.species || []) for (const key of species.craftKeys || []) keys.add(key);

  const uses = new Map();
  for (const key of keys) {
    for (const usage of DATA.animalMap[key] || []) {
      const identity = `${usage.source}|${usage.item}`;
      let entry = uses.get(identity);
      if (!entry) {
        const details = itemByName.get(identity);
        entry = {
          source: usage.source,
          item: usage.item,
          set: details?.set || null,
          benefit: details?.benefit || null,
          requirementsText: details?.requirementsText || "",
          ingredients: [],
          symbol: details?.symbol || "hanger",
        };
        uses.set(identity, entry);
      }
      if (!entry.ingredients.some((part) => part.name === usage.ingredient && part.quantity === usage.qty)) {
        entry.ingredients.push({ name: usage.ingredient, quantity: usage.qty });
      }
    }
  }
  return [...uses.values()];
}

function groupPhoto(species) {
  for (const animal of species) if (animal.photo) return animal.photo;
  return null;
}

// The field ledger files some species under another animal's group (with that animal's hunting notes and
// crafting keys); give them their own page and replace the copied fields.
const OWN_GROUP = {
  "Alligator Snapping Turtle": {
    group: { name: "Snapping Turtles", class: "Reptiles" },
    fix: {
      weapon: "Bow with Small Game Arrows",
      bait: "",
      behaviour: "Slow; rests at the water's edge and in shallow water",
      warning: "",
      craftKeys: [],
    },
  },
};
for (const [speciesName, { group, fix }] of Object.entries(OWN_GROUP)) {
  const from = ANIMALS.find((candidate) => (candidate.species || []).some((animal) => animal.name === speciesName));
  if (!from) throw new Error(`OWN_GROUP: no group has ${speciesName}`);
  const animal = from.species.find((candidate) => candidate.name === speciesName);
  from.species = from.species.filter((candidate) => candidate !== animal);
  ANIMALS.push({ ...group, species: [{ ...animal, ...fix }] });
}

// The field ledger separates Rocky Mountain elk into its Bulls and Cows
// groups while the legendary elk gets its own Elk group. Move both normal
// species into Elk so a live "Elk" opens the right page instead of the
// legendary one.
const MOVE_SPECIES = {
  "Rocky Mountain Bull Elk": "Elk",
  "Rocky Mountain Cow Elk": "Elk",
};
for (const [speciesName, targetName] of Object.entries(MOVE_SPECIES)) {
  const target = ANIMALS.find((candidate) => candidate.name === targetName);
  if (!target) throw new Error(`MOVE_SPECIES: no group named ${targetName}`);
  const from = ANIMALS.find((candidate) => (candidate.species || []).some((animal) => animal.name === speciesName));
  if (!from) throw new Error(`MOVE_SPECIES: no group has ${speciesName}`);
  const animal = from.species.find((candidate) => candidate.name === speciesName);
  from.species = from.species.filter((candidate) => candidate !== animal);
  if (!target.species.some((candidate) => candidate.name === speciesName)) {
    target.species.push(animal);
  }
}

const groups = ANIMALS.map((group) => {
  const species = (group.species || []).map((animal) => {
    const natural = naturalistFor(animal.name);
    const description = natural?.description?.trim() || natural?.shortDescription?.trim() || "";
    const shortDescription = natural?.shortDescription?.trim() || "";
    const photo = rockstarPhoto(natural?.photoName) || rockstarPhoto(natural?.thumbnailName);
    return {
      id: slug(animal.name),
      name: animal.name,
      legendary: Boolean(animal.legendary),
      location: animal.location || "",
      region: animal.region || "",
      time: animal.time || "",
      weapon: animal.weapon || "",
      habitat: animal.habitat || "",
      bait: animal.bait || "",
      behaviour: animal.behaviour || "",
      warning: animal.warning || "",
      craftKeys: animal.craftKeys || [],
      description,
      shortDescription,
      yields: yieldsFrom(shortDescription),
      cleanKill: cleanKillFrom(shortDescription),
      photo,
    };
  });

  const craftKey = (group.craftKeys && group.craftKeys[0]) || species.flatMap((animal) => animal.craftKeys)[0];
  const location = craftKey ? LOCATIONS[craftKey] : null;
  const primary = species[0] || {};

  return {
    id: slug(group.name),
    name: group.name,
    className: group.class || primary.class || "",
    legendary: species.some((animal) => animal.legendary),
    photo: groupPhoto(species),
    description: primary.description || "",
    shortDescription: primary.shortDescription || "",
    yields: primary.yields || "",
    habitat: location?.habitat || primary.habitat || "",
    location: location || null,
    craftKeys: group.craftKeys || [],
    species,
    uses: groupUses(group),
  };
});

// ---------------------------------------------------------------------------
// Map the existing compendium entries to guide groups / nature details

const animalCompendium = COMPENDIUM.animals.map(([id, name]) => ({ id, name }));

function aliasedGroupName(entryName) {
  const key = normalized(entryName);
  const first = key.split(" ")[0];
  const compactName = key.replace(/\s+/g, "");
  if (key === "horse" || key === "turtle sea") return null;
  const rules = [
    [/\bdog\b/, "Dogs"],
    [/\bsnake\b/, "Snakes"],
    [/\bsparrow\b/, "Sparrows"],
    [/\bowl\b/, "Owls"],
    [/\bvulture\b/, "Vultures"],
    [/\bcormorant\b/, "Cormorants"],
    [/\bheron\b/, "Herons"],
    [/\bcrane\b/, "Cranes"],
    [/\bseagull\b/, "Gulls"],
    [/\bparrot\b/, "Macaws"],
    [/\bram\b|\bramsheep\b/, "Bighorn Sheep"],
    [/\bbuffalo\b/, "Bison"],
    [/\bjavelina\b/, "Peccaries"],
    [/\bpossum\b/, "Opossums"],
    [/\brabbit\b/, "Rabbits & Hares"],
    [/\bsnapping turtle\b/, "Snapping Turtles"],
    [/\belk\b/, "Elk"],
    [/\bpronghorn\b/, "Pronghorn"],
  ];
  for (const [pattern, group] of rules) if (pattern.test(key)) return group;
  const compactRules = {
    bluejay: "Blue Jays",
    cedarwaxwing: "Waxwings",
    gilamonster: "Gila Monsters",
    californiacondor: "Condors",
    redfootedbooby: "Boobies",
    carolinaparakeet: "Parakeets",
    rosespoonbill: "Spoonbills",
  };
  if (compactRules[compactName]) return compactRules[compactName];
  return null;
}

const compendiumToGroup = {};
const unmatchedAnimals = [];
for (const entry of animalCompendium) {
  // An explicit alias wins: fuzzy scores pair "Golden-crowned Sparrow" with Crows and "Eastern Turkey Vulture" with Turkeys.
  const alias = aliasedGroupName(entry.name);
  let chosen = alias ? groups.find((group) => group.name === alias) || null : null;
  let score = chosen ? 1 : 0;
  for (const group of chosen ? [] : groups) {
    for (const animal of group.species) {
      const next = nameScore(entry.name, animal.name);
      if (next > score) {
        score = next;
        chosen = group;
      }
    }
    if (!chosen) {
      const next = nameScore(entry.name, group.name);
      if (next > score) {
        score = next;
        chosen = group;
      }
    }
  }
  if (chosen && score >= 0.42) {
    compendiumToGroup[entry.id] = chosen.id;
    chosen.compendiumIds = chosen.compendiumIds || [];
    if (!chosen.compendiumIds.includes(entry.id)) chosen.compendiumIds.push(entry.id);
  } else {
    unmatchedAnimals.push(entry.name);
  }
}

// De-duplicate compendium ids after the loop.
for (const group of groups) {
  group.compendiumIds = [...new Set(group.compendiumIds || [])];
}

const fish = COMPENDIUM.fish.map(([id, name]) => {
  // The fuzzy match ignores "Legendary", so it would pick the normal fish's text; take the legendary fish's own text
  // when the almanac has some (over 40 characters, which skips notes like "(can't actually be caught)").
  const ownText = (entry) => [].concat(entry.description || []).join(" ").trim().length > 40;
  const fishMatch = naturalistFish.find((entry) => entry.name === name && ownText(entry)) || bestMatch(name, naturalistFish, "name", 0.48);
  const natural = fishMatch || naturalistFor(name);
  const description = Array.isArray(natural?.description)
    ? natural.description.filter(Boolean).join("\n\n")
    : (natural?.description || "");
  let photo = rockstarPhoto(natural?.photoName) || rockstarPhoto(natural?.thumbnailName);
  if (!photo && natural?.photoName && natural.photoName !== "foo") {
    photo = `https://raw.githubusercontent.com/LukyVj/rdr2-naturalist-almanac/master/images/animals/fishes/photos/${natural.photoName}.jpg`;
  }
  return {
    id: `fish-${slug(name)}`,
    compendiumId: id,
    name,
    description,
    shortDescription: natural?.shortDescription || "",
    photo,
    symbol: "fish.fill",
  };
});

const plants = COMPENDIUM.herbs.map(([id, name]) => {
  const natural = plantFor(name);
  return {
    id: `plant-${slug(name)}`,
    compendiumId: id,
    name,
    description: natural?.description || "",
    latinName: natural?.latinName || "",
    comment: natural?.comment || "",
    symbol: "leaf.fill",
  };
});

const horses = HORSES.map((horse) => ({
  id: `horse-${slug(horse.name)}`,
  name: horse.name,
  coat: horse.coat || "",
  type: horse.type || "",
  location: horse.location || "",
  region: horse.region || "",
  time: horse.time || "",
  progression: horse.progression || "",
  note: horse.note || "",
  stats: horse.stats || {},
}));

const animalPayload = {
  meta: {
    generatedBy: "tools/build_guide_data.mjs",
    sources: [
      "Northy151-91/RDR2-field-ledger (MIT)",
      "LukyVj/rdr2-naturalist-almanac",
    ],
  },
  groups,
  compendiumToGroup,
  fish,
  plants,
};

const craftingPayload = {
  meta: {
    generatedBy: "tools/build_guide_data.mjs",
    sources: ["Northy151-91/RDR2-field-ledger (MIT)"],
  },
  trapper,
  trapperSets,
  camp,
  talismans,
  recipes,
  materials: DATA.materials,
};

fs.writeFileSync(path.join(OUT, "guide_animals.json"), JSON.stringify(animalPayload));
fs.writeFileSync(path.join(OUT, "guide_crafting.json"), JSON.stringify(craftingPayload));
fs.writeFileSync(path.join(OUT, "guide_horses.json"), JSON.stringify(horses));

console.log(`animals: ${groups.length} groups, ${groups.reduce((n, g) => n + g.species.length, 0)} species`);
console.log(`photos: ${groups.filter((g) => g.photo).length}/${groups.length} groups`);
console.log(`compendium map: ${Object.keys(compendiumToGroup).length}/${animalCompendium.length}, unmatched: ${unmatchedAnimals.join(", ")}`);
console.log(`fish: ${fish.length}, plants: ${plants.length}, horses: ${horses.length}`);
console.log(`trapper: ${trapper.length}, sets: ${trapperSets.length}, camp: ${camp.length}, fence: ${talismans.length}, recipes: ${recipes.length}`);
console.log(`written to ${OUT}`);
