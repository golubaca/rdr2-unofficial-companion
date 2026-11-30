import SwiftUI

// MARK: - Screen chrome

struct ScreenBackdrop: View {
    var glow: Color = Theme.gold
    var showGrid = false

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            LinearGradient(
                stops: [
                    .init(color: glow.opacity(0.10), location: 0),
                    .init(color: Theme.ink.opacity(0), location: 0.35),
                    .init(color: Theme.inkDeep, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if showGrid {
                Canvas { context, size in
                    var path = Path()
                    let step: CGFloat = 34
                    var x: CGFloat = 0
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                        x += step
                    }
                    var y: CGFloat = 0
                    while y < size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        y += step
                    }
                    context.stroke(path, with: .color(Theme.gold.opacity(0.035)), lineWidth: 0.6)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(false)
    }
}

struct ScreenHeader: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(eyebrow.uppercased())
                        .font(.label(9, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Theme.gold)
                    Text(title)
                        .font(.display(30, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    if let subtitle {
                        Text(subtitle)
                            .font(.label(11, weight: .regular))
                            .foregroundStyle(Theme.dim)
                    }
                }
                Spacer()
                if let trailing {
                    trailing
                }
            }
            GoldRule()
                .padding(.top, 3)
        }
    }
}

struct StatusChip: View {
    @Environment(GameStore.self) private var store
    var action: (() -> Void)? = nil

    private var color: Color {
        switch store.status {
        case .live: Theme.green
        case .connecting, .waiting, .paused: Theme.gold
        case .lost: Theme.red
        case .idle: Theme.dim
        }
    }

    var body: some View {
        Group {
            if let action {
                Button(action: action) { chip }
                    .buttonStyle(PressableStyle())
            } else {
                chip
            }
        }
    }

    private var chip: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(store.status.label)
                .font(.label(8, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Theme.parchmentDim)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(Theme.leather)
                .overlay(Capsule().strokeBorder(color.opacity(0.24), lineWidth: 1))
        }
    }
}

struct IconButton: View {
    let symbol: String
    var tint: Color = Theme.parchment
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background {
                    Circle()
                        .fill(Theme.leather)
                        .overlay(Circle().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 1))
                }
        }
        .buttonStyle(PressableStyle())
    }
}

struct InfoTile: View {
    let label: String
    let value: String
    var symbol: String? = nil
    var tint: Color = Theme.parchment
    var detail: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(Theme.gold.opacity(0.85))
                }
                Text(label.uppercased())
                    .font(.label(8, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.dim)
            }
            Text(value)
                .font(.digits(17, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let detail {
                Text(detail)
                    .font(.label(8, weight: .medium))
                    .foregroundStyle(Theme.dim.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.leather.opacity(0.6))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                }
        }
    }
}

// MARK: - Compass emblem

struct CompassEmblem: View {
    var size: CGFloat = 146

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Theme.gold.opacity(0.28), lineWidth: 1)
                .frame(width: size, height: size)
            Circle()
                .strokeBorder(Theme.gold.opacity(0.14), lineWidth: 1)
                .frame(width: size * 0.82, height: size * 0.82)
            Circle()
                .strokeBorder(Theme.gold.opacity(0.22), lineWidth: 0.8)
                .frame(width: size * 0.47, height: size * 0.47)

            ForEach(0..<72, id: \.self) { index in
                Rectangle()
                    .fill(Theme.gold.opacity(index % 9 == 0 ? 0.6 : 0.18))
                    .frame(width: index % 9 == 0 ? 1.2 : 0.6, height: index % 9 == 0 ? 7 : 3.5)
                    .offset(y: -size / 2 + 3)
                    .rotationEffect(.degrees(Double(index) * 5))
            }

            CompassStar()
                .fill(Theme.goldGradient)
                .frame(width: size * 0.46, height: size * 0.46)
                .shadow(color: Theme.gold.opacity(0.35), radius: 10)

            CompassStar()
                .stroke(Theme.ink.opacity(0.45), lineWidth: 0.8)
                .frame(width: size * 0.46, height: size * 0.46)

            Circle()
                .fill(Theme.ink)
                .frame(width: size * 0.075, height: size * 0.075)
                .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 1.5))

            Text("N")
                .font(.display(10, weight: .bold))
                .foregroundStyle(Theme.gold.opacity(0.9))
                .offset(y: -size / 2 + 17)
            Text("S")
                .font(.display(9, weight: .semibold))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .offset(y: size / 2 - 16)
            Text("E")
                .font(.display(9, weight: .semibold))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .offset(x: size / 2 - 16)
            Text("W")
                .font(.display(9, weight: .semibold))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .offset(x: -size / 2 + 16)
        }
        .frame(width: size, height: size)
    }
}

struct CompassStar: Shape {
    var points: Int = 8

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for index in 0..<(points * 2) {
            let isOuter = index % 2 == 0
            let radius = (isOuter ? rect.width / 2 : rect.width / 4.3)
            let angle = (Double(index) / Double(points * 2)) * .pi * 2 - .pi / 2
            let point = CGPoint(
                x: center.x + cos(angle) * radius,
                y: center.y + sin(angle) * radius
            )
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}
