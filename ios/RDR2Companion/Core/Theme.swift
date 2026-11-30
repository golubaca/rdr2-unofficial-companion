import SwiftUI
import UIKit

// MARK: - Palette

enum Theme {
    static let ink = Color(hex: 0x14100C)
    static let inkDeep = Color(hex: 0x0D0B08)
    static let leather = Color(hex: 0x1E1812)
    static let leatherRaised = Color(hex: 0x2A2219)
    static let parchment = Color(hex: 0xEADFCF)
    static let parchmentDim = Color(hex: 0xB9AB94)
    static let dim = Color(hex: 0x9C8D78)
    static let line = Color(hex: 0x3A3128)
    static let gold = Color(hex: 0xD4A446)
    static let brass = Color(hex: 0xB98A3C)
    static let red = Color(hex: 0xC0392B)
    static let green = Color(hex: 0x7FA650)
    static let blue = Color(hex: 0x5B8FB9)
    static let copper = Color(hex: 0xBA8A5E)
    static let sage = Color(hex: 0x8FA080)
    static let rust = Color(hex: 0xB06A5A)

    static let goldGradient = LinearGradient(
        colors: [Color(hex: 0xE8C574), gold, Color(hex: 0xA9772A)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let panelGradient = LinearGradient(
        colors: [Color(hex: 0x2C241A), Color(hex: 0x1B1610)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let mapFade = LinearGradient(
        stops: [
            .init(color: ink.opacity(0.68), location: 0),
            .init(color: ink.opacity(0.16), location: 0.22),
            .init(color: .clear, location: 0.42),
            .init(color: .clear, location: 0.58),
            .init(color: ink.opacity(0.30), location: 0.82),
            .init(color: ink.opacity(0.82), location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static func tint(_ tint: MapTint) -> Color {
        switch tint {
        case .gold: gold
        case .copper: copper
        case .sage: sage
        case .rust: rust
        case .green: green
        case .blue: blue
        case .red: red
        case .parchment: parchmentDim
        case .purple: Color(hex: 0x9A7BAE)
        }
    }
}

enum MapTint: String, Sendable {
    case gold, copper, sage, rust, green, blue, red, parchment, purple
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Type

extension Font {
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func label(_ size: CGFloat = 11, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func digits(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
}

// MARK: - Shared surfaces

struct SectionLabel: View {
    let text: String
    var accent: Color = Theme.dim

    var body: some View {
        HStack(spacing: 8) {
            Text(text.uppercased())
                .font(.label(10, weight: .bold))
                .tracking(1.8)
                .foregroundStyle(accent)
            Rectangle()
                .fill(Theme.gold.opacity(0.14))
                .frame(height: 1)
        }
    }
}

struct GoldRule: View {
    var width: CGFloat? = nil

    var body: some View {
        HStack(spacing: 5) {
            Rectangle()
                .fill(LinearGradient(colors: [.clear, Theme.gold.opacity(0.65)], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
            Diamond()
                .fill(Theme.gold.opacity(0.85))
                .frame(width: 5, height: 5)
            Rectangle()
                .fill(LinearGradient(colors: [Theme.gold.opacity(0.65), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
        }
        .frame(width: width)
    }
}

struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

struct LeatherPanel<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.panelGradient)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Theme.gold.opacity(0.22), Theme.gold.opacity(0.05)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
            }
    }
}

struct HairlineCard<Content: View>: View {
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.leather.opacity(0.82))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Theme.parchment.opacity(0.075), lineWidth: 1)
                    }
            }
    }
}

struct TagPill: View {
    let text: String
    var tint: Color = Theme.dim
    var fill: Color = Theme.leather
    var body: some View {
        Text(text.uppercased())
            .font(.label(9, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(fill))
            .overlay(Capsule().strokeBorder(tint.opacity(0.25), lineWidth: 1))
    }
}

// MARK: - Buttons

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

struct MapRoundButton: View {
    let symbol: String
    var active: Bool = false
    var badge: Int? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Theme.ink : Theme.parchment)
                .frame(width: 42, height: 42)
                .background {
                    Circle()
                        .fill(active ? Theme.gold : Theme.ink.opacity(0.78))
                    Circle()
                        .strokeBorder(active ? Theme.gold.opacity(0.9) : Theme.gold.opacity(0.18), lineWidth: 1)
                }
                .overlay(alignment: .topTrailing) {
                    if let badge, badge > 0 {
                        Text("\(min(badge, 99))")
                            .font(.digits(9, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Capsule().fill(Theme.gold))
                            .offset(x: 4, y: -3)
                    }
                }
                .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
        }
        .buttonStyle(PressableStyle())
    }
}

struct GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.label(13, weight: .bold))
            .tracking(1)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background {
                Capsule().fill(Theme.goldGradient)
                    .shadow(color: Theme.gold.opacity(configuration.isPressed ? 0.1 : 0.3), radius: 12, y: 4)
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - Haptics

@MainActor
enum Haptics {
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true
    }

    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func pin() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
