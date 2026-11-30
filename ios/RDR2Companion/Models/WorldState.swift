import Foundation

// MARK: - Geometry

struct WorldPoint: Hashable, Sendable {
    var x: Double
    var y: Double

    static let mapCenter = WorldPoint(x: -1500, y: -540)
    static let valentine = WorldPoint(x: -369, y: 788)

    func distance(to other: WorldPoint) -> Double {
        hypot(other.x - x, other.y - y)
    }

    /// Compass bearing in degrees, 0 = north, clockwise.
    func bearing(to other: WorldPoint) -> Double {
        var degrees = atan2(other.x - x, other.y - y) * 180 / .pi
        if degrees < 0 { degrees += 360 }
        return degrees
    }
}

// MARK: - Live state

struct WorldState: Decodable, Sendable, Equatable {
    struct Ped: Decodable, Sendable, Equatable {
        var x: Double = 0
        var y: Double = 0
        var z: Double = 0
        var heading: Double = 0
        var health: Double = 0
        var healthMax: Double = 0
        var stamina: Double = 0
        var staminaMax: Double = 0
        var healthCore: Double = 0
        var staminaCore: Double = 0
        var deadEye: Double?
        var deadEyeMax: Double?
        var deadEyeCore: Double?
        var dead: Bool = false
        var bounty: Double?
        var wantedLevel: Double?
        var riding: Bool?

        var point: WorldPoint { WorldPoint(x: x, y: y) }

        enum CodingKeys: String, CodingKey {
            case x, y, z, heading, health, healthMax, stamina, staminaMax
            case healthCore, staminaCore, deadEye, deadEyeMax, deadEyeCore
            case dead, bounty, wantedLevel, riding
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            x = try c.decodeIfPresent(Double.self, forKey: .x) ?? 0
            y = try c.decodeIfPresent(Double.self, forKey: .y) ?? 0
            z = try c.decodeIfPresent(Double.self, forKey: .z) ?? 0
            heading = try c.decodeIfPresent(Double.self, forKey: .heading) ?? 0
            health = try c.decodeIfPresent(Double.self, forKey: .health) ?? 0
            healthMax = try c.decodeIfPresent(Double.self, forKey: .healthMax) ?? 0
            stamina = try c.decodeIfPresent(Double.self, forKey: .stamina) ?? 0
            staminaMax = try c.decodeIfPresent(Double.self, forKey: .staminaMax) ?? 0
            healthCore = try c.decodeIfPresent(Double.self, forKey: .healthCore) ?? 0
            staminaCore = try c.decodeIfPresent(Double.self, forKey: .staminaCore) ?? 0
            deadEye = try c.decodeIfPresent(Double.self, forKey: .deadEye)
            deadEyeMax = try c.decodeIfPresent(Double.self, forKey: .deadEyeMax)
            deadEyeCore = try c.decodeIfPresent(Double.self, forKey: .deadEyeCore)
            dead = try c.decodeIfPresent(Bool.self, forKey: .dead) ?? false
            bounty = try c.decodeIfPresent(Double.self, forKey: .bounty)
            wantedLevel = try c.decodeIfPresent(Double.self, forKey: .wantedLevel)
            riding = try c.decodeIfPresent(Bool.self, forKey: .riding)
        }

        init(
            x: Double, y: Double, z: Double = 0, heading: Double = 0,
            health: Double, healthMax: Double, stamina: Double, staminaMax: Double,
            healthCore: Double, staminaCore: Double, deadEye: Double? = nil,
            deadEyeMax: Double? = nil, deadEyeCore: Double? = nil, dead: Bool = false,
            bounty: Double? = nil, wantedLevel: Double? = nil, riding: Bool? = nil
        ) {
            self.x = x
            self.y = y
            self.z = z
            self.heading = heading
            self.health = health
            self.healthMax = healthMax
            self.stamina = stamina
            self.staminaMax = staminaMax
            self.healthCore = healthCore
            self.staminaCore = staminaCore
            self.deadEye = deadEye
            self.deadEyeMax = deadEyeMax
            self.deadEyeCore = deadEyeCore
            self.dead = dead
            self.bounty = bounty
            self.wantedLevel = wantedLevel
            self.riding = riding
        }
    }

