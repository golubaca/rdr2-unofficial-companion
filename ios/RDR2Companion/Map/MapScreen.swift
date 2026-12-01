import QuartzCore
import SwiftUI

struct MapScreen: View {
    @Environment(GameStore.self) private var store
    @Environment(TileStore.self) private var tiles

    var onOpenCharacter: () -> Void = {}

    @State private var camera = MapCamera(center: .valentine, zoom: 5.5)
    @State private var mapSize = CGSize.zero
    @State private var follow = true
    @State private var dragBase: MapCamera?
    @State private var pinchBase: MapCamera?
    @State private var lastPinchAt: Date?
    @State private var selection: MapMarker?
    @State private var pendingWaypoint: Task<Void, Never>?
    @State private var lastTapAt: Date?
    @State private var lastTapLocation: CGPoint = .zero
    @State private var didCenterOnPlayer = false
    @State private var sheet: MapSheet? = {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["RDR2_COMPANION_SHEET"] {
            return MapSheet(rawValue: raw)
        }
        #endif
        return nil
    }()
    @State private var toast: ToastData?
    @State private var toastTask: Task<Void, Never>?
    @State private var cameraTask: Task<Void, Never>?
    @State private var overviewRequested = false

    #if DEBUG
    private let debugOverlay = ProcessInfo.processInfo.environment["RDR2_COMPANION_DEBUG"] == "1"
    #else
    private let debugOverlay = false
    #endif

    private let badgeZoom = 4.15

