import Foundation

// MARK: - Presentation formats

enum Fmt {
    /// Groups an integer with commas, e.g. 1234567 -> "1,234,567".
    static func group(_ value: Int) -> String {
        let negative = value < 0
        var digits = Array(String(abs(value)))
        var groups: [String] = []
        while digits.count > 3 {
            groups.insert(String(digits.suffix(3)), at: 0)
            digits.removeLast(3)
        }
        groups.insert(String(digits), at: 0)
        return (negative ? "-" : "") + groups.joined(separator: ",")
    }

    static func integer(_ value: Double) -> String {
        group(Int(value.rounded()))
    }

    static func integer(_ value: Int) -> String {
        group(value)
    }

    static func cash(cents: Double?, decimals: Bool = true) -> String {
        guard let cents, cents.isFinite else { return "—" }
        let negative = cents < 0
        let absolute = Int(abs(cents).rounded())
        let dollars = absolute / 100
        let remainder = absolute % 100
        let sign = negative ? "-" : ""
        if decimals {
            return "\(sign)$\(group(dollars)).\(String(format: "%02d", remainder))"
        }
        return "\(sign)$\(group(dollars))"
    }

    static func distance(_ meters: Double) -> String {
        guard meters.isFinite else { return "—" }
        if meters < 1000 { return "\(Int(meters.rounded())) m" }
        if meters < 10_000 { return String(format: "%.1f km", meters / 1000) }
        return "\(Int((meters / 1000).rounded())) km"
    }

    static func coordinate(_ value: Double) -> String {
        String(format: "%.0f", value)
    }

    static func position(_ point: WorldPoint) -> String {
        "\(coordinate(point.x)), \(coordinate(point.y))"
    }

    static func clock(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute)
    }

    static func gameDate(_ clock: WorldState.GameClock) -> String {
        "\(clock.day) \(monthName(clock.month)) \(String(format: "%04d", clock.year))"
    }

    static func monthName(_ month: Int) -> String {
        let names = ["", "January", "February", "March", "April", "May", "June",
                     "July", "August", "September", "October", "November", "December"]
        guard month >= 1, month < names.count else { return "—" }
        return names[month]
    }

    static func bearing(_ degrees: Double) -> String {
        let directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360)
        let index = Int((normalized / 45).rounded()) % 8
        return directions[index]
    }

    static func percent(_ value: Double, of max: Double) -> Double {
        guard max > 0 else { return 0 }
        return min(1, Swift.max(0, value / max))
    }

    static func playTime(milliseconds: Double) -> String {
        let totalMinutes = Int(milliseconds / 60_000)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "\(minutes)m" }
        return "\(hours)h \(minutes)m"
    }

    static func miles(_ meters: Double) -> String {
        String(format: "%.1f mi", meters / 1609.34)
    }

    static func sign(_ value: Double) -> String {
        value > 0 ? "+\(Int(value.rounded()))" : "\(Int(value.rounded()))"
    }

    static func honor(_ value: Double) -> String {
        value >= 0 ? "+\(Int(value.rounded()))" : "\(Int(value.rounded()))"
    }
}

// MARK: - Stats catalogue

enum StatFormat: Sendable {
    case count, percent, meters, miles, cents, duration, raw

    func format(_ value: Double) -> String {
        switch self {
        case .count: Fmt.integer(value)
        case .percent: "\(Int(value.rounded()))%"
        case .meters: "\(Int(value.rounded())) m"
        case .miles: Fmt.miles(value)
        case .cents: Fmt.cash(cents: value)
        case .duration: Fmt.playTime(milliseconds: value)
        case .raw: value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
        }
    }
}

struct StatSpec: Identifiable, Sendable {
    let group: String
    let label: String
    let base: String
    let permutation: String
    let format: StatFormat

    var id: String { key }
    var key: String { permutation.isEmpty ? base : "\(base)|\(permutation)" }
    var watchPair: [String] { [base, permutation] }
}

