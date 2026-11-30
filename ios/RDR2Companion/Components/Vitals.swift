import SwiftUI

// MARK: - Compact map HUD strip

struct VitalsStrip: View {
    @Environment(GameStore.self) private var store
    var onOpenCharacter: () -> Void

    var body: some View {
        Button(action: onOpenCharacter) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(Theme.gold)
                    Text(store.player == nil ? "PLAYER" : "ARTHUR")
                        .font(.label(9, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(Theme.parchment)
                    if store.state?.onMission == true {
                        TagPill(text: "Mission", tint: Theme.gold, fill: Theme.gold.opacity(0.1))
                    }
                    if store.state?.wanted == true {
                        TagPill(text: "Wanted", tint: Theme.red, fill: Theme.red.opacity(0.12))
                    }
                    if store.player?.dead == true {
                        TagPill(text: "Down", tint: Theme.red, fill: Theme.red.opacity(0.12))
                    }
                    Spacer(minLength: 4)
                    if store.horse?.riding == true {
                        Image(systemName: "figure.equestrian.sports")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Theme.copper)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.dim)
                }

                HStack(spacing: 13) {
                    VitalMini(
                        title: "Health",
                        symbol: "heart.fill",
                        value: store.player?.health,
                        maximum: store.player?.healthMax,
                        core: store.player?.healthCore,
                        tint: Theme.red
                    )
                    VitalMini(
                        title: "Stamina",
                        symbol: "bolt.fill",
                        value: store.player?.stamina,
                        maximum: store.player?.staminaMax,
                        core: store.player?.staminaCore,
                        tint: Theme.green
                    )
                    VitalMini(
                        title: "Dead Eye",
                        symbol: "eye.fill",
                        value: store.player?.deadEye,
                        maximum: store.player?.deadEyeMax,
                        core: store.player?.deadEyeCore,
                        tint: Theme.gold
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(Theme.ink.opacity(0.9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .strokeBorder(Theme.gold.opacity(0.16), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Open Arthur")
    }
}

struct VitalMini: View {
    let title: String
    let symbol: String
    let value: Double?
    let maximum: Double?
    let core: Double?
    let tint: Color

    private var fraction: Double {
        guard let value, let maximum else { return 0 }
        return Fmt.percent(value, of: maximum)
    }

    private var coreFraction: Double {
        guard let core else { return 0 }
        return min(1, max(0, core / 100))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(tint)
                Text(title.uppercased())
                    .font(.label(7, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(Theme.dim)
                Spacer(minLength: 2)
                Text(value.map { "\(Int($0.rounded()))" } ?? "—")
                    .font(.digits(9, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                    .contentTransition(.numericText())
            }
            VStack(spacing: 2) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.parchment.opacity(0.10))
                        Capsule()
                            .fill(tint)
                            .frame(width: max(0, proxy.size.width * fraction))
                    }
                }
                .frame(height: 4)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.parchment.opacity(0.06))
                        Capsule()
                            .fill(tint.opacity(0.55))
                            .frame(width: max(0, proxy.size.width * coreFraction))
                    }
                }
                .frame(height: 2)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.smooth(duration: 0.4), value: fraction)
    }
}

// MARK: - Large core dial

struct CoreDial: View {
    let title: String
    let symbol: String
    let value: Double?
    let maxValue: Double?
    let core: Double?
    let tint: Color
    var size: CGFloat = 104

    private var fraction: Double {
        guard let value, let maxValue else { return 0 }
        return Fmt.percent(value, of: maxValue)
    }

    private var coreFraction: Double {
        guard let core else { return 0 }
        return min(1, max(0, core / 100))
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Theme.parchment.opacity(0.07), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: max(0.001, fraction))
                    .stroke(
                        AngularGradient(
                            colors: [tint.opacity(0.55), tint, tint.opacity(0.85)],
                            center: .center,
                            startAngle: .degrees(-90),
                            endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.35), radius: 5)
                    .animation(.smooth(duration: 0.55), value: fraction)

                Circle()
                    .stroke(Theme.parchment.opacity(0.06), lineWidth: 2)
                    .padding(9)
                Circle()
                    .trim(from: 0, to: max(0.001, coreFraction))
                    .stroke(tint.opacity(0.8), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(9)
                    .animation(.smooth(duration: 0.55), value: coreFraction)

                VStack(spacing: 0) {
                    Image(systemName: symbol)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(tint.opacity(0.85))
                    Text(value.map { "\(Int($0.rounded()))" } ?? "—")
                        .font(.digits(size * 0.23, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(maxValue.map { "of \(Int($0.rounded()))" } ?? "offline")
                        .font(.label(7, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
            }
            .frame(width: size, height: size)

            VStack(spacing: 1) {
                Text(title.uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Theme.parchmentDim)
                Text("CORE \(core.map { "\(Int($0.rounded()))" } ?? "—")")
                    .font(.label(7, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(tint.opacity(0.75))
            }
        }
    }
}

// MARK: - Ledger row

struct LedgerRow: View {
    let label: String
    let value: String
    var tint: Color = Theme.parchment
    var symbol: String? = nil
    var leader: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.gold.opacity(0.8))
                    .frame(width: 16)
            }
            Text(label)
                .font(.label(12, weight: .medium))
                .foregroundStyle(Theme.dim)
            if leader {
                DashedLine()
                    .stroke(Theme.dim.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [1.5, 3]))
                    .frame(height: 1)
                    .padding(.horizontal, 2)
            } else {
                Spacer(minLength: 10)
            }
            Text(value)
                .font(.digits(12, weight: .semibold))
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 5)
    }
}

struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

struct ChallengeBar: View {
    let name: String
    let symbol: String
    let rank: Int
    let maxRank: Int

    private var fraction: Double {
        guard maxRank > 0 else { return 0 }
        return min(1, Double(rank) / Double(maxRank))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                    .frame(width: 14)
                Text(name)
                    .font(.label(11, weight: .semibold))
                    .foregroundStyle(Theme.parchmentDim)
                Spacer()
                Text("\(rank) / \(maxRank)")
                    .font(.digits(10, weight: .semibold))
                    .foregroundStyle(rank >= maxRank ? Theme.gold : Theme.dim)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.parchment.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.brass, Theme.gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(2, proxy.size.width * fraction))
                }
            }
            .frame(height: 4)
        }
        .padding(.vertical, 4)
    }
}