    var body: some View {
        ZStack {
            mapLayer
            selectionLayer
            hudLayer

            if let toast {
                ToastBanner(text: toast.text, symbol: toast.symbol)
                    .padding(.top, 120)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            if debugOverlay {
                DebugOverlay(camera: camera, mapSize: mapSize)
                    .padding(.leading, 14)
                    .padding(.bottom, 210)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .allowsHitTesting(false)
            }
        }
        .background(Theme.inkDeep)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .layers:
                MapLayersSheet()
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.ink)
            case .places:
                MapLibrarySheet(initialTab: .places, camera: camera, onFly: fly, onWaypoint: waypoint)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.ink)
            case .nearby:
                MapLibrarySheet(initialTab: .nearby, camera: camera, onFly: fly, onWaypoint: waypoint)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.ink)
            case .connection:
                SettingsSheet()
                    .presentationDetents([.large])
                    .presentationBackground(Theme.ink)
            case .species:
                AnimalFilterSheet()
                    .presentationDetents([.large])
                    .presentationBackground(Theme.ink)
            case .compendium(let entry):
                CompendiumEntrySheet(entry: entry)
                    .presentationDetents([.large])
                    .presentationBackground(Theme.ink)
            }
        }
        .onDisappear {
            pendingWaypoint?.cancel()
            cameraTask?.cancel()
        }
    }

    // MARK: - Map layer

    private var mapLayer: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let markers = MapMarkerFactory.markers(store: store, camera: camera, size: size)
            let showBadges = camera.zoom >= badgeZoom
            let player = store.player?.point
            let labels = showBadges ? labelMarkers(markers, size: size) : []

            ZStack {
                MapCanvas(
                    camera: camera,
                    size: size,
                    markers: markers,
                    labels: labels,
                    selectedID: selection?.id,
                    showBadges: showBadges
                )
                atmosphere

                Theme.mapFade
                    .allowsHitTesting(false)
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(dragGesture(in: size, markers: markers))
            .simultaneousGesture(magnifyGesture(in: size))
            .onAppear {
                mapSize = size
                camera = camera.clamped(in: size)
                if let player {
                    camera = camera.centered(on: player, zoom: 5.7, in: size)
                    didCenterOnPlayer = true
                }
                requestOverviewSoon()
            }
            .onChange(of: size) { _, newSize in
                mapSize = newSize
                camera = camera.clamped(in: newSize)
            }
            .onChange(of: store.player?.point) { _, point in
                guard let point, size.width > 1 else { return }
                if !didCenterOnPlayer {
                    didCenterOnPlayer = true
                    follow = true
                    camera = camera.centered(on: point, zoom: 5.7, in: size)
                    return
                }
                guard follow else { return }
                let distance = camera.center.distance(to: point)
                if distance > 900 {
                    cameraTask?.cancel()
                    camera = camera.centered(on: point, in: size)
                } else {
                    animateCamera(to: camera.centered(on: point, in: size), duration: 0.28)
                }
            }
            .task(id: TileRequestKey(camera: camera, size: size)) {
                try? await Task.sleep(for: .milliseconds(110))
                guard !Task.isCancelled else { return }
                tiles.request(camera.tileKeys(in: size, overscan: 1))
            }
        }
        .ignoresSafeArea()
    }

    private var atmosphere: some View {
        Group {
            if let hour = store.clock?.hour {
                switch hour {
                case 21...23, 0...4:
                    Color(hex: 0x10243B).opacity(0.30)
                case 18...20:
                    Color(hex: 0x7A3D18).opacity(0.13)
                case 5...7:
                    Color(hex: 0x8A5A3A).opacity(0.10)
                default:
                    Color.clear
                }
            } else {
                Color.clear
            }
        }
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 2), value: store.clock?.hour)
    }

    private var selectionLayer: some View {
        GeometryReader { proxy in
            if let selection {
                let size = proxy.size
                let screen = camera.screenPoint(for: selection.point, in: size)
                let visible = CGRect(origin: .zero, size: size).insetBy(dx: -100, dy: -100).contains(screen)
                ZStack {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { dismissSelection() }
                    if visible {
                        let entry = compendiumEntry(for: selection)
                        let canHide = canHideSpecies(selection)
                        MapSelectionCard(
                            marker: selection,
                            player: store.player?.point,
                            onSetWaypoint: {
                                store.setWaypoint(selection.point, label: selection.title)
                                showToast("Waypoint · \(selection.title)", symbol: "flag.fill")
                                dismissSelection()
                            },
                            onFly: { fly(selection.point, selection.title) },
                            onClose: { dismissSelection() },
                            onInfo: entry.map { entry in
                                {
                                    dismissSelection()
                                    sheet = .compendium(entry)
                                }
                            },
                            onHide: canHide ? {
                                store.hideSpecies(selection.title)
                                showToast("Hidden · \(selection.title)", symbol: "eye.slash.fill")
                                dismissSelection()
                            } : nil
                        )
                        .frame(width: min(320, size.width - 28))
                        .position(calloutPosition(
                            for: screen,
                            in: size,
                            height: entry != nil || canHide ? 228 : 180
                        ))
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.24), value: selection.id)
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - HUD

    private var hudLayer: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 8) {
                    ConnectionPill { sheet = .connection }

                    WorldChip()
                }

                Spacer(minLength: 4)

                VStack(spacing: 9) {
                    MapRoundButton(symbol: "magnifyingglass") { sheet = .places }
                        .accessibilityLabel("Search places")
                    MapRoundButton(symbol: "square.3.layers.3d") { sheet = .layers }
                        .accessibilityLabel("Map layers")
                    MapRoundButton(symbol: "binoculars.fill", badge: store.filteredNearbyCount) {
                        sheet = .nearby
                    }
                    .accessibilityLabel("Nearby animals and loot")
                }
            }

            if !store.streaming, store.hasHost {
                OfflineBanner(status: store.status, detail: store.statusDetail) {
                    sheet = .connection
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            Spacer(minLength: 12)

            VStack(spacing: 8) {
                if store.hasSpeciesFilter {
                    SpeciesFilterChip(
                        summary: store.speciesFilterSummary,
                        loaded: store.filteredSpeciesCount,
                        onOpen: { sheet = .species },
                        onClear: {
                            store.clearSpeciesFilter()
                            showToast("All animals shown", symbol: "pawprint.fill")
                        }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if !store.hiddenSpecies.isEmpty {
                    HiddenSpeciesChip(
                        count: store.hiddenSpecies.count,
                        onOpen: { sheet = .species },
                        onClear: {
                            store.clearHiddenSpecies()
                            showToast("Hidden species shown", symbol: "eye.fill")
                        }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if store.companionWaypoint != nil {
                    WaypointChip(
                        label: store.companionWaypointLabel,
                        distance: store.waypointDistance,
                        bearing: store.waypointBearing,
                        onClear: {
                            store.clearWaypoint()
                            showToast("Waypoint cleared", symbol: "flag.slash")
                        }
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                HStack(alignment: .bottom, spacing: 10) {
                    VitalsStrip(onOpenCharacter: onOpenCharacter)
                    if !follow {
                        MapRoundButton(symbol: "location.fill") {
                            follow = true
                            recenter(in: mapSize)
                        }
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel("Recenter on Arthur")
                    }
                }

                HStack(alignment: .bottom) {
                    MapScaleBar(camera: camera)
                    Spacer()
                    Text("MAP © ROCKSTAR GAMES")
                        .font(.label(7, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.parchment.opacity(0.45))
                        .shadow(color: .black.opacity(0.7), radius: 2)
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.snappy(duration: 0.25), value: follow)
        .animation(.snappy(duration: 0.25), value: store.companionWaypoint)
        .animation(.snappy(duration: 0.25), value: store.streaming)
    }

    // MARK: - Gestures

    private func dragGesture(in size: CGSize, markers: [MapMarker]) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if dragBase == nil {
                    cameraTask?.cancel()
                    dragBase = camera
                    if hypot(value.translation.width, value.translation.height) > 3 {
                        follow = false
                    }
                }
                guard pinchBase == nil, let base = dragBase else { return }
                if hypot(value.translation.width, value.translation.height) > 3 {
                    selection = nil
                }
                camera = base.panned(by: value.translation).clamped(in: size)
            }
            .onEnded { value in
                defer { dragBase = nil }
                let travel = hypot(value.translation.width, value.translation.height)
                let recentPinch = lastPinchAt.map { Date().timeIntervalSince($0) < 0.35 } ?? false
                if travel < 6, !recentPinch {
                    handleTap(at: value.location, in: size, markers: markers)
                    return
                }
                guard pinchBase == nil else { return }
                let predicted = value.predictedEndTranslation
                let extra = CGSize(
                    width: predicted.width - value.translation.width,
                    height: predicted.height - value.translation.height
                )
                let cap: CGFloat = 320
                let damped = CGSize(
                    width: min(max(extra.width, -cap), cap) * 0.55,
                    height: min(max(extra.height, -cap), cap) * 0.55
                )
                let target = camera.panned(by: damped).clamped(in: size)
                animateCamera(to: target, duration: 0.5)
            }
    }

    private func magnifyGesture(in size: CGSize) -> some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.005)
            .onChanged { value in
                if pinchBase == nil {
                    cameraTask?.cancel()
                    pinchBase = camera
                    follow = false
                    selection = nil
                }
                guard let base = pinchBase else { return }
                lastPinchAt = Date()
                let anchor = CGPoint(
                    x: value.startAnchor.x * size.width,
                    y: value.startAnchor.y * size.height
                )
                let zoom = base.zoom + log2(max(0.05, value.magnification))
                camera = base.zoomed(to: zoom, anchor: anchor, in: size)
            }
            .onEnded { _ in
                pinchBase = nil
                lastPinchAt = Date()
            }
    }

    private func handleTap(at location: CGPoint, in size: CGSize, markers: [MapMarker]) {
        pendingWaypoint?.cancel()

        if let player = store.player?.point {
            let playerScreen = camera.screenPoint(for: player, in: size)
            if hypot(playerScreen.x - location.x, playerScreen.y - location.y) <= 30 {
                follow = true
                recenter(in: size)
                lastTapAt = nil
                return
            }
        }

        if let hit = markers
            .map({ ($0, hypot($0.screen.x - location.x, $0.screen.y - location.y)) })
            .filter({ $0.1 <= 23 })
            .min(by: { $0.1 < $1.1 })?
            .0 {
            selection = hit
            lastTapAt = nil
            Haptics.tap()
            return
        }

        if selection != nil {
            dismissSelection()
            lastTapAt = nil
            return
        }

        if let lastTapAt, Date().timeIntervalSince(lastTapAt) < 0.32,
           hypot(location.x - lastTapLocation.x, location.y - lastTapLocation.y) < 38 {
            self.lastTapAt = nil
            follow = false
            let target = camera.zoomed(to: camera.zoom + 1, anchor: location, in: size)
            animateCamera(to: target, duration: 0.3)
            return
        }

        lastTapAt = Date()
        lastTapLocation = location
        Haptics.tap()

        let tappedCamera = camera
        pendingWaypoint = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(280))
            guard !Task.isCancelled else { return }
            let world = tappedCamera.worldPoint(at: location, in: size)
            store.setWaypoint(world, fromMap: false)
            let player = store.player?.point
            let distance = player?.distance(to: world)
            let bearing = player?.bearing(to: world)
            if let distance, let bearing {
                showToast("Waypoint · \(Fmt.distance(distance)) \(Fmt.bearing(bearing))", symbol: "flag.fill")
            } else {
                showToast("Waypoint set", symbol: "flag.fill")
            }
        }
    }

    // MARK: - Actions

    private func select(_ marker: MapMarker) {
        Haptics.tap()
        withAnimation(.snappy(duration: 0.22)) {
            selection = marker
        }
    }

    private func animateCamera(to target: MapCamera, duration: Double) {
        cameraTask?.cancel()
        guard mapSize.width > 1 else {
            camera = target
            return
        }
        let start = camera
        let destination = target.clamped(in: mapSize)
        let startTime = CACurrentMediaTime()
        cameraTask = Task { @MainActor in
            while !Task.isCancelled {
                let elapsed = CACurrentMediaTime() - startTime
                let progress = min(1, max(0, elapsed / duration))
                let eased = 1 - pow(1 - progress, 3)
                camera = MapCamera(
                    center: WorldPoint(
                        x: start.center.x + (destination.center.x - start.center.x) * eased,
                        y: start.center.y + (destination.center.y - start.center.y) * eased
                    ),
                    zoom: start.zoom + (destination.zoom - start.zoom) * eased
                )
                if progress >= 1 { break }
                try? await Task.sleep(for: .milliseconds(16))
            }
            if !Task.isCancelled {
                camera = destination
            }
        }
    }

    private func dismissSelection() {
        withAnimation(.snappy(duration: 0.2)) { selection = nil }
    }

    private func recenter(in size: CGSize) {
        guard size.width > 1 else { return }
        let point = store.player?.point ?? .valentine
        let target = camera.centered(on: point, zoom: max(camera.zoom, 5.5), in: size)
        animateCamera(to: target, duration: 0.4)
        Haptics.tap()
    }

    private func fly(_ point: WorldPoint, _ label: String?) {
        follow = false
        selection = nil
        let target = camera.centered(on: point, zoom: max(camera.zoom, 6.3), in: mapSize)
        animateCamera(to: target, duration: 0.65)
        if let label { showToast("Flying to \(label)", symbol: "location.north.line") }
    }

    private func waypoint(_ point: WorldPoint, _ label: String?) {
        store.setWaypoint(point, label: label)
        showToast(label.map { "Waypoint · \($0)" } ?? "Waypoint set", symbol: "flag.fill")
    }

    private func compendiumEntry(for marker: MapMarker) -> CompendiumEntry? {
        guard let kind = marker.liveKind else { return nil }
        switch kind {
        case .animal, .perfect:
            return GuideData.animalEntry(forLiveName: marker.title)
        case .fish:
            let name = marker.title == "Rainbow Trout" ? "Steelhead Trout" : marker.title
            return StaticData.compendiumEntry(named: name, category: "fish")
        case .plant:
            return StaticData.compendiumEntry(named: marker.title, category: "herbs")
        case .horse, .gold, .money:
            return nil
        }
    }

    private func canHideSpecies(_ marker: MapMarker) -> Bool {
        switch marker.liveKind {
        case .animal, .perfect, .fish, .horse: true
        default: false
        }
    }

    private func showToast(_ text: String, symbol: String) {
        toastTask?.cancel()
        withAnimation(.snappy(duration: 0.24)) {
            toast = ToastData(text: text, symbol: symbol)
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
        }
    }

    private func requestOverviewSoon() {
        guard !overviewRequested else { return }
        overviewRequested = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            tiles.prefetchOverview()
        }
    }

    // MARK: - Geometry helpers

    private func calloutPosition(for screen: CGPoint, in size: CGSize, height: CGFloat) -> CGPoint {
        let width = min(320, size.width - 28)
        let x = min(max(screen.x, 14 + width / 2), size.width - 14 - width / 2)
        var y = screen.y - height / 2 - 28
        if y - height / 2 < 118 {
            y = screen.y + height / 2 + 30
        }
        y = min(max(y, height / 2 + 112), size.height - height / 2 - 130)
        return CGPoint(x: x, y: y)
    }

    private func labelMarkers(_ markers: [MapMarker], size: CGSize) -> [MapLabel] {
        guard camera.zoom >= 5.65 else { return [] }
        let selectedID = selection?.id
        let player = store.player?.point

        let candidates = markers.sorted { first, second in
            if first.id == selectedID { return true }
            if second.id == selectedID { return false }
            let firstPriority = first.isLive ? 1 : 2
            let secondPriority = second.isLive ? 1 : 2
            if firstPriority != secondPriority { return firstPriority < secondPriority }
            let firstDistance = player.map { first.point.distance(to: $0) } ?? .infinity
            let secondDistance = player.map { second.point.distance(to: $0) } ?? .infinity
            return firstDistance < secondDistance
        }

        var occupied: [CGRect] = []
        if let player {
            let screen = camera.screenPoint(for: player, in: size)
            occupied.append(CGRect(x: screen.x - 27, y: screen.y - 27, width: 54, height: 54))
        }
        // Keep labels off neighboring marker icons; in a town this trims the
        // cluster down to the few labels that actually have room.
        for marker in markers {
            occupied.append(CGRect(x: marker.screen.x - 11, y: marker.screen.y - 11, width: 22, height: 22))
        }

        let topLimit: CGFloat = 178
        let bottomLimit = size.height * 0.62
        var result: [MapLabel] = []

        for marker in candidates {
            let text = marker.stars.map { "\(marker.label) \($0)" } ?? marker.label
            let width = min(168, CGFloat(text.count) * 5.0 + 15)
            let height: CGFloat = 18
            let center = CGPoint(x: marker.screen.x, y: marker.screen.y + 23)
            guard center.y > topLimit, center.y < bottomLimit,
                  center.x - width / 2 >= 5,
                  center.x + width / 2 <= size.width - 5 else { continue }

            let rect = CGRect(
                x: center.x - width / 2,
                y: center.y - height / 2,
                width: width,
                height: height
            )
            if occupied.contains(where: { $0.intersects(rect.insetBy(dx: -3, dy: -2)) }) {
                continue
            }
            occupied.append(rect)
            result.append(MapLabel(marker: marker, rect: rect))
            if result.count >= 28 { break }
        }
        return result
    }
}

// MARK: - Supporting models

enum MapSheet: Identifiable {
    case layers, places, nearby, connection, species
    case compendium(CompendiumEntry)

    var id: String {
        switch self {
        case .layers: "layers"
        case .places: "places"
        case .nearby: "nearby"
        case .connection: "connection"
        case .species: "species"
        case .compendium(let entry): "compendium-\(entry.id)"
        }
    }

    init?(rawValue: String) {
        switch rawValue {
        case "layers": self = .layers
        case "places": self = .places
        case "nearby": self = .nearby
        case "connection": self = .connection
        case "species": self = .species
        default: return nil
        }
    }
}

struct ToastData: Equatable {
    let text: String
    let symbol: String
}

private struct TileRequestKey: Equatable {
    let center: WorldPoint
    let zoom: Double
    let width: Double
    let height: Double

    init(camera: MapCamera, size: CGSize) {
        center = camera.center
        zoom = (camera.zoom * 100).rounded() / 100
        width = (size.width * 2).rounded() / 2
        height = (size.height * 2).rounded() / 2
    }
}

// MARK: - HUD pieces

struct ConnectionPill: View {
    @Environment(GameStore.self) private var store
    var action: () -> Void

    private var color: Color {
        switch store.status {
        case .live: Theme.green
        case .connecting, .waiting, .paused: Theme.gold
        case .lost: Theme.red
        case .idle: Theme.dim
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                LiveDot(color: color, pulsing: store.streaming)
                Text(store.status.label)
                    .font(.label(9, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.parchment.opacity(0.92))
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(Theme.dim)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background {
                Capsule()
                    .fill(Theme.ink.opacity(0.82))
                    .overlay(Capsule().strokeBorder(color.opacity(0.28), lineWidth: 1))
            }
            .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Connection: \(store.status.label)")
    }
}

struct LiveDot: View {
    let color: Color
    var pulsing: Bool = false
    @State private var animate = false

    var body: some View {
        ZStack {
            if pulsing {
                Circle()
                    .strokeBorder(color.opacity(0.5), lineWidth: 1)
                    .frame(width: 14, height: 14)
                    .scaleEffect(animate ? 1.5 : 0.5)
                    .opacity(animate ? 0 : 1)
                    .animation(.easeOut(duration: 1.6).repeatForever(autoreverses: false), value: animate)
            }
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
        }
        .frame(width: 14, height: 14)
        .onAppear { animate = pulsing }
        .onChange(of: pulsing) { _, newValue in animate = newValue }
    }
}

struct WorldChip: View {
    @Environment(GameStore.self) private var store

    private var cashValue: String {
        let formatted = Fmt.cash(cents: store.cash)
        return formatted.hasPrefix("$") ? String(formatted.dropFirst()) : formatted
    }

    var body: some View {
        Group {
            if store.state == nil {
                HStack(spacing: 10) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.gold)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.gold.opacity(0.10)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WAITING FOR THE GAME")
                            .font(.label(9, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.parchment)
                        Text("Start Story Mode on the PC")
                            .font(.label(8, weight: .regular))
                            .foregroundStyle(Theme.dim)
                    }
                }
            } else {
                HStack(spacing: 11) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(store.clock.map { Fmt.clock(hour: $0.hour, minute: $0.minute) } ?? "--:--")
                            .font(.digits(25, weight: .semibold))
                            .foregroundStyle(Theme.parchment)
                            .contentTransition(.numericText())
                        Text(store.clock.map(Fmt.gameDate) ?? "—")
                            .font(.label(8.5, weight: .medium))
                            .foregroundStyle(Theme.dim)
                            .lineLimit(1)
                    }

                    Rectangle()
                        .fill(Theme.gold.opacity(0.16))
                        .frame(width: 1, height: 30)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: store.weather?.symbol ?? "cloud.fill")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Theme.gold)
                            Text(store.weather?.displayName ?? "—")
                                .font(.label(9, weight: .semibold))
                                .foregroundStyle(Theme.parchmentDim)
                                .lineLimit(1)
                        }
                        HStack(spacing: 4) {
                            Text("$")
                                .font(.label(9, weight: .bold))
                                .foregroundStyle(Theme.gold)
                            Text(cashValue)
                                .font(.digits(12, weight: .semibold))
                                .foregroundStyle(Theme.parchment)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.ink.opacity(0.84))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.16), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
        }
        .fixedSize(horizontal: true, vertical: false)
        .animation(.snappy(duration: 0.3), value: store.state == nil)
    }
}

