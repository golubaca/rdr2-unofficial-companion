import SwiftUI

struct MapMarker: Identifiable, Equatable {
    enum Origin: Equatable {
        case place(category: String, group: String)
        case live(kind: LiveKind)
    }

    let id: String
    let point: WorldPoint
    let screen: CGPoint
    let title: String
    let subtitle: String?
    let symbol: String
    let tint: MapTint
    let origin: Origin
    let dead: Bool
    let quality: Int

    var isLive: Bool {
        if case .live = origin { return true }
        return false
    }

    var liveKind: LiveKind? {
        if case .live(let kind) = origin { return kind }
        return nil
    }

    var showsPeltStars: Bool {
        guard let kind = liveKind else { return false }
        return kind == .animal || kind == .perfect
    }

    var stars: String? {
        guard showsPeltStars, quality >= 0 else { return nil }
        return String(repeating: "★", count: quality + 1) + String(repeating: "☆", count: 2 - quality)
    }

    var label: String {
        title.count > 26 ? String(title.prefix(24)) + "…" : title
    }
}

struct MapLabel: Identifiable {
    let marker: MapMarker
    let rect: CGRect
    var id: String { marker.id }
}

@MainActor
enum MapMarkerFactory {
    static func markers(
        store: GameStore,
        camera: MapCamera,
        size: CGSize,
        includeLive: Bool = true
    ) -> [MapMarker] {
        guard size.width > 1, size.height > 1 else { return [] }
        let cull = CGRect(x: -70, y: -70, width: size.width + 140, height: size.height + 140)
        var markers: [MapMarker] = []

        for category in StaticData.categories where store.isEnabled(category.key) {
            for poi in category.points {
                let screen = camera.screenPoint(for: poi.point, in: size)
                guard cull.contains(screen) else { continue }
                markers.append(
                    MapMarker(
                        id: poi.id,
                        point: poi.point,
                        screen: screen,
                        title: poi.name,
                        subtitle: category.name,
                        symbol: category.symbol,
                        tint: category.tint,
                        origin: .place(category: category.key, group: category.group),
                        dead: false,
                        quality: -1
                    )
                )
            }
        }

        if includeLive {
            let player = store.player?.point
            let riding = store.horse?.riding == true
            var live: [MapMarker] = []
            live.reserveCapacity(store.nearby.count)
            for item in store.nearby
            where store.isEnabled(item.kind.key) && store.isLiveVisible(item) {
                if let player {
                    let distance = item.point.distance(to: player)
                    // The horse you are sitting on is in the ped list at your
                    // own position; do not draw a second horse on top of you.
                    if riding, item.kind == .horse, distance < 30 { continue }
                    if distance < 3 { continue }
                }
                let screen = camera.screenPoint(for: item.point, in: size)
                guard cull.contains(screen) else { continue }
                let quality = item.showsStars ? item.quality : -1
                live.append(
                    MapMarker(
                        id: "live-\(item.id)",
                        point: item.point,
                        screen: screen,
                        title: item.name,
                        subtitle: item.dead ? "Dead" : item.kind.name,
                        symbol: item.kind.symbol,
                        tint: item.kind.tint,
                        origin: .live(kind: item.kind),
                        dead: item.dead,
                        quality: quality
                    )
                )
            }
            if live.count > 180 {
                let player = store.player?.point ?? camera.center
                live.sort { $0.point.distance(to: player) < $1.point.distance(to: player) }
                live = Array(live.prefix(180))
            }
            markers.append(contentsOf: live)
        }
        return markers
    }
}

private extension NearbyItem {
    var showsStars: Bool {
        (kind == .animal || kind == .perfect) && quality >= 0
    }
}

// MARK: - Marker badge

struct MarkerBadge: View {
    let marker: MapMarker
    var selected: Bool = false

    private var diameter: CGFloat { selected ? 32 : 25 }

    var body: some View {
        ZStack {
            if selected {
                Circle()
                    .strokeBorder(Theme.tint(marker.tint).opacity(0.30), lineWidth: 7)
                    .frame(width: diameter + 18, height: diameter + 18)
            }
            Circle()
                .fill(Theme.ink.opacity(marker.dead ? 0.55 : 0.88))
            Circle()
                .strokeBorder(
                    Theme.tint(marker.tint).opacity(selected ? 1 : 0.52),
                    lineWidth: selected ? 2 : 1
                )
            Image(systemName: marker.symbol)
                .font(.system(size: diameter * 0.47, weight: .semibold))
                .foregroundStyle(Theme.tint(marker.tint))
            if marker.liveKind == .perfect {
                Image(systemName: "star.fill")
                    .font(.system(size: 6, weight: .bold))
                    .foregroundStyle(Theme.gold)
                    .padding(3)
                    .background(Circle().fill(Theme.ink))
                    .offset(x: diameter * 0.40, y: -diameter * 0.40)
            }
        }
        .frame(width: diameter, height: diameter)
        .opacity(marker.dead ? 0.5 : 1)
        .shadow(color: .black.opacity(0.5), radius: 5, y: 2)
        .contentShape(Circle())
        .animation(.snappy(duration: 0.2), value: selected)
    }
}

