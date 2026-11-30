import SwiftUI

// MARK: - Remote imagery

struct RemotePhoto: View {
    let urlString: String?
    var height: CGFloat = 240
    var fallbackSymbol: String = "pawprint.fill"
    var fallbackTitle: String? = nil

    var body: some View {
        // A plain scaledToFill image reports its filled width as its layout
        // width. A wide photo therefore stretches the whole sheet past the
        // screen edge. Pin the image (and the stack) to the container.
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0x383025), Theme.ink],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if let urlString, let url = URL(string: urlString) {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: proxy.size.width, height: proxy.size.height)
                        case .failure:
                            fallback
                        case .empty:
                            ProgressView()
                                .tint(Theme.gold)
                        @unknown default:
                            fallback
                        }
                    }
                } else {
                    fallback
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .frame(height: height)
    }

    private var fallback: some View {
        VStack(spacing: 10) {
            Image(systemName: fallbackSymbol)
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(Theme.gold.opacity(0.55))
            if let fallbackTitle {
                Text(fallbackTitle)
                    .font(.display(18, weight: .semibold))
                    .foregroundStyle(Theme.parchmentDim)
            }
        }
    }
}

// MARK: - Guide cards

struct GuideSection<Content: View>: View {
    let title: String
    let symbol: String
    var tint: Color = Theme.gold
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(tint.opacity(0.12)))
                Text(title.uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(Theme.dim)
                Spacer()
            }
            content
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.panelGradient)
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.12), lineWidth: 1)
                }
        }
    }
}

struct GuideInfoRow: View {
    let symbol: String
    let label: String
    let value: String
    var tint: Color = Theme.parchment

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Theme.gold.opacity(0.8))
                .frame(width: 16, height: 16)
            Text(label)
                .font(.label(9, weight: .semibold))
                .foregroundStyle(Theme.dim)
                .frame(width: 68, alignment: .leading)
            Text(value)
                .font(.label(10, weight: .medium))
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct GuideStatCell: View {
    let value: String
    let label: String
    let symbol: String
    var tint: Color = Theme.parchment

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(tint.opacity(0.8))
            Text(value)
                .font(.digits(15, weight: .semibold))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.label(7, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Theme.dim)
        }
        .frame(maxWidth: .infinity)
    }
}

struct IngredientLine: View {
    let ingredient: CraftIngredient
    var tint: Color = Theme.parchmentDim

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(Theme.gold.opacity(0.7))
                .frame(width: 3, height: 3)
                .offset(y: -2)
            Text(ingredient.name)
                .font(.label(11, weight: .medium))
                .foregroundStyle(tint)
            Spacer(minLength: 6)
            Text("×\(ingredient.quantity)")
                .font(.digits(10, weight: .semibold))
                .foregroundStyle(Theme.dim)
        }
    }
}

struct GuideCheckButton: View {
    let done: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(done ? Theme.gold : Theme.parchment.opacity(0.04))
                    .frame(width: 26, height: 26)
                Circle()
                    .strokeBorder(done ? Theme.gold : Theme.parchment.opacity(0.18), lineWidth: 1)
                    .frame(width: 26, height: 26)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(done ? "Mark as not crafted" : "Mark as crafted")
    }
}

struct GuideSearchBar: View {
    @Binding var text: String
    var placeholder: String = "Search"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.dim)
            TextField(placeholder, text: $text)
                .font(.label(12, weight: .medium))
                .foregroundStyle(Theme.parchment)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.dim)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background {
            Capsule()
                .fill(Theme.leather)
                .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 1))
        }
    }
}

struct SourcePill: View {
    let source: String

    var body: some View {
        let (label, tint): (String, Color) = switch source {
        case "trapper": ("Trapper", Theme.copper)
        case "camp": ("Pearson", Theme.sage)
        case "fence": ("Fence", Theme.gold)
        case "recipe": ("Cook", Theme.red)
        default: (source.capitalized, Theme.dim)
        }
        Text(label.uppercased())
            .font(.label(7, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.12)))
    }
}

struct SpeciesPill: View {
    let name: String
    let legendary: Bool
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if legendary {
                    Image(systemName: "star.fill")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(selected ? Theme.ink : Theme.gold)
                }
                Text(name)
                    .font(.label(10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Theme.ink : Theme.parchmentDim)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule().fill(selected ? Theme.gold : Theme.leather))
            .overlay(Capsule().strokeBorder(selected ? Theme.gold : Theme.parchment.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }
}