struct OfflineBanner: View {
    let status: GameStore.Status
    let detail: String
    var action: () -> Void

    private var tint: Color {
        switch status {
        case .lost, .idle: Theme.red
        case .waiting, .paused: Theme.gold
        case .connecting: Theme.gold
        case .live: Theme.green
        }
    }

    private var title: String {
        switch status {
        case .lost: "CAN'T REACH THE GAME"
        case .idle: "NOT CONNECTED"
        case .waiting, .live: "WAITING FOR THE GAME"
        case .connecting: "CONNECTING"
        case .paused: "PAUSED IN RED DEAD ONLINE"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: status == .connecting ? "antenna.radiowaves.left.and.right" : "wifi.exclamationmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.label(9, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Theme.parchment)
                    Text(detail)
                        .font(.label(9, weight: .regular))
                        .foregroundStyle(Theme.dim)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Text("FIX")
                    .font(.label(9, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(tint)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Theme.ink.opacity(0.9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(tint.opacity(0.28), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

struct ToastBanner: View {
    let text: String
    let symbol: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.gold)
            Text(text)
                .font(.label(11, weight: .semibold))
                .foregroundStyle(Theme.parchment)
                .lineLimit(1)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background {
            Capsule()
                .fill(Theme.ink.opacity(0.94))
                .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.24), lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 14, y: 5)
        }
    }
}

#if DEBUG
private struct DebugOverlay: View {
    @Environment(GameStore.self) private var store
    let camera: MapCamera
    let mapSize: CGSize

    var body: some View {
        let player = store.player?.point
        let screen = player.map { camera.screenPoint(for: $0, in: mapSize) }
        VStack(alignment: .leading, spacing: 2) {
            Text("TRAIL \(store.trailPoints) pts · \(Fmt.distance(store.trailDistanceMeters))")
            Text("CAM z\(String(format: "%.2f", camera.zoom)) · \(Int(mapSize.width))×\(Int(mapSize.height))")
            Text("PLAYER \(player.map(Fmt.position) ?? "—")")
            Text("SCREEN \(screen.map { "\(Int($0.x)), \(Int($0.y))" } ?? "—")")
            Text("CENTER \(Int(mapSize.width / 2)), \(Int(mapSize.height / 2))")
        }
        .font(.system(size: 8, weight: .medium, design: .monospaced))
        .foregroundStyle(Theme.parchment)
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.68)))
    }
}
#endif