struct MarkerNameLabel: View {
    let marker: MapMarker

    var body: some View {
        HStack(spacing: 3) {
            Text(marker.label)
                .lineLimit(1)
            if let stars = marker.stars {
                Text(stars)
                    .foregroundStyle(Theme.gold)
            }
        }
        .font(.label(9, weight: .semibold))
        .foregroundStyle(Theme.parchment)
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(Capsule().fill(Theme.ink.opacity(0.72)))
        .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 0.5))
        .fixedSize()
        .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
    }
}

// MARK: - Player & pins

struct PlayerArrow: View {
    let heading: Double
    var dead: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.gold.opacity(0.12))
                .frame(width: 46, height: 46)
            Circle()
                .strokeBorder(Theme.gold.opacity(0.35), lineWidth: 1)
                .frame(width: 34, height: 34)
            Image(systemName: "location.north.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(dead ? Theme.dim : Theme.parchment)
                .rotationEffect(.degrees(-heading))
                .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
                .animation(.linear(duration: 0.2), value: heading)
        }
        .shadow(color: .black.opacity(0.4), radius: 6, y: 2)
    }
}

struct HorseDot: View {
    var body: some View {
        ZStack {
            Circle().fill(Theme.ink.opacity(0.9))
            Circle().strokeBorder(Theme.copper.opacity(0.8), lineWidth: 1)
            Image(systemName: "figure.equestrian.sports")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.copper)
        }
        .frame(width: 26, height: 26)
        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
    }
}

struct CompanionPin: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.red)
                .frame(width: 27, height: 27)
            Circle()
                .strokeBorder(Theme.parchment.opacity(0.85), lineWidth: 1.5)
                .frame(width: 27, height: 27)
            Image(systemName: "flag.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.parchment)
        }
        .overlay(alignment: .bottom) {
            Triangle()
                .fill(Theme.red)
                .frame(width: 10, height: 7)
                .offset(y: 5)
        }
        .shadow(color: .black.opacity(0.55), radius: 5, y: 3)
    }
}

