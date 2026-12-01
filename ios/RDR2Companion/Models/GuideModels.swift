import Foundation

// MARK: - Animals

struct GuideAnimalsFile: Decodable, Sendable {
    let groups: [AnimalGuide]
    let compendiumToGroup: [String: String]
    let fish: [FishGuide]
    let plants: [PlantGuide]
}

struct AnimalGuide: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let className: String
    let legendary: Bool
    let photo: String?
    let description: String
    let shortDescription: String
    let yields: String
    let habitat: String
    let location: AnimalHabitat?
    let species: [AnimalSpecies]
    let uses: [CraftUse]
    let compendiumIds: [String]?

    var primarySpecies: AnimalSpecies? { species.first }
}

struct AnimalSpecies: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let legendary: Bool
    let location: String
    let region: String
    let time: String
    let weapon: String
    let habitat: String
    let bait: String
    let behaviour: String
    let warning: String
    let craftKeys: [String]?
    let description: String
    let shortDescription: String
    let yields: String?
    let cleanKill: String?
    let photo: String?
}

struct AnimalHabitat: Decodable, Sendable {
    let best: String?
    let region: String?
    let time: String?
    let note: String?
    let habitat: String?
    let bait: String?
    let behaviour: String?
    let reset: String?
    let warning: String?
}

struct CraftIngredient: Decodable, Hashable, Sendable {
    let name: String
    let quantity: Int
}

struct CraftUse: Decodable, Identifiable, Sendable {
    let source: String
    let item: String
    let set: String?
    let benefit: String?
    let requirementsText: String
    let ingredients: [CraftIngredient]
    let symbol: String?

    var id: String { "\(source)|\(item)" }

    var sourceLabel: String {
        switch source {
        case "camp": "Pearson"
        case "trapper": "Trapper"
        case "fence": "Fence"
        default: source.capitalized
        }
    }
}

struct FishGuide: Decodable, Identifiable, Sendable {
    let id: String
    let compendiumId: String
    let name: String
    let description: String
    let shortDescription: String
    let photo: String?
    let symbol: String
}

struct PlantGuide: Decodable, Identifiable, Sendable {
    let id: String
    let compendiumId: String
    let name: String
    let description: String
    let latinName: String
    let comment: String
    let symbol: String
}

struct HorseGuide: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let coat: String
    let type: String
    let location: String
    let region: String
    let time: String
    let progression: String
    let note: String
    let stats: HorseStats?
}

struct HorseStats: Decodable, Sendable {
    let health: Int?
    let stamina: Int?
    let speed: Int?
    let accel: Int?
    let handling: String?
}

// MARK: - Crafting

struct GuideCraftingFile: Decodable, Sendable {
    let trapper: [CraftItem]
    let trapperSets: [TrapperSet]
    let camp: [CraftItem]
    let talismans: [CraftItem]
    let recipes: [CraftItem]
    let materials: [MaterialNeed]

    var allCraftItems: [CraftItem] { trapper + camp + talismans + recipes }
    var itemCount: Int { allCraftItems.count }
}

struct CraftItem: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let source: String
    let category: String?
    let benefit: String?
    let set: String?
    let requirementsText: String
    let ingredients: [CraftIngredient]
    let price: String?
    let symbol: String?

    var sourceLabel: String {
        switch source {
        case "camp": "Pearson"
        case "trapper": "Trapper"
        case "fence": "Fence"
        case "recipe": "Craft / Cook"
        default: source.capitalized
        }
    }

    var symbolName: String { symbol ?? "hanger" }
}

struct TrapperSet: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let itemNames: [String]
    let ingredients: [CraftIngredient]
}

struct MaterialNeed: Decodable, Identifiable, Sendable {
    let name: String
    let need: Int
    var id: String { name }
}

// MARK: - Lookup

enum GuideData {
    /// One load of the guide files. DataFiles swaps in a new one when it downloads changes.
    struct Loaded {
        let animals: GuideAnimalsFile
        let crafting: GuideCraftingFile
        let horses: [HorseGuide]
        let groupsByID: [String: AnimalGuide]
        let fishByEntry: [String: FishGuide]
        let plantsByEntry: [String: PlantGuide]

        init() {
            animals = GuideData.load("guide_animals")
            crafting = GuideData.load("guide_crafting")
            horses = GuideData.load("guide_horses")
            groupsByID = Dictionary(uniqueKeysWithValues: animals.groups.map { ($0.id, $0) })
            fishByEntry = Dictionary(uniqueKeysWithValues: animals.fish.map { ($0.compendiumId, $0) })
            plantsByEntry = Dictionary(uniqueKeysWithValues: animals.plants.map { ($0.compendiumId, $0) })
        }
    }

    private static var loaded: Loaded { DataFiles.shared.guideData }
    static var animals: GuideAnimalsFile { loaded.animals }
    static var crafting: GuideCraftingFile { loaded.crafting }
    static var horses: [HorseGuide] { loaded.horses }
    static var groupsByID: [String: AnimalGuide] { loaded.groupsByID }
    static var fishByEntry: [String: FishGuide] { loaded.fishByEntry }
    static var plantsByEntry: [String: PlantGuide] { loaded.plantsByEntry }

