import Foundation
import Observation

struct NearbyItem: Identifiable, Sendable, Hashable {
    let id: String
    let kind: LiveKind
    let name: String
    let point: WorldPoint
    let dead: Bool
    let quality: Int
    let model: String?
}

@MainActor
@Observable
final class GameStore {
    enum Phase: Equatable {
        case idle
        case connecting
        case live
        case offline

        var isBusy: Bool { self == .connecting }
    }

    enum Status: Equatable {
        case idle, connecting, live, waiting, lost, paused

        var label: String {
            switch self {
            case .idle: "OFFLINE"
            case .connecting: "CONNECTING"
            case .live: "LIVE"
            case .waiting: "WAITING"
            case .lost: "LINK LOST"
            case .paused: "ONLINE · PAUSED"
            }
        }
    }

    // MARK: Observed state

    private(set) var phase: Phase = .idle
    private(set) var state: WorldState?
    private(set) var lastRawState: String?
    private(set) var lastError: String?
    private(set) var lastStateAt: Date?
    /// When the plugin last said it is paused (the player is in Red Dead Online).
    private(set) var pausedAt: Date?
    private(set) var connectedAt: Date?
    /// The plugin's version and protocol. Plugins before 1.1.0 send neither, which means protocol 1.
    private(set) var pluginVersion: String?
    private(set) var pluginProtocol: Int?
    private(set) var hasConnected = false
    private(set) var now = Date()

    private(set) var trail: [[WorldPoint]] = [[]]
    var companionWaypoint: WorldPoint?
    var companionWaypointLabel: String?
    private(set) var trailDistanceMeters: Double = 0
    private(set) var nearby: [NearbyItem] = []
    private(set) var liveCounts: [String: Int] = [:]
    private(set) var speciesFilter: Set<String> = []
    private(set) var hiddenSpecies: Set<String> = []
    private(set) var compStats: [String: Double] = [:]
    private(set) var compSeenKeys: Set<String> = []
    private(set) var compPage = 0
    private(set) var connectionLog: [String] = []

    // MARK: Preferences

    private(set) var host: String
    private(set) var autoConnect: Bool
    private(set) var recentHosts: [String]
    private(set) var layers: Set<String>
    private(set) var showTrail: Bool
    private(set) var hapticsEnabled: Bool
    private(set) var keepAwake: Bool

    // MARK: Internals

    @ObservationIgnored private var socket: URLSessionWebSocketTask?
    @ObservationIgnored private var socketSession: URLSession?
    @ObservationIgnored private var socketDelegate: SocketOpenDelegate?
    @ObservationIgnored private var socketOpenedAt: Date?
    @ObservationIgnored private var activeSocketID: UUID?
    @ObservationIgnored private var connectionTask: Task<Void, Never>?
    @ObservationIgnored private var watchTask: Task<Void, Never>?
    @ObservationIgnored private var clockTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var sessionReceivedState = false
    @ObservationIgnored private var userStopped = false
    @ObservationIgnored private var didStart = false
    @ObservationIgnored private var resentWaypoint = false
    @ObservationIgnored private var lastNearbySignature: [NearbyItem] = []
    @ObservationIgnored private var decoder = JSONDecoder()

    @ObservationIgnored private let defaults = UserDefaults.standard

    nonisolated static let port = 8765
    /// The plugin protocol this app speaks. Raise it together with the plugin's PROTOCOL.
    static let protocolVersion = 1
    static let maxCompediumPage = 70
    static let plantMergeMetres = 3.0

    // MARK: Init

