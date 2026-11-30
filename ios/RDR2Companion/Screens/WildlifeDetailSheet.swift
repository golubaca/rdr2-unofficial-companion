import SwiftUI

// MARK: - Fish

struct FishDetailSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let fish: FishGuide

    private var caught: String {
        let value = store.compStats["CAUGHT|\(fish.compendiumId)"] ?? 0
        return value > 0 ? Fmt.integer(value) : "—"
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    ZStack(alignment: .bottom) {
                        RemotePhoto(
                            urlString: fish.photo,
                            height: 250,
                            fallbackSymbol: "fish.fill",
                            fallbackTitle: fish.name
                        )
                        LinearGradient(
                            colors: [.clear, Theme.ink.opacity(0.92)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                TagPill(text: "Fish", tint: Theme.blue, fill: Theme.ink.opacity(0.7))
                                Spacer()
                                closeButton
                            }
                            Spacer(minLength: 36)
                            Text("SPECIES")
                                .font(.label(8, weight: .bold))
                                .tracking(1.6)
                                .foregroundStyle(Theme.gold)
                            Text(fish.name)
                                .font(.display(28, weight: .semibold))
                                .foregroundStyle(Theme.parchment)
                        }
                        .padding(16)
                    }
                    .frame(height: 265)
                    .clipped()

                    GuideSection(title: "Field Notes", symbol: "scope", tint: Theme.blue) {
                        HStack(spacing: 8) {
                            GuideStatCell(value: caught, label: "Caught", symbol: "fish.fill", tint: Theme.blue)
                            GuideStatCell(value: store.streaming ? "Live" : "—", label: "Status", symbol: "dot.radiowaves.left.and.right")
                        }
                    }

                    if !fish.description.isEmpty {
                        GuideSection(title: "About", symbol: "text.book.closed.fill", tint: Theme.blue) {
                            Text(fish.description)
                                .font(.display(13, weight: .regular))
                                .foregroundStyle(Theme.parchmentDim)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !fish.shortDescription.isEmpty {
                        GuideSection(title: "How to Catch", symbol: "fish.circle.fill", tint: Theme.gold) {
                            Text(fish.shortDescription)
                                .font(.label(10.5, weight: .medium))
                                .foregroundStyle(Theme.parchmentDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Text("Catch tallies are live from your game. Fish require bait and the right water; this guide is a field reference, not an in-game map overlay.")
                        .font(.label(8.5, weight: .regular))
                        .foregroundStyle(Theme.dim.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDragIndicator(.visible)
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.parchment)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Theme.ink.opacity(0.65)))
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Plants

struct PlantDetailSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let plant: PlantGuide

    private var picked: String {
        let value = store.compStats["PICK|\(plant.compendiumId)"] ?? 0
        return value > 0 ? Fmt.integer(value) : "—"
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    ZStack(alignment: .bottom) {
                        LinearGradient(
                            colors: [Color(hex: 0x2E3A28), Theme.ink],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 92, weight: .light))
                            .foregroundStyle(Theme.green.opacity(0.4))
                            .offset(y: -26)
                        LinearGradient(colors: [.clear, Theme.ink.opacity(0.95)], startPoint: .center, endPoint: .bottom)

                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                TagPill(text: "Plant", tint: Theme.green, fill: Theme.ink.opacity(0.7))
                                Spacer()
                                Button { dismiss() } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(Theme.parchment)
                                        .frame(width: 32, height: 32)
                                        .background(Circle().fill(Theme.ink.opacity(0.65)))
                                }
                                .buttonStyle(PressableStyle())
                            }
                            Spacer(minLength: 60)
                            Text("HERB")
                                .font(.label(8, weight: .bold))
                                .tracking(1.6)
                                .foregroundStyle(Theme.gold)
                            Text(plant.name)
                                .font(.display(27, weight: .semibold))
                                .foregroundStyle(Theme.parchment)
                            if !plant.latinName.isEmpty {
                                Text(plant.latinName)
                                    .font(.display(12, weight: .regular))
                                    .italic()
                                    .foregroundStyle(Theme.dim)
                            }
                        }
                        .padding(16)
                    }
                    .frame(height: 245)
                    .clipped()

                    GuideSection(title: "Field Notes", symbol: "eye.fill", tint: Theme.green) {
                        HStack(spacing: 8) {
                            GuideStatCell(value: picked, label: "Picked", symbol: "leaf.fill", tint: Theme.green)
                            GuideStatCell(value: store.streaming ? "Live" : "—", label: "Status", symbol: "dot.radiowaves.left.and.right")
                        }
                    }

                    if !plant.description.isEmpty {
                        GuideSection(title: "About", symbol: "text.book.closed.fill", tint: Theme.green) {
                            Text(plant.description)
                                .font(.display(13, weight: .regular))
                                .foregroundStyle(Theme.parchmentDim)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !plant.comment.isEmpty {
                        GuideSection(title: "Uses & Effects", symbol: "sparkles", tint: Theme.gold) {
                            Text(plant.comment)
                                .font(.label(10.5, weight: .medium))
                                .foregroundStyle(Theme.parchmentDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Fallback for an entry without a guide

struct CompendiumFallbackSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let entry: CompendiumEntry

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        TagPill(text: entry.category.capitalized, tint: Theme.gold, fill: Theme.leather)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Theme.parchment)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Theme.leather))
                        }
                        .buttonStyle(PressableStyle())
                    }
                    Spacer().frame(height: 20)
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(Theme.gold.opacity(0.5))
                    Text(entry.name)
                        .font(.display(28, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("This entry is in the game's compendium, but the field-ledger guide has no separate habitat page for it.")
                        .font(.label(10, weight: .regular))
                        .foregroundStyle(Theme.dim)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)

                    GuideSection(title: "Your Field Notes", symbol: "pawprint.fill", tint: Theme.gold) {
                        let bases = entry.category == "animals"
                            ? ["KILLED", "SKINNED", "TRACKED"]
                            : entry.category == "fish" ? ["CAUGHT"] : ["PICK"]
                        HStack(spacing: 8) {
                            ForEach(bases, id: \.self) { base in
                                let value = store.compStats["\(base)|\(entry.id)"] ?? 0
                                GuideStatCell(
                                    value: value > 0 ? Fmt.integer(value) : "—",
                                    label: base == "CAUGHT" ? "Caught" : base == "PICK" ? "Picked" : base.capitalized,
                                    symbol: base == "CAUGHT" ? "fish.fill" : base == "PICK" ? "leaf.fill" : "pawprint.fill"
                                )
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .presentationDragIndicator(.visible)
    }
}