    static func group(for compendiumID: String) -> AnimalGuide? {
        guard let groupID = animals.compendiumToGroup[compendiumID] else { return nil }
        return groupsByID[groupID]
    }

    /// Map a live game animal name ("Alligator", "Bear", "Bison") to a compendium
    /// entry whose guide page can show the species family.
    static func animalEntry(forLiveName name: String) -> CompendiumEntry? {
        let normalized = name.replacingOccurrences(of: " (dog)", with: "")
        if let exact = StaticData.compendiumEntry(named: normalized, category: "animals") {
            return exact
        }

        let liveTokens = tokens(normalized)
        let liveCompact = compact(normalized)
        var best: (group: AnimalGuide, score: Double)?

        for group in animals.groups {
            var score = 0.0
            let groupCompact = compact(group.name)
            if groupCompact == liveCompact { score += 4 }
            else if groupCompact.contains(liveCompact) || liveCompact.contains(groupCompact) { score += 2 }
            score += Double(tokens(group.name).intersection(liveTokens).count) * 0.5

            for species in group.species {
                let speciesCompact = compact(species.name)
                if speciesCompact == liveCompact { score += 5 }
                else if speciesCompact.contains(liveCompact) || liveCompact.contains(speciesCompact) { score += 1.5 }
                score += Double(tokens(species.name).intersection(liveTokens).count) * 0.75
            }

            if score > (best?.score ?? 0) {
                best = (group, score)
            }
        }

        guard let best, best.score > 0 else { return nil }
        let entries = (best.group.compendiumIds ?? []).compactMap { id in
            StaticData.compendiumCategory(for: "animals")?.entries.first { $0.id == id }
        }
        let legendary = normalized.localizedCaseInsensitiveContains("legendary")
        return entries.first {
            $0.isLegendary == legendary
                && (compact($0.name).contains(liveCompact) || liveCompact.contains(compact($0.name)))
        } ?? entries.first { $0.isLegendary == legendary } ?? entries.first
    }

    static func fish(for compendiumID: String) -> FishGuide? {
        fishByEntry[compendiumID]
    }

    static func plant(for compendiumID: String) -> PlantGuide? {
        plantsByEntry[compendiumID]
    }

    static func items(in source: String) -> [CraftItem] {
        switch source {
        case "trapper": crafting.trapper
        case "camp": crafting.camp
        case "fence": crafting.talismans
        case "recipe": crafting.recipes
        default: []
        }
    }

    static func craftItem(for use: CraftUse) -> CraftItem? {
        items(in: use.source).first { $0.name == use.item }
    }

    static func items(forSet set: TrapperSet) -> [CraftItem] {
        let byName = Dictionary(uniqueKeysWithValues: crafting.trapper.map { ($0.name, $0) })
        return set.itemNames.compactMap { byName[$0] }
    }

    static func set(named name: String) -> TrapperSet? {
        crafting.trapperSets.first { $0.name == name }
    }

    static func bestSpecies(for entryName: String, in group: AnimalGuide) -> AnimalSpecies? {
        let entryTokens = tokens(entryName)
        let entryCompact = compact(entryName)
        var best: AnimalSpecies?
        var bestScore = -Double.infinity

        for species in group.species {
            var score = Double(tokens(species.name).intersection(entryTokens).count)
            if !tokens(species.name).isEmpty, !entryTokens.isEmpty {
                score = score / Double(tokens(species.name).union(entryTokens).count)
            }
            let speciesCompact = compact(species.name)
            if speciesCompact == entryCompact { score += 2 }
            else if speciesCompact.contains(entryCompact) || entryCompact.contains(speciesCompact) {
                score += 0.35
            }
            if !species.legendary, entryName.localizedCaseInsensitiveContains("legendary") {
                score -= 0.5
            }
            if species.legendary, !entryName.localizedCaseInsensitiveContains("legendary") {
                score -= 0.25
            }
            if score > bestScore {
                bestScore = score
                best = species
            }
        }
        return bestScore > 0 ? best : group.primarySpecies
    }

    static func tokens(_ value: String) -> Set<String> {
        let stopWords: Set<String> = [
            "the", "a", "an", "legendary", "american", "wild", "domestic",
            "common", "northern", "southern", "eastern", "western", "small",
            "large", "little", "adult", "male", "female", "and", "of",
        ]
        let words = value.lowercased()
            .replacingOccurrences(of: "(", with: " ")
            .replacingOccurrences(of: ")", with: " ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !stopWords.contains($0) }
        return Set(words)
    }

    static func compact(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: "&", with: "and")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
    }

    private static func load<T: Decodable>(_ resource: String) -> T {
        guard let value = DataFiles.decode(T.self, "\(resource).json") else {
            fatalError("Missing or invalid guide resource \(resource).json")
        }
        return value
    }
}
