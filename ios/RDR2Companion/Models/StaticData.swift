import Foundation

// MARK: - Map catalogue

struct POI: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let point: WorldPoint
}

struct MapCategory: Identifiable, Sendable {
    let group: String
    let key: String
    let name: String
    let icon: String
    let points: [POI]

    var id: String { key }
    var symbol: String { MapSymbols.symbol(for: key) }
    var tint: MapTint { MapSymbols.tint(for: key, group: group) }
}

enum MapSymbols {
    static func symbol(for key: String) -> String {
        switch key {
        case "stable": "figure.equestrian.sports"
        case "general_store": "storefront.fill"
        case "gunsmith": "scope"
        case "butcher": "fork.knife"
        case "trapper": "bird.fill"
        case "fence": "sparkles"
        case "doctor": "cross.case.fill"
        case "saloon": "mug.fill"
        case "post_office": "envelope.fill"
        case "barber": "scissors"
        case "tailor": "hanger"
        case "photo_studio": "camera.fill"
        case "tackle": "fish.fill"
        case "legendary_animals": "trophy.fill"
        case "legendary_fish": "fish.circle.fill"
        case "treasure": "dollarsign.circle.fill"
        case "sp_dino_bones": "fossil.shell.fill"
        case "sp_dreamcatchers": "circle.hexagongrid.fill"
        case "sp_rock_carvings": "mountain.2.fill"
        case "sp_graves": "cross.fill"
        case "sp_orchid": "leaf.fill"
        case "sp_alligator_eggs": "oval.fill"
        case "sp_wilderness_chests": "shippingbox.fill"
        case "sp_crayfish_holes": "water.waves"
        case "cigarette_cards": "rectangle.stack.fill"
        case "unique_weapons": "bolt.fill"
        case "hats": "graduationcap.fill"
        case "rare_items": "diamond.fill"
        case "mysteries": "questionmark.circle.fill"
        default: "mappin"
        }
    }

    static func tint(for key: String, group: String) -> MapTint {
        switch group {
        case "Shops": .copper
        case "Hunting & Treasure": .gold
        case "Collectibles": .sage
        case "Points of Interest": .rust
        default: .parchment
        }
    }
}

// MARK: - Live nearby layers

enum LiveKind: String, CaseIterable, Identifiable, Sendable {
    case horse, animal, perfect, fish, plant, gold, money

    var id: String { key }
    var key: String { "live_\(rawValue)" }

    var name: String {
        switch self {
        case .horse: "Horses"
        case .animal: "Animals"
        case .perfect: "Perfect animals"
        case .fish: "Fish"
        case .plant: "Plants"
        case .gold: "Gold"
        case .money: "Money"
        }
    }

    var symbol: String {
        switch self {
        case .horse: "figure.equestrian.sports"
        case .animal: "pawprint.fill"
        case .perfect: "star.fill"
        case .fish: "fish.fill"
        case .plant: "leaf.fill"
        case .gold: "dollarsign.circle.fill"
        case .money: "bag.fill"
        }
    }

    var tint: MapTint {
        switch self {
        case .horse: .copper
        case .animal: .sage
        case .perfect: .gold
        case .fish: .blue
        case .plant: .purple
        case .gold: .gold
        case .money: .green
        }
    }
}

// MARK: - Compendium

struct CompendiumEntry: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let category: String
    var isLegendary: Bool { name.hasPrefix("Legendary") }  // the id misses some (at_gator_bull, at_buffalo_tatanka)
}

struct CompendiumCategory: Identifiable, Sendable {
    let key: String
    let title: String
    let verb: String
    let entries: [CompendiumEntry]
    var id: String { key }
}

struct CompendiumPair: Sendable, Hashable {
    let base: String
    let entryID: String
    let category: String
    var key: String { "\(base)|\(entryID)" }
}

struct PedModel: Sendable {
    let kind: LiveKind
    let name: String
}

// MARK: - Baked resources

enum StaticData {
    /// One load of the data files. DataFiles swaps in a new one when it downloads changes.
    struct Loaded {
        let categories: [MapCategory]
        let compendium: [CompendiumCategory]
        let compendiumPairs: [CompendiumPair]
        let compendiumKeys: Set<String>
        let pedModels: [UInt32: PedModel]
        /// Plant object models in watch order, and model -> herb compendium id. One plant is several objects.
        let plantModelList: [String]
        let plantModels: [String: String]
        let plantNames: [String: String]
        let defaultLayerKeys: Set<String>

        init() {
            categories = StaticData.loadCategories()
            compendium = StaticData.loadCompendium()
            compendiumPairs = compendium.flatMap { category in
                let bases: [String] = switch category.key {
                case "animals": ["KILLED", "SKINNED", "TRACKED"]
                case "fish": ["CAUGHT"]
                case "herbs": ["PICK"]
                default: []
                }
                return category.entries.flatMap { entry in
                    bases.map { CompendiumPair(base: $0, entryID: entry.id, category: category.key) }
                }
            }
            compendiumKeys = Set(compendiumPairs.map(\.key))
            pedModels = StaticData.loadPedModels()
            let plantRows = (StaticData.decode([[String]].self, from: "plant_models") ?? []).filter { $0.count >= 2 }
            plantModelList = plantRows.map { $0[0] }
            plantModels = Dictionary(plantRows.map { ($0[0], $0[1]) }, uniquingKeysWith: { first, _ in first })
            let herbs = compendium.first { $0.key == "herbs" }?.entries ?? []
            plantNames = Dictionary(herbs.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
            var keys = Set(categories.filter { $0.group == "Shops" }.map(\.key))
            keys.formUnion(["live_perfect", "live_horse", "live_plant", "live_gold", "live_money"])
            defaultLayerKeys = keys
        }
    }