    init() {
        let defaults = UserDefaults.standard
        #if DEBUG
        let environmentHost = ProcessInfo.processInfo.environment["RDR2_COMPANION_HOST"]
        #else
        let environmentHost: String? = nil
        #endif
        let savedHost = environmentHost ?? defaults.string(forKey: "host") ?? ""
        host = Self.normalizeHost(savedHost)
        autoConnect = defaults.object(forKey: "autoConnect") as? Bool ?? true
        recentHosts = defaults.stringArray(forKey: "recentHosts") ?? []
        showTrail = defaults.object(forKey: "showTrail") as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: "haptics") as? Bool ?? true
        keepAwake = defaults.object(forKey: "keepAwake") as? Bool ?? true
        if let savedLayers = defaults.stringArray(forKey: "layerKeys") {
            layers = Set(savedLayers)
            // The Plants layer arrived after the first release. Turn it on once
            // for existing installs too; their saved layer list predates it.
            if !defaults.bool(forKey: "plantLayerSeeded") {
                layers.insert(LiveKind.plant.key)
                defaults.set(true, forKey: "plantLayerSeeded")
                defaults.set(Array(layers).sorted(), forKey: "layerKeys")
            }
        } else {
            layers = StaticData.defaultLayerKeys
        }
        speciesFilter = Set(defaults.stringArray(forKey: "speciesFilter") ?? [])
        hiddenSpecies = Set(defaults.stringArray(forKey: "hiddenSpecies") ?? [])
        connectionLog = defaults.stringArray(forKey: "connectionLog") ?? []
    }

    // MARK: Derived

    var player: WorldState.Ped? { state?.player }
    var horse: WorldState.Ped? { state?.horse }
    var cash: Double? { state?.cash }
    var clock: WorldState.GameClock? { state?.time }
    var weather: WorldState.Weather? { state?.weather }
    var gameWaypoint: WorldPoint? { state?.waypoint }
    var hasHost: Bool { !host.isEmpty }

    var streaming: Bool {
        guard phase == .live, let lastStateAt else { return false }
        return now.timeIntervalSince(lastStateAt) < 5
    }

    var isPaused: Bool {
        guard phase == .live, let pausedAt else { return false }
        return now.timeIntervalSince(pausedAt) < 5
    }

    private var lastMessageAt: Date? { [lastStateAt, pausedAt].compactMap { $0 }.max() }

    var status: Status {
        if isPaused { return .paused }
        if streaming { return .live }
        switch phase {
        case .idle: return .idle
        case .connecting: return .connecting
        case .live: return .waiting
        case .offline: return .lost
        }
    }

    /// Set when the plugin speaks a different protocol than this app, so one of them needs updating.
    var protocolProblem: String? {
        guard let pluginProtocol else { return nil }
        if pluginProtocol < Self.protocolVersion {
            return "The plugin on your PC is outdated. Install the latest rdr2_companion.asi from GitHub."
        }
        if pluginProtocol > Self.protocolVersion {
            return "This app is older than the plugin on your PC. Update the app."
        }
        return nil
    }

    var statusDetail: String {
        if isPaused { return "You are in Red Dead Online. The companion works in Story Mode only." }
        if phase == .live, let protocolProblem { return protocolProblem }
        if let lastStateAt {
            let age = now.timeIntervalSince(lastStateAt)
            if age < 2 { return "Live from Story Mode" }
            if age < 60 { return "Last update \(Int(age))s ago" }
            return "Last update \(Int(age / 60))m ago"
        }
        if socketOpenedAt != nil {
            return "WebSocket connected. Waiting for the game to send state."
        }
        if let lastError { return lastError }
        return hasHost ? "Connecting to \(host):\(Self.port)" : "No gaming PC configured"
    }

    var waypointDistance: Double? {
        guard let player, let companionWaypoint else { return nil }
        return player.point.distance(to: companionWaypoint)
    }

    var waypointBearing: Double? {
        guard let player, let companionWaypoint else { return nil }
        return player.point.bearing(to: companionWaypoint)
    }

    var gameWaypointDistance: Double? {
        guard let player, let gameWaypoint else { return nil }
        return player.point.distance(to: gameWaypoint)
    }

    var nearestSettlement: String? {
        guard let player = state?.player.point else { return nil }
        var best: (name: String, distance: Double)?
        for category in StaticData.categories where category.group == "Shops" {
            for poi in category.points {
                guard let comma = poi.name.lastIndex(of: ",") else { continue }
                let town = poi.name[poi.name.index(after: comma)...]
                    .trimmingCharacters(in: .whitespaces)
                let distance = poi.point.distance(to: player)
                if distance < (best?.distance ?? .infinity) {
                    best = (town, distance)
                }
            }
        }
        guard let best, best.distance < 2600 else { return nil }
        return best.name
    }

    var trailPoints: Int { trail.reduce(0) { $0 + $1.count } }

    var compendiumPageCount: Int {
        max(1, Int(ceil(Double(StaticData.compendiumPairs.count) / Double(Self.maxCompediumPage))))
    }

    var compendiumProgress: Double {
        guard !StaticData.compendiumPairs.isEmpty else { return 0 }
        let done = compStats.values.filter { $0 > 0 }.count
        return Double(done) / Double(StaticData.compendiumPairs.count)
    }

    var compendiumScanProgress: Double {
        guard !StaticData.compendiumPairs.isEmpty else { return 1 }
        return min(1, Double(compSeenKeys.count) / Double(StaticData.compendiumPairs.count))
    }

    func isEnabled(_ layerKey: String) -> Bool { layers.contains(layerKey) }

    func liveCount(for kind: LiveKind) -> Int { liveCounts[kind.key] ?? 0 }

    // MARK: Species filter

    var hasSpeciesFilter: Bool { !speciesFilter.isEmpty }

    var filteredNearbyCount: Int {
        nearby.filter { isLiveVisible($0) }.count
    }

    var filteredSpeciesCount: Int {
        nearby.filter { item in
            let animalLike: Bool
            switch item.kind {
            case .animal, .perfect, .fish, .horse: animalLike = true
            case .plant, .gold, .money: animalLike = false
            }
            return animalLike && speciesFilter.contains(item.name)
        }.count
    }

    var speciesFilterSummary: String {
        if speciesFilter.isEmpty { return "All animals" }
        let names = speciesFilter.sorted()
        if names.count == 1 { return names[0] }
        if names.count == 2 { return names.joined(separator: " · ") }
        return "\(names.count) species"
    }

    func isLiveVisible(_ item: NearbyItem) -> Bool {
        switch item.kind {
        case .animal, .perfect, .fish, .horse:
            guard !hiddenSpecies.contains(item.name) else { return false }
            return speciesFilter.isEmpty || speciesFilter.contains(item.name)
        case .plant, .gold, .money:
            return true
        }
    }

    func setSpeciesFilter(_ names: Set<String>) {
        speciesFilter = names
        defaults.set(Array(names).sorted(), forKey: "speciesFilter")
        if !names.isEmpty {
            // Selecting a species is a request to see it; make sure the
            // relevant live layers are on. The layer toggles still let the
            // player hide normal or perfect animals explicitly afterwards.
            let animalLayers = ["live_animal", "live_perfect", "live_fish", "live_horse"]
            var changed = false
            for layer in animalLayers where !layers.contains(layer) {
                layers.insert(layer)
                changed = true
            }
            if changed {
                defaults.set(Array(layers).sorted(), forKey: "layerKeys")
            }
        }
    }

    func toggleSpecies(_ name: String) {
        var next = speciesFilter
        if next.contains(name) {
            next.remove(name)
        } else {
            next.insert(name)
        }
        setSpeciesFilter(next)
        Haptics.tap()
    }

    func clearSpeciesFilter() {
        speciesFilter.removeAll()
        defaults.removeObject(forKey: "speciesFilter")
        Haptics.tap()
    }

    func hideSpecies(_ name: String) {
        guard hiddenSpecies.insert(name).inserted else { return }
        saveHiddenSpecies()
        Haptics.tap()
    }

    func unhideSpecies(_ name: String) {
        guard hiddenSpecies.remove(name) != nil else { return }
        saveHiddenSpecies()
        Haptics.tap()
    }

    func clearHiddenSpecies() {
        guard !hiddenSpecies.isEmpty else { return }
        hiddenSpecies.removeAll()
        saveHiddenSpecies()
        Haptics.tap()
    }

    private func saveHiddenSpecies() {
        defaults.set(Array(hiddenSpecies).sorted(), forKey: "hiddenSpecies")
    }

    // MARK: Lifecycle

    func start() {
        guard !didStart else { return }
        didStart = true
        startClock()
        if autoConnect, !host.isEmpty, connectionTask == nil {
            connect(host: host)
        }
    }

    func ensureConnected() {
        guard autoConnect, !host.isEmpty, !userStopped else { return }
        guard phase != .connecting else { return }
        if phase != .live || (lastMessageAt.map { now.timeIntervalSince($0) > 25 } ?? true) {
            connect(host: host)
        }
    }

    /// Called when the app returns to the foreground. Sockets are killed when iOS
    /// suspends the app, so a stale stream gets a fresh connection.
    func appBecameActive() {
        now = Date()
        if hasConnected {
            if lastMessageAt.map({ Date().timeIntervalSince($0) > 8 }) ?? true {
                connect(host: host)
            }
        } else {
            ensureConnected()
        }
    }

    // MARK: Connection

    static func normalizeHost(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "" }
        if let scheme = value.range(of: "://") {
            value = String(value[scheme.upperBound...])
        }
        if let slash = value.firstIndex(where: { $0 == "/" || $0 == "?" }) {
            value = String(value[..<slash])
        }
        if let colon = value.lastIndex(of: ":"), !value.contains("]") {
            let port = value[value.index(after: colon)...]
            if !port.isEmpty, port.allSatisfy(\.isNumber) {
                value = String(value[..<colon])
            }
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func connect(host rawHost: String? = nil) {
        if let rawHost {
            let normalized = Self.normalizeHost(rawHost)
            guard !normalized.isEmpty else {
                lastError = "Enter the gaming PC's address first."
                return
            }
            if normalized != host {
                compStats.removeAll()
                compSeenKeys.removeAll()
                compPage = 0
            }
            host = normalized
            defaults.set(normalized, forKey: "host")
        }
        guard !host.isEmpty else {
            lastError = "Enter the gaming PC's address first."
            return
        }
        record("Connecting to ws://\(host):\(Self.port)")
        userStopped = false
        lastError = nil
        generation += 1
        let gen = generation
        connectionTask?.cancel()
        watchTask?.cancel()
        socketSession?.invalidateAndCancel()
        socketSession = nil
        socketDelegate = nil
        socketOpenedAt = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        phase = .connecting
        connectionTask = Task { [weak self] in
            await self?.connectionLoop(generation: gen)
        }
    }

    func disconnect() {
        record("Disconnected by user")
        userStopped = true
        generation += 1
        connectionTask?.cancel()
        connectionTask = nil
        watchTask?.cancel()
        watchTask = nil
        socketSession?.invalidateAndCancel()
        socketSession = nil
        socketDelegate = nil
        socketOpenedAt = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        phase = .idle
        lastError = nil
        Haptics.tap()
    }

    func forgetHost() {
        record("Forgot host")
        disconnect()
        host = ""
        compStats.removeAll()
        compSeenKeys.removeAll()
        compPage = 0
        defaults.removeObject(forKey: "host")
    }

    private func connectionLoop(generation gen: Int) async {
        var attempt = 0
        while !Task.isCancelled, gen == generation {
            do {
                try await runSession(generation: gen)
                if Task.isCancelled || gen != generation { break }
                throw StoreError.closed
            } catch is CancellationError {
                break
            } catch {
                guard gen == generation, !Task.isCancelled else { break }
                recordError(error)
                lastError = Self.friendly(error, host: host)
                record("Failed: \(lastError ?? "unknown error")")
                phase = .offline
                if attempt == 0 { Haptics.warning() }
            }
            attempt += 1
            guard !userStopped, gen == generation, !Task.isCancelled else { break }
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private func runSession(generation gen: Int) async throws {
        guard let url = URL(string: "ws://\(host):\(Self.port)") else {
            throw StoreError.badHost
        }

        let delegate = SocketOpenDelegate()
        let socketID = UUID()
        activeSocketID = socketID
        delegate.onOpen = { [weak self] in
            Task { @MainActor in self?.socketDidOpen(generation: gen, socketID: socketID) }
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        socketSession = session
        socketDelegate = delegate

        let task = session.webSocketTask(with: url)
        socket = task
        sessionReceivedState = false
        resentWaypoint = false
        socketOpenedAt = nil
        task.resume()

        startWatchLoop(generation: gen)

        // Keep the socket alive while the game loads. Only the *handshake* gets
        // a deadline; a connected socket that has not sent state yet is just
        // waiting on Story Mode.
        let watchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self else { return }
            if gen == self.generation, self.socketOpenedAt == nil {
                self.record("Handshake timed out after 15s")
                self.socket?.cancel(with: .goingAway, reason: nil)
            }
        }
        defer {
            watchdog.cancel()
            session.invalidateAndCancel()
            if socketSession === session { socketSession = nil }
            if socketDelegate === delegate { socketDelegate = nil }
            if socket === task { socket = nil }
            if gen == generation { socketOpenedAt = nil }
            if activeSocketID == socketID { activeSocketID = nil }
        }

        do {
            try await receiveLoop(task, generation: gen)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if gen != generation || Task.isCancelled { throw CancellationError() }
            recordError(error)
            if !sessionReceivedState, socketOpenedAt == nil {
                throw StoreError.noResponse
            }
            throw error
        }
        if gen != generation || Task.isCancelled { throw CancellationError() }
        throw StoreError.closed
    }

    private func socketDidOpen(generation gen: Int, socketID: UUID) {
        guard gen == generation, activeSocketID == socketID else { return }
        socketOpenedAt = Date()
        lastError = nil
        record("WebSocket open")
        // The handshake is up but the plugin may not have sent state yet; the
        // pill should say WAITING, not LINK LOST.
        phase = .live
        if !resentWaypoint, let waypoint = companionWaypoint {
            resentWaypoint = true
            sendJSON(["cmd": "setWaypoint", "x": waypoint.x, "y": waypoint.y])
        }
    }

    private func receiveLoop(_ task: URLSessionWebSocketTask, generation gen: Int) async throws {
        while !Task.isCancelled, gen == generation {
            let message = try await task.receive()
            guard gen == generation, !Task.isCancelled else { return }
            switch message {
            case .string(let text):
                handleMessage(text)
            case .data(let data):
                if let text = String(data: data, encoding: .utf8) {
                    handleMessage(text)
                }
            @unknown default:
                break
            }
        }
    }

    // MARK: Watching

    private func startWatchLoop(generation gen: Int) {
        watchTask?.cancel()
        compPage = 0
        watchTask = Task { [weak self] in
            guard let self else { return }
            var tick = 0
            while !Task.isCancelled, gen == self.generation {
                self.sendWatchPage()
                if tick % 10 == 0 { self.sendWatchObjects() }
                tick += 1
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func sendWatchPage() {
        guard socket != nil else { return }
        var pairs = Catalogue.stats.map(\.watchPair)
        let pageSize = Self.maxCompediumPage
        let start = compPage * pageSize
        if start < StaticData.compendiumPairs.count {
            let end = min(start + pageSize, StaticData.compendiumPairs.count)
            pairs.append(contentsOf: StaticData.compendiumPairs[start..<end].map { [$0.base, $0.entryID] })
        }
        compPage = (compPage + 1) % compendiumPageCount
        sendJSON(["cmd": "watchStats", "stats": pairs])
    }

    private func sendWatchObjects() {
        sendJSON(["cmd": "watchObjects", "models": StaticData.watchedObjectModels.map { [$0] }])
    }

    private func sendJSON(_ object: [String: Any]) {
        guard let socket, socket.state == .running else { return }
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        guard data.count < 4096 else {
            assertionFailure("Companion message is over the plugin's 4 KB limit")
            return
        }
        Task {
            try? await socket.send(.string(text))
        }
    }

    // MARK: Incoming state

    private struct FrameHeader: Decodable {
        var type: String?
        var version: String?
        var proto: Int?
        enum CodingKeys: String, CodingKey { case type, version, proto = "protocol" }
    }

    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        // {"type":"paused"} has no player, so it never decodes as a WorldState.
        let header = try? decoder.decode(FrameHeader.self, from: data)
        if let header {
            pluginProtocol = header.proto ?? 1
            pluginVersion = header.version ?? "1.0.0 or older"
        }
        if header?.type == "paused" {
            pausedAt = Date()
            phase = .live
            return
        }
        guard let decoded = try? decoder.decode(WorldState.self, from: data) else { return }
        guard decoded.type == nil || decoded.type == "state" else { return }
        pausedAt = nil

        if !sessionReceivedState {
            sessionReceivedState = true
            hasConnected = true
            connectedAt = Date()
            registerRecentHost(host)
            record("First state received")
            Haptics.success()
        }
        phase = .live
        lastError = nil
        state = decoded
        lastRawState = text
        lastStateAt = Date()

        if !resentWaypoint, let waypoint = companionWaypoint {
            resentWaypoint = true
            sendJSON(["cmd": "setWaypoint", "x": waypoint.x, "y": waypoint.y])
        }

        mergeCompendiumStats(decoded)
        appendTrail(decoded.player.point)
        rebuildNearby(decoded.nearby)
    }

    private func mergeCompendiumStats(_ state: WorldState) {
        guard let stats = state.stats else { return }
        for (key, loose) in stats where StaticData.compendiumKeys.contains(key) {
            compSeenKeys.insert(key)
            if let value = loose.value {
                compStats[key] = value
            }
        }
    }

    private func appendTrail(_ point: WorldPoint) {
        guard let last = trail.last?.last else {
            trail = [[point]]
            return
        }
        let distance = last.distance(to: point)
        if distance > 650 {
            trail.append([point])
        } else if distance >= 1.5 {
            trail[trail.count - 1].append(point)
            trailDistanceMeters += distance
        }
        var total = trail.reduce(0) { $0 + $1.count }
        while total > 6000, let first = trail.first, first.count > 1 {
            let drop = min(500, first.count)
            trail[0].removeFirst(drop)
            total -= drop
        }
    }

    private func rebuildNearby(_ nearby: WorldState.Nearby?) {
        guard let nearby else {
            if !self.nearby.isEmpty {
                self.nearby = []
                liveCounts = [:]
            }
            return
        }
        var items: [NearbyItem] = []
        items.reserveCapacity(nearby.peds.count + nearby.objects.count)
        for (index, ped) in nearby.peds.enumerated() {
            let model = StaticData.pedModels[ped.hash]
            let baseKind = model?.kind ?? .animal
            let kind: LiveKind = (baseKind == .animal && ped.quality == 2) ? .perfect : baseKind
            let name = model?.name ?? "Unknown (0x\(String(ped.hash, radix: 16)))"
            items.append(
                NearbyItem(
                    id: "ped-\(index)-\(ped.hash)",
                    kind: kind,
                    name: name,
                    point: ped.point,
                    dead: ped.dead,
                    quality: ped.quality,
                    model: nil
                )
            )
        }
        var plants: [NearbyItem] = []
        for (index, object) in nearby.objects.enumerated() {
            if let herb = StaticData.plantModels[object.model] {
                // A plant is several objects (stalks, flowers) a metre or two apart: show one marker per plant.
                if !plants.contains(where: { $0.model == herb && $0.point.distance(to: object.point) < Self.plantMergeMetres }) {
                    plants.append(
                        NearbyItem(
                            id: "plant-\(index)-\(herb)",
                            kind: .plant,
                            name: StaticData.plantNames[herb] ?? herb,
                            point: object.point,
                            dead: false,
                            quality: -1,
                            model: herb
                        )
                    )
                }
                continue
            }
            guard let kind = StaticData.liveObjectKind[object.model] else { continue }
            items.append(
                NearbyItem(
                    id: "obj-\(index)-\(object.model)",
                    kind: kind,
                    name: StaticData.objectLabel(object.model),
                    point: object.point,
                    dead: false,
                    quality: -1,
                    model: object.model
                )
            )
        }
        items.append(contentsOf: plants)
        // The plugin rescans once a second; skip the array diff when nothing changed.
        if items == lastNearbySignature { return }
        lastNearbySignature = items
        self.nearby = items
        var counts: [String: Int] = [:]
        for item in items { counts[item.kind.key, default: 0] += 1 }
        liveCounts = counts
    }

    private func startClock() {
        clockTask?.cancel()
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.now = Date()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Waypoints

    func setWaypoint(_ point: WorldPoint, label: String? = nil, fromMap: Bool = true) {
        let clamped = WorldPoint(
            x: min(max(point.x, -9999), 9999),
            y: min(max(point.y, -9999), 9999)
        )
        companionWaypoint = clamped
        companionWaypointLabel = label
        sendJSON(["cmd": "setWaypoint", "x": clamped.x, "y": clamped.y])
        if fromMap { Haptics.pin() }
    }

    func clearWaypoint() {
        guard companionWaypoint != nil else { return }
        companionWaypoint = nil
        companionWaypointLabel = nil
        sendJSON(["cmd": "clearWaypoint"])
        Haptics.tap()
    }

    func clearTrail() {
        trail = [[]]
        trailDistanceMeters = 0
        Haptics.tap()
    }

    // MARK: Stats

    func value(for spec: StatSpec) -> Double? {
        state?.stat(spec.key)
    }

    func compValue(base: String, entry: CompendiumEntry) -> Double? {
        compStats["\(base)|\(entry.id)"]
    }

    func compInteractionCount(entry: CompendiumEntry) -> Int {
        let bases = compBases(for: entry.category)
        return bases.reduce(0) { total, base in
            total + ((compStats["\(base)|\(entry.id)"] ?? 0) > 0 ? 1 : 0)
        }
    }

    func compEntryLogged(_ entry: CompendiumEntry) -> Bool {
        compInteractionCount(entry: entry) > 0
    }

    func compDone(category: CompendiumCategory) -> Int {
        category.entries.reduce(0) { total, entry in
            total + (compEntryLogged(entry) ? 1 : 0)
        }
    }

    func discoveredCount(for key: String) -> Int? {
        state?.compendium?[key]
    }

    func compBases(for category: String) -> [String] {
        switch category {
        case "animals": ["KILLED", "SKINNED", "TRACKED"]
        case "fish": ["CAUGHT"]
        case "herbs": ["PICK"]
        default: []
        }
    }

    func challengeTotal() -> Int {
        guard let challenges = state?.challenges else { return 0 }
        return Catalogue.challenges.reduce(0) { $0 + (challenges[$1.key]?.rank ?? 0) }
    }

    func challengeMaxTotal() -> Int {
        guard let challenges = state?.challenges else { return 0 }
        return Catalogue.challenges.reduce(0) { $0 + (challenges[$1.key]?.max ?? 0) }
    }

    // MARK: Preferences

    func setAutoConnect(_ enabled: Bool) {
        autoConnect = enabled
        defaults.set(enabled, forKey: "autoConnect")
    }

    func setShowTrail(_ enabled: Bool) {
        showTrail = enabled
        defaults.set(enabled, forKey: "showTrail")
    }

    func setHaptics(_ enabled: Bool) {
        hapticsEnabled = enabled
        defaults.set(enabled, forKey: "haptics")
    }

    func setKeepAwake(_ enabled: Bool) {
        keepAwake = enabled
        defaults.set(enabled, forKey: "keepAwake")
    }

    func setLayer(_ key: String, enabled: Bool) {
        if enabled { layers.insert(key) } else { layers.remove(key) }
        defaults.set(Array(layers).sorted(), forKey: "layerKeys")
    }

    func toggleLayer(_ key: String) {
        setLayer(key, enabled: !layers.contains(key))
        Haptics.tap()
    }

    func setGroup(_ group: String, enabled: Bool) {
        for category in StaticData.categories where category.group == group {
            if enabled { layers.insert(category.key) } else { layers.remove(category.key) }
        }
        if group == "Nearby (live)" {
            for kind in LiveKind.allCases {
                if enabled { layers.insert(kind.key) } else { layers.remove(kind.key) }
            }
        }
        defaults.set(Array(layers).sorted(), forKey: "layerKeys")
        Haptics.tap()
    }

    func resetLayers() {
        layers = StaticData.defaultLayerKeys
        defaults.set(Array(layers).sorted(), forKey: "layerKeys")
        Haptics.tap()
    }

    private func registerRecentHost(_ host: String) {
        var recents = recentHosts.filter { $0 != host }
        recents.insert(host, at: 0)
        recentHosts = Array(recents.prefix(5))
        defaults.set(recentHosts, forKey: "recentHosts")
    }

    private func record(_ message: String) {
        let stamp = Date().formatted(date: .omitted, time: .standard)
        connectionLog.append("[\(stamp)] \(message)")
        if connectionLog.count > 80 {
            connectionLog.removeFirst(connectionLog.count - 80)
        }
        defaults.set(connectionLog, forKey: "connectionLog")
    }

    private func recordError(_ error: Error) {
        let ns = error as NSError
        record("Error \(ns.domain) \(ns.code): \(ns.localizedDescription)")
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError {
            record("Underlying \(underlying.domain) \(underlying.code): \(underlying.localizedDescription)")
        }
    }

    func clearConnectionLog() {
        connectionLog.removeAll()
        defaults.removeObject(forKey: "connectionLog")
    }

    // MARK: Errors

    private static func friendly(_ error: Error, host: String) -> String {
        if let storeError = error as? StoreError {
            return storeError.message(host: host)
        }
        let urlError = error as? URLError
        switch urlError?.code {
        case .some(.appTransportSecurityRequiresSecureConnection):
            return "iOS blocked the WebSocket transport. Update the app (the ATS exception is missing)."
        case .some(.cannotConnectToHost), .some(.networkConnectionLost), .some(.notConnectedToInternet):
            return "Can't reach \(host):\(port). Check that the game is running, the plugin is listening, Tailscale is connected, and the PC firewall allows port \(port)."
        case .some(.timedOut):
            return "\(host) didn't answer. Check the plugin log, Windows Firewall, and your Tailscale connection."
        case .some(.cannotFindHost), .some(.dnsLookupFailed):
            return "Couldn't find \(host). Check the address or the Tailscale machine name."
        default:
            return "Connection lost (\(urlError?.localizedDescription ?? "unknown error")). Retrying \(host):\(port)…"
        }
    }
}

enum StoreError: Error {
    case badHost
    case closed
    case noResponse

    func message(host: String) -> String {
        switch self {
        case .badHost:
            "That address doesn't look right. Enter the gaming PC's LAN or Tailscale address."
        case .closed:
            "The connection to \(host):\(GameStore.port) closed. Retrying…"
        case .noResponse:
            "No answer from \(host):\(GameStore.port). Start Story Mode, then check the plugin, Tailscale, and the PC firewall."
        }
    }
}

/// URLSession delegate that tells us when the WebSocket handshake actually
/// completed, so a TCP hang is not mistaken for "connected but no state".
private final class SocketOpenDelegate: NSObject, URLSessionWebSocketDelegate, @unchecked Sendable {
    var onOpen: (@Sendable () -> Void)?

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        onOpen?()
    }
}