enum Catalogue {
    static let stats: [StatSpec] = [
        .init(group: "Combat", label: "Kills", base: "KILLS", permutation: "", format: .count),
        .init(group: "Combat", label: "Headshots", base: "HEADSHOTS", permutation: "", format: .count),
        .init(group: "Combat", label: "Accuracy", base: "WEAPON_ACCURACY", permutation: "", format: .percent),
        .init(group: "Combat", label: "Furthest kill", base: "FURTHEST_KILL", permutation: "", format: .meters),
        .init(group: "Combat", label: "Executions", base: "EXECUTIONS", permutation: "", format: .count),
        .init(group: "Combat", label: "Disarms", base: "DISARMS", permutation: "", format: .count),

        .init(group: "Travel", label: "Walking", base: "DIST", permutation: "WALKING", format: .miles),
        .init(group: "Travel", label: "Running", base: "DIST", permutation: "RUNNING", format: .miles),
        .init(group: "Travel", label: "Sprinting", base: "DIST", permutation: "SPRINTING", format: .miles),
        .init(group: "Travel", label: "Horseback", base: "DIST", permutation: "MOUNT", format: .miles),
        .init(group: "Travel", label: "Wagon", base: "DIST", permutation: "WAGON", format: .miles),
        .init(group: "Travel", label: "Coach", base: "DIST", permutation: "COACH", format: .miles),
        .init(group: "Travel", label: "Train", base: "DIST_TYPE", permutation: "TRAIN", format: .miles),
        .init(group: "Travel", label: "Swimming", base: "DIST", permutation: "SWIMMING", format: .miles),

        .init(group: "Money & honor", label: "Honor", base: "HONOR_CURRENT", permutation: "", format: .raw),
        .init(group: "Money & honor", label: "Earned", base: "LIFETIME_MONEY_EARNED", permutation: "", format: .cents),
        .init(group: "Money & honor", label: "Spent", base: "LIFETIME_MONEY_SPENT", permutation: "", format: .cents),
        .init(group: "Money & honor", label: "Highest bounty", base: "HIGHEST_BOUNTY", permutation: "", format: .cents),

        .init(group: "Misc", label: "Missions progressed", base: "MISSIONS_PROGRESSED", permutation: "", format: .count),
        .init(group: "Misc", label: "Fish caught", base: "FISH_CAUGHT", permutation: "", format: .count),
        .init(group: "Misc", label: "Legendary fish", base: "LEGENDARY_FISH_CAUGHT", permutation: "", format: .count),
        .init(group: "Misc", label: "Horses broken", base: "HORSES_BROKEN", permutation: "", format: .count),
        .init(group: "Misc", label: "Deaths", base: "DEATHS", permutation: "", format: .count),
        .init(group: "Misc", label: "Baths taken", base: "BATHS_TAKEN", permutation: "", format: .count),
        .init(group: "Misc", label: "Dead Eye uses", base: "SPECIAL_ABILITY_ACTIVE_NUM", permutation: "", format: .count),
        .init(group: "Misc", label: "Play time", base: "TOTAL_PLAYING_TIME", permutation: "", format: .duration),
    ]

    struct ChallengeInfo: Sendable, Identifiable {
        let key: String
        let name: String
        let symbol: String
        var id: String { key }
    }

    static let challenges: [ChallengeInfo] = [
        .init(key: "bandit", name: "Bandit", symbol: "theatermasks.fill"),
        .init(key: "explorer", name: "Explorer", symbol: "map.fill"),
        .init(key: "gambler", name: "Gambler", symbol: "suit.spade.fill"),
        .init(key: "herbalist", name: "Herbalist", symbol: "leaf.fill"),
        .init(key: "horseman", name: "Horseman", symbol: "figure.equestrian.sports"),
        .init(key: "masterHunter", name: "Master Hunter", symbol: "pawprint.fill"),
        .init(key: "sharpshooter", name: "Sharpshooter", symbol: "scope"),
        .init(key: "survivalist", name: "Survivalist", symbol: "tent.fill"),
        .init(key: "weaponsExpert", name: "Weapons Expert", symbol: "hammer.fill"),
    ]

    static let compendiumKinds: [String: (title: String, verb: String, verbs: [String: String])] = [
        "animals": ("Animals", "hunted", ["KILLED": "killed", "SKINNED": "skinned", "TRACKED": "tracked"]),
        "fish": ("Fish", "caught", ["CAUGHT": "caught"]),
        "herbs": ("Plants", "picked", ["PICK": "picked"]),
    ]
}