struct GameWaypointPin: View {
    var body: some View {
        ZStack {
            Diamond()
                .fill(Theme.blue.opacity(0.92))
                .frame(width: 17, height: 17)
            Diamond()
                .stroke(Theme.parchment.opacity(0.8), lineWidth: 1)
                .frame(width: 17, height: 17)
        }
        .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Marker callout

struct MapSelectionCard: View {
    let marker: MapMarker
    let player: WorldPoint?
    let onSetWaypoint: () -> Void
    let onFly: () -> Void
    let onClose: () -> Void
    var onInfo: (() -> Void)? = nil
    var onHide: (() -> Void)? = nil

    private var distance: Double? {
        guard let player else { return nil }
        return player.distance(to: marker.point)
    }

    private var bearing: Double? {
        guard let player else { return nil }
        return player.bearing(to: marker.point)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 10) {
                MarkerBadge(marker: marker)
                    .frame(width: 38, height: 38)
                    .scaleEffect(1.25)
                VStack(alignment: .leading, spacing: 2) {
                    Text(marker.title)
                        .font(.display(17, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        Text(marker.subtitle ?? "Map")
                            .font(.label(10, weight: .medium))
                            .foregroundStyle(Theme.dim)
                        if marker.dead {
                            TagPill(text: "Dead", tint: Theme.red, fill: Theme.red.opacity(0.12))
                        }
                        if let stars = marker.stars {
                            Text(stars)
                                .font(.label(10, weight: .bold))
                                .foregroundStyle(Theme.gold)
                        }
                    }
                }
                Spacer(minLength: 4)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.dim)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Theme.parchment.opacity(0.06)))
                }
                .buttonStyle(PressableStyle())
            }

            if let distance, let bearing {
                HStack(spacing: 12) {
                    Label(Fmt.distance(distance), systemImage: "arrow.up.right")
                    Label(Fmt.bearing(bearing), systemImage: "safari")
                }
                .font(.label(11, weight: .medium))
                .foregroundStyle(Theme.parchmentDim)
            }

            HStack(spacing: 8) {
                Button(action: onSetWaypoint) {
                    Label("Set waypoint", systemImage: "mappin")
                        .font(.label(11, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Theme.goldGradient))
                }
                .buttonStyle(PressableStyle())

                Button(action: onFly) {
                    Label("Fly here", systemImage: "location.north.line")
                        .font(.label(11, weight: .bold))
                        .foregroundStyle(Theme.parchment)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Theme.parchment.opacity(0.08)))
                        .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
            }

            if onInfo != nil || onHide != nil {
                HStack(spacing: 8) {
                    if let onInfo {
                        accessoryButton(
                            title: "Field guide",
                            symbol: "book.closed.fill",
                            tint: Theme.gold,
                            action: onInfo
                        )
                    }
                    if let onHide {
                        accessoryButton(
                            title: "Hide species",
                            symbol: "eye.slash.fill",
                            tint: Theme.rust,
                            action: onHide
                        )
                    }
                }
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.ink.opacity(0.96))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.22), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.5), radius: 22, y: 10)
        }
    }

    private func accessoryButton(
        title: String,
        symbol: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.label(10.5, weight: .bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Capsule().fill(tint.opacity(0.09)))
                .overlay(Capsule().strokeBorder(tint.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Waypoint chip

// MARK: - Species filter chip

struct HiddenSpeciesChip: View {
    let count: Int
    var onOpen: () -> Void
    var onClear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onOpen) {
                HStack(spacing: 7) {
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.rust)
                    Text("\(count) HIDDEN")
                        .font(.label(9, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.parchment)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(Theme.ink.opacity(0.78)))
                .overlay(Capsule().strokeBorder(Theme.rust.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button("Show all", action: onClear)
                .font(.label(8, weight: .bold))
                .foregroundStyle(Theme.gold)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Capsule().fill(Theme.ink.opacity(0.55)))
                .buttonStyle(.plain)
        }
    }
}

struct SpeciesFilterChip: View {
    let summary: String
    let loaded: Int
    var onOpen: () -> Void
    var onClear: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Button(action: onOpen) {
                HStack(spacing: 9) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.gold)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Theme.gold.opacity(0.14)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ONLY \(summary.uppercased())")
                            .font(.label(9, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Theme.parchment)
                            .lineLimit(1)
                        Text(loaded == 0 ? "None loaded nearby" : "\(loaded) loaded nearby")
                            .font(.label(8, weight: .medium))
                            .foregroundStyle(Theme.dim)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.dim.opacity(0.8))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.dim)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.parchment.opacity(0.06)))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.leading, 9)
        .padding(.trailing, 5)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(Theme.ink.opacity(0.9))
                .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.28), lineWidth: 1))
        }
        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
    }
}

struct WaypointChip: View {
    let label: String?
    let distance: Double?
    let bearing: Double?
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "flag.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.red)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.red.opacity(0.16)))
            VStack(alignment: .leading, spacing: 1) {
                Text(label ?? "Companion waypoint")
                    .font(.label(10, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    if let distance { Text(Fmt.distance(distance)) }
                    if let bearing { Text("· \(Fmt.bearing(bearing))") }
                }
                .font(.label(9, weight: .medium))
                .foregroundStyle(Theme.dim)
            }
            Spacer(minLength: 8)
            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.dim)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.parchment.opacity(0.06)))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.leading, 9)
        .padding(.trailing, 5)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(Theme.ink.opacity(0.88))
                .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.18), lineWidth: 1))
        }
        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
    }
}

// MARK: - Scale bar

struct MapScaleBar: View {
    let camera: MapCamera

    private var scale: (label: String, width: CGFloat) {
        let metersPerPoint = 1 / max(0.0001, camera.pointsPerWorldUnit)
        let options: [Double] = [10, 25, 50, 100, 250, 500, 1000, 2000, 5000, 10_000, 20_000, 50_000]
        let maxWidth: CGFloat = 110
        var picked = options[0]
        for option in options {
            let width = CGFloat(option / metersPerPoint)
            if width <= maxWidth { picked = option } else { break }
        }
        let width = CGFloat(picked / metersPerPoint)
        let label = picked >= 1000 ? "\(Int(picked / 1000)) km" : "\(Int(picked)) m"
        return (label, width)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(scale.label)
                .font(.digits(8, weight: .semibold))
                .foregroundStyle(Theme.parchment.opacity(0.8))
            ZStack(alignment: .bottomLeading) {
                Rectangle()
                    .fill(Theme.parchment.opacity(0.5))
                    .frame(width: scale.width, height: 1)
                HStack {
                    Rectangle().frame(width: 1, height: 4)
                    Spacer()
                    Rectangle().frame(width: 1, height: 4)
                }
                .foregroundStyle(Theme.parchment.opacity(0.5))
                .frame(width: scale.width)
            }
        }
        .shadow(color: .black.opacity(0.8), radius: 2)
    }
}