    struct GameClock: Decodable, Sendable, Equatable {
        var hour: Int = 0
        var minute: Int = 0
        var weekday: Int = 0
        var day: Int = 1
        var month: Int = 1
        var year: Int = 1899

        enum CodingKeys: String, CodingKey { case hour, minute, weekday, day, month, year }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            hour = try c.decodeIfPresent(Int.self, forKey: .hour) ?? 0
            minute = try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0
            weekday = try c.decodeIfPresent(Int.self, forKey: .weekday) ?? 0
            day = try c.decodeIfPresent(Int.self, forKey: .day) ?? 1
            month = try c.decodeIfPresent(Int.self, forKey: .month) ?? 1
            year = try c.decodeIfPresent(Int.self, forKey: .year) ?? 1899
        }
    }

    struct Weather: Decodable, Sendable, Equatable {
        var current: String = ""
        var next: String = ""
        var blend: Double = 0

        var isTransitioning: Bool { !current.isEmpty && !next.isEmpty && current != next }

        var displayName: String { WeatherLookup.display(current).label }
        var symbol: String { WeatherLookup.display(current).symbol }

        enum CodingKeys: String, CodingKey { case current, next, blend }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            current = try c.decodeIfPresent(String.self, forKey: .current) ?? ""
            next = try c.decodeIfPresent(String.self, forKey: .next) ?? ""
            blend = try c.decodeIfPresent(Double.self, forKey: .blend) ?? 0
        }

        init(current: String, next: String, blend: Double) {
            self.current = current
            self.next = next
            self.blend = blend
        }
    }

    struct Challenge: Decodable, Sendable, Equatable {
        var rank: Int
        var max: Int
    }

    struct LooseNumber: Decodable, Sendable, Equatable {
        let value: Double?

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() {
                value = nil
            } else if let double = try? c.decode(Double.self) {
                value = double
            } else {
                value = nil
            }
        }
    }

    struct NearbyPed: Decodable, Sendable, Equatable {
        let hash: UInt32
        let x: Double
        let y: Double
        let dead: Bool
        let quality: Int

        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            hash = try c.decode(UInt32.self)
            x = try c.decode(Double.self)
            y = try c.decode(Double.self)
            dead = try c.decode(Bool.self)
            quality = try c.decode(Int.self)
        }

        var point: WorldPoint { WorldPoint(x: x, y: y) }
    }

    struct NearbyObject: Decodable, Sendable, Equatable {
        let model: String
        let x: Double
        let y: Double

        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            model = try c.decode(String.self)
            x = try c.decode(Double.self)
            y = try c.decode(Double.self)
        }

        var point: WorldPoint { WorldPoint(x: x, y: y) }
    }

    struct Nearby: Decodable, Sendable, Equatable {
        var peds: [NearbyPed] = []
        var objects: [NearbyObject] = []

        enum CodingKeys: String, CodingKey { case peds, objects }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // A single entity the game failed to report must not take the whole
            // state frame down, so each list is decoded independently.
            peds = (try? c.decode([NearbyPed].self, forKey: .peds)) ?? []
            objects = (try? c.decode([NearbyObject].self, forKey: .objects)) ?? []
        }
    }

    var type: String?
    var player: Ped
    var horse: Ped?
    var cash: Double?
    var time: GameClock?
    var weather: Weather?
    var onMission: Bool?
    var waypoint: WorldPoint?
    var challenges: [String: Challenge]?
    var stats: [String: LooseNumber]?
    var compendium: [String: Int]?
    var nearby: Nearby?

    enum CodingKeys: String, CodingKey {
        case type, player, horse, cash, time, weather, onMission, waypoint
        case challenges, stats, compendium, nearby
    }

    enum WaypointKeys: String, CodingKey {
        case x, y
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(String.self, forKey: .type)
        player = try c.decode(Ped.self, forKey: .player)
        horse = try c.decodeIfPresent(Ped.self, forKey: .horse)
        cash = try c.decodeIfPresent(Double.self, forKey: .cash)
        time = try c.decodeIfPresent(GameClock.self, forKey: .time)
        weather = try c.decodeIfPresent(Weather.self, forKey: .weather)
        onMission = try c.decodeIfPresent(Bool.self, forKey: .onMission)
        challenges = try c.decodeIfPresent([String: Challenge].self, forKey: .challenges)
        stats = try c.decodeIfPresent([String: LooseNumber].self, forKey: .stats)
        compendium = try c.decodeIfPresent([String: Int].self, forKey: .compendium)
        nearby = try c.decodeIfPresent(Nearby.self, forKey: .nearby)

        if let waypointContainer = try? c.nestedContainer(keyedBy: WaypointKeys.self, forKey: .waypoint),
           let x = try? waypointContainer.decodeIfPresent(Double.self, forKey: .x),
           let y = try? waypointContainer.decodeIfPresent(Double.self, forKey: .y) {
            waypoint = WorldPoint(x: x, y: y)
        } else {
            waypoint = nil
        }
    }

    func stat(_ key: String) -> Double? {
        stats?[key]?.value
    }

    var playerPoint: WorldPoint { player.point }
    var isDead: Bool { player.dead }
    var wanted: Bool { (player.wantedLevel ?? 0) > 0 }
}

