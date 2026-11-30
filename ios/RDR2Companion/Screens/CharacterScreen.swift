import SwiftUI
import UIKit

struct CharacterScreen: View {
    @Environment(GameStore.self) private var store
    @State private var showSettings = false

    private var player: WorldState.Ped? { store.player }

    var body: some View {
        ZStack {
            ScreenBackdrop(glow: Theme.red, showGrid: false)

            ScrollView {
                VStack(spacing: 16) {
                    header
                    if !store.streaming {
                        waitingNote
                    }
                    conditionCard
                    horseCard
                    worldCard
                    positionCard
                    trailCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .presentationDetents([.large])
                .presentationBackground(Theme.ink)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 13) {
                PlayerSeal(initials: player == nil ? "?" : "AM", dead: player?.dead == true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(store.nearestSettlement.map { "NEAR \($0.uppercased())" } ?? "THE FRONTIER")
                            .font(.label(8, weight: .bold))
                            .tracking(1.8)
                            .foregroundStyle(Theme.gold)
                            .lineLimit(1)
                        StatusChip()
                    }
                    Text("Arthur Morgan")
                        .font(.display(28, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 5) {
                        Text(badgeLine)
                            .font(.label(9, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.dim)
                        if let honor = store.state?.stat("HONOR_CURRENT") {
                            Text("·")
                                .foregroundStyle(Theme.dim.opacity(0.5))
                            Text("HONOR \(Fmt.honor(honor))")
                                .font(.label(9, weight: .bold))
                                .tracking(1)
                                .foregroundStyle(honor >= 0 ? Theme.gold : Theme.red)
                        }
                    }
                }

                Spacer(minLength: 2)

                IconButton(symbol: "gearshape.fill") { showSettings = true }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            GoldRule()
        }
    }

    private var badgeLine: String {
        if player?.dead == true { return "DEAD" }
        if store.state?.wanted == true { return "WANTED" }
        if store.state?.onMission == true { return "ON A MISSION" }
        if store.horse?.riding == true { return "IN THE SADDLE" }
        if store.streaming { return "FREE ROAM" }
        return "WAITING FOR THE GAME"
    }

    private var waitingNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.gold)
            Text(store.statusDetail)
                .font(.label(10, weight: .medium))
                .foregroundStyle(Theme.dim)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.leather.opacity(0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.12), lineWidth: 1)
                }
        }
    }

    // MARK: Condition

    private var conditionCard: some View {
        DetailCard(title: "Condition", trailing: store.state?.wanted == true ? "Wanted" : nil) {
            HStack(alignment: .top, spacing: 8) {
                CoreDial(
                    title: "Health",
                    symbol: "heart.fill",
                    value: player?.health,
                    maxValue: player?.healthMax,
                    core: player?.healthCore,
                    tint: Theme.red,
                    size: 96
                )
                CoreDial(
                    title: "Stamina",
                    symbol: "bolt.fill",
                    value: player?.stamina,
                    maxValue: player?.staminaMax,
                    core: player?.staminaCore,
                    tint: Theme.green,
                    size: 96
                )
                CoreDial(
                    title: "Dead Eye",
                    symbol: "eye.fill",
                    value: player?.deadEye,
                    maxValue: player?.deadEyeMax,
                    core: player?.deadEyeCore,
                    tint: Theme.gold,
                    size: 96
                )
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 5) {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 7))
                Text("OUTER RING — BAR   ·   INNER RING — CORE")
                    .font(.label(7, weight: .semibold))
                    .tracking(0.6)
            }
            .foregroundStyle(Theme.dim.opacity(0.65))
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
        }
    }

    // MARK: Horse

    private var horseCard: some View {
        DetailCard(title: "Horse", trailing: store.horse?.riding == true ? "Riding" : nil) {
            if let horse = store.horse {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            Image(systemName: "figure.equestrian.sports")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.copper)
                            Text(horse.riding == true ? "Your horse" : "Saddle horse")
                                .font(.display(17, weight: .semibold))
                                .foregroundStyle(Theme.parchment)
                        }
                        LedgerRow(
                            label: "Status",
                            value: horse.dead ? "Down" : (horse.riding == true ? "Under saddle" : "Waiting"),
                            tint: horse.dead ? Theme.red : Theme.parchmentDim,
                            symbol: "circle.fill"
                        )
                        if horse.riding != true, let player {
                            LedgerRow(
                                label: "Distance",
                                value: Fmt.distance(horse.point.distance(to: player.point)),
                                symbol: "arrow.left.and.right"
                            )
                            LedgerRow(label: "Position", value: Fmt.position(horse.point), symbol: "mappin.and.ellipse")
                        } else {
                            LedgerRow(
                                label: "Health core",
                                value: "\(Int(horse.healthCore.rounded()))%",
                                symbol: "heart.fill"
                            )
                            LedgerRow(
                                label: "Stamina core",
                                value: "\(Int(horse.staminaCore.rounded()))%",
                                symbol: "bolt.fill"
                            )
                        }
                    }
                    Spacer(minLength: 4)
                    CoreDial(
                        title: "Health",
                        symbol: "heart.fill",
                        value: horse.health,
                        maxValue: horse.healthMax,
                        core: horse.healthCore,
                        tint: Theme.red,
                        size: 76
                    )
                    CoreDial(
                        title: "Stamina",
                        symbol: "bolt.fill",
                        value: horse.stamina,
                        maxValue: horse.staminaMax,
                        core: horse.staminaCore,
                        tint: Theme.green,
                        size: 76
                    )
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "figure.equestrian.sports")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(Theme.copper.opacity(0.7))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No horse")
                            .font(.display(16, weight: .semibold))
                            .foregroundStyle(Theme.parchmentDim)
                        Text("Whistle for your horse or find a mount. Its state appears here.")
                            .font(.label(9, weight: .regular))
                            .foregroundStyle(Theme.dim)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: World

    private var worldCard: some View {
        DetailCard(title: "World") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                InfoTile(
                    label: "Game time",
                    value: store.clock.map { Fmt.clock(hour: $0.hour, minute: $0.minute) } ?? "—",
                    symbol: "clock.fill",
                    detail: store.clock.map(Fmt.gameDate)
                )
                InfoTile(
                    label: "Weather",
                    value: store.weather?.displayName ?? "—",
                    symbol: store.weather?.symbol ?? "cloud.fill",
                    detail: weatherDetail
                )
                InfoTile(
                    label: "Cash",
                    value: Fmt.cash(cents: store.cash),
                    symbol: "dollarsign.circle.fill",
                    tint: Theme.gold
                )
                InfoTile(
                    label: "Bounty",
                    value: bountyText,
                    symbol: "exclamationmark.triangle.fill",
                    tint: store.state?.wanted == true ? Theme.red : Theme.parchmentDim,
                    detail: store.state?.wanted == true ? "Wanted level \(Int(store.player?.wantedLevel ?? 0))" : nil
                )
            }
        }
    }

    private var weatherDetail: String? {
        guard let weather = store.weather else { return nil }
        if weather.isTransitioning {
            return "\(WeatherLookup.display(weather.next).label) \(Int(weather.blend * 100))%"
        }
        return weather.current.isEmpty ? nil : "Steady"
    }

    private var bountyText: String {
        guard let bounty = player?.bounty, bounty > 0 else { return "None" }
        return Fmt.cash(cents: bounty)
    }

    // MARK: Position

    private var positionCard: some View {
        DetailCard(title: "Position", trailing: store.nearestSettlement) {
            VStack(spacing: 0) {
                LedgerRow(
                    label: "Coordinates",
                    value: player.map { Fmt.position($0.point) } ?? "—",
                    symbol: "mappin.and.ellipse"
                )
                Divider().overlay(Theme.parchment.opacity(0.05))
                LedgerRow(
                    label: "Altitude",
                    value: player.map { "\(Int($0.z.rounded())) m" } ?? "—",
                    symbol: "mountain.2.fill"
                )
                Divider().overlay(Theme.parchment.opacity(0.05))
                LedgerRow(
                    label: "Heading",
                    value: player.map { "\(Int($0.heading.rounded()))° \(Fmt.bearing($0.heading))" } ?? "—",
                    symbol: "safari"
                )
                Divider().overlay(Theme.parchment.opacity(0.05))
                LedgerRow(
                    label: "Companion waypoint",
                    value: store.waypointDistance.map { "\(Fmt.distance($0)) \(Fmt.bearing(store.waypointBearing ?? 0))" } ?? "None",
                    tint: store.companionWaypoint == nil ? Theme.dim : Theme.gold,
                    symbol: "flag.fill"
                )
                if store.gameWaypoint != nil {
                    Divider().overlay(Theme.parchment.opacity(0.05))
                    LedgerRow(
                        label: "Game waypoint",
                        value: store.gameWaypointDistance.map(Fmt.distance) ?? "—",
                        tint: Theme.blue,
                        symbol: "diamond.fill"
                    )
                }
            }

            if let player {
                Button {
                    UIPasteboard.general.string = "\(Int(player.x.rounded())), \(Int(player.y.rounded())), \(Int(player.z.rounded()))"
                    Haptics.success()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9, weight: .semibold))
                        Text("COPY COORDINATES")
                            .font(.label(8, weight: .bold))
                            .tracking(0.8)
                    }
                    .foregroundStyle(Theme.gold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.gold.opacity(0.08))
                    }
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 8)
            }
        }
    }

    // MARK: Trail

    private var trailCard: some View {
        DetailCard(title: "Trail") {
            HStack(spacing: 8) {
                InfoTile(
                    label: "Recorded",
                    value: Fmt.distance(store.trailDistanceMeters),
                    symbol: "point.3.connected.trianglepath.dotted",
                    detail: "\(store.trailPoints) points"
                )
                InfoTile(
                    label: "On map",
                    value: store.showTrail ? "Shown" : "Hidden",
                    symbol: store.showTrail ? "eye.fill" : "eye.slash.fill",
                    tint: store.showTrail ? Theme.parchment : Theme.dim
                )
            }

            HStack(spacing: 8) {
                Button {
                    store.setShowTrail(!store.showTrail)
                } label: {
                    Text(store.showTrail ? "HIDE TRAIL" : "SHOW TRAIL")
                        .font(.label(8, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.parchmentDim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Theme.parchment.opacity(0.06))
                        }
                }
                .buttonStyle(PressableStyle())

                Button {
                    store.clearTrail()
                } label: {
                    Text("CLEAR TRAIL")
                        .font(.label(8, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Theme.red.opacity(0.08))
                        }
                }
                .buttonStyle(PressableStyle())
                .disabled(store.trailPoints == 0)
                .opacity(store.trailPoints == 0 ? 0.5 : 1)
            }
            .padding(.top, 8)
        }
    }
}

// MARK: - Pieces

struct DetailCard<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title.uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.dim)
                Spacer()
                if let trailing {
                    Text(trailing.uppercased())
                        .font(.label(8, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(Theme.gold.opacity(0.85))
                }
            }
            content
        }
        .padding(15)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.panelGradient)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.13), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
        }
    }
}

struct PlayerSeal: View {
    let initials: String
    var dead: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.panelGradient)
            Circle()
                .strokeBorder(Theme.gold.opacity(0.5), lineWidth: 1)
            Circle()
                .strokeBorder(Theme.gold.opacity(0.15), lineWidth: 1)
                .padding(6)
            Text(initials)
                .font(.display(20, weight: .semibold))
                .foregroundStyle(dead ? Theme.red : Theme.gold)
            ForEach([0.0, 90.0, 180.0, 270.0], id: \.self) { angle in
                Diamond()
                    .fill(Theme.gold.opacity(0.6))
                    .frame(width: 3, height: 3)
                    .offset(y: -29)
                    .rotationEffect(.degrees(angle))
            }
        }
        .frame(width: 62, height: 62)
        .shadow(color: Theme.gold.opacity(0.12), radius: 10)
    }
}