    private static var loaded: Loaded { DataFiles.shared.staticData }
    static var categories: [MapCategory] { loaded.categories }
    static var compendium: [CompendiumCategory] { loaded.compendium }
    static var compendiumPairs: [CompendiumPair] { loaded.compendiumPairs }
    static var compendiumKeys: Set<String> { loaded.compendiumKeys }
    static var pedModels: [UInt32: PedModel] { loaded.pedModels }
    static var defaultLayerKeys: Set<String> { loaded.defaultLayerKeys }
    static var plantModels: [String: String] { loaded.plantModels }
    static var plantNames: [String: String] { loaded.plantNames }
    /// Everything to send with watchObjects. Gold and money first: plugins before 1.1.0 keep only 128 names.
    static var watchedObjectModels: [String] { liveObjectModels + loaded.plantModelList }

    static let liveObjectModels: [String] = [
        "s_pickup_goldbar01x", "s_pickup_goldbar02x", "p_inv_treasuregoldbar01x", "p_inv_treasuregoldbar02x",
        "p_goldstack01x", "p_inv_treasuregoldcross01x", "p_goldnugget01x", "p_goldnugget02x", "p_goldnugget03x",
        "p_goldnugget04x", "p_goldnuggetgroup01x", "p_moneybag01x", "p_moneybag04x", "p_moneybag05x",
        "p_moneybaggen02x", "p_moneystack01x", "p_moneystack02x", "p_moneystack03x", "p_worm_moneystack01x",
        "p_coinstack01", "p_coinstack02",
    ]

    static let liveObjectKind: [String: LiveKind] = {
        var map: [String: LiveKind] = [:]
        for model in liveObjectModels {
            map[model] = model.contains("gold") || model.contains("nugget") ? .gold : .money
        }
        return map
    }()

    static func objectLabel(_ model: String) -> String {
        if model.contains("goldbar") { return "Gold bar" }
        if model.contains("nugget") { return "Gold nugget" }
        if model.contains("goldstack") { return "Gold stack" }
        if model.contains("goldcross") { return "Gold cross" }
        if model.contains("moneybag") { return "Money bag" }
        if model.contains("coin") { return "Coins" }
        return "Money"
    }

    static func compendiumCategory(for key: String) -> CompendiumCategory? {
        compendium.first { $0.key == key }
    }

    /// The compendium entry for a live map name, e.g. "American Badger" or "Bluegill".
    static func compendiumEntry(named name: String, category: String? = nil) -> CompendiumEntry? {
        let sections = category.map { key in compendium.filter { $0.key == key } } ?? compendium
        for section in sections {
            if let entry = section.entries.first(where: {
                $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
            }) {
                return entry
            }
        }
        return nil
    }

    // MARK: Loading

    private static func decode<T: Decodable>(_ type: T.Type, from resource: String) -> T? {
        DataFiles.decode(T.self, "\(resource).json")
    }

    private static func loadCategories() -> [MapCategory] {
        struct RawCategory: Decodable {
            let group: String
            let key: String
            let name: String
            let icon: String
            let points: [RawPoint]
        }
        // Points arrive as [x, y, name]; decode them by hand so a single bad row
        // cannot take the whole catalogue with it.
        struct RawPoint: Decodable {
            let x: Double
            let y: Double
            let name: String

            init(from decoder: Decoder) throws {
                var c = try decoder.unkeyedContainer()
                x = try c.decode(Double.self)
                y = try c.decode(Double.self)
                name = try c.decode(String.self)
            }
        }

        guard let raw = decode([RawCategory].self, from: "locations") else { return [] }
        return raw.map { category in
            let points = category.points.enumerated().compactMap { index, point in
                POI(
                    id: "\(category.key)#\(index)",
                    name: point.name,
                    point: WorldPoint(x: point.x, y: point.y)
                )
            }
            return MapCategory(
                group: category.group,
                key: category.key,
                name: category.name,
                icon: category.icon,
                points: points
            )
        }
    }

    private static func loadCompendium() -> [CompendiumCategory] {
        guard let raw = decode([String: [[String]]].self, from: "compendium") else { return [] }
        let order = ["animals", "fish", "herbs"]
        return order.compactMap { key in
            guard let rows = raw[key], let meta = Catalogue.compendiumKinds[key] else { return nil }
            let entries = rows.compactMap { row -> CompendiumEntry? in
                guard row.count >= 2 else { return nil }
                return CompendiumEntry(id: row[0], name: row[1], category: key)
            }
            return CompendiumCategory(key: key, title: meta.title, verb: meta.verb, entries: entries)
        }
    }

    private static func loadPedModels() -> [UInt32: PedModel] {
        guard let raw = decode([String: [String]].self, from: "ped_models") else { return [:] }
        var models: [UInt32: PedModel] = [:]
        models.reserveCapacity(raw.count)
        for (hash, value) in raw {
            guard value.count >= 2, let numeric = UInt32(hash) else { continue }
            let kind: LiveKind = switch value[0] {
            case "horse": .horse
            case "fish": .fish
            default: .animal
            }
            models[numeric] = PedModel(kind: kind, name: value[1])
        }
        return models
    }
}