// MARK: - Weather names

enum WeatherLookup {
    struct Info {
        let label: String
        let symbol: String
    }

    static func display(_ raw: String) -> Info {
        switch raw.uppercased() {
        case "SUNNY", "HIGHPRESSURE": Info(label: "Clear", symbol: "sun.max.fill")
        case "CLOUDS": Info(label: "Cloudy", symbol: "cloud.sun.fill")
        case "OVERCAST": Info(label: "Overcast", symbol: "cloud.fill")
        case "OVERCASTDARK": Info(label: "Dark overcast", symbol: "cloud.fill")
        case "MISTY", "FOG": Info(label: raw.uppercased() == "FOG" ? "Fog" : "Misty", symbol: "cloud.fog.fill")
        case "DRIZZLE": Info(label: "Drizzle", symbol: "cloud.drizzle.fill")
        case "SHOWER": Info(label: "Showers", symbol: "cloud.rain.fill")
        case "RAIN": Info(label: "Rain", symbol: "cloud.rain.fill")
        case "THUNDER": Info(label: "Thunder", symbol: "cloud.bolt.fill")
        case "THUNDERSTORM": Info(label: "Thunderstorm", symbol: "cloud.bolt.rain.fill")
        case "HAIL": Info(label: "Hail", symbol: "cloud.hail.fill")
        case "SLEET": Info(label: "Sleet", symbol: "cloud.sleet.fill")
        case "SNOWLIGHT": Info(label: "Light snow", symbol: "cloud.snow.fill")
        case "SNOW": Info(label: "Snow", symbol: "cloud.snow.fill")
        case "SNOWCLEARING": Info(label: "Snow clearing", symbol: "cloud.sun.fill")
        case "BLIZZARD", "GROUNDBLIZZARD": Info(label: "Blizzard", symbol: "wind.snow")
        case "WHITEOUT": Info(label: "Whiteout", symbol: "wind.snow")
        case "SANDSTORM": Info(label: "Sandstorm", symbol: "sun.dust.fill")
        case "HURRICANE": Info(label: "Hurricane", symbol: "hurricane")
        case "": Info(label: "Unknown", symbol: "cloud.fill")
        default:
            if raw.hasPrefix("0x") { Info(label: "Unknown weather", symbol: "cloud.fill") }
            else { Info(label: raw.capitalized, symbol: "cloud.fill") }
        }
    }
}
