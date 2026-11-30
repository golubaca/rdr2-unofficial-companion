import SwiftUI

struct AnimalDetailSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(GuideStore.self) private var guide
    @Environment(\.dismiss) private var dismiss

    let group: AnimalGuide
    let entry: CompendiumEntry

    @State private var speciesID: String?

    private var species: AnimalSpecies? {
        if let speciesID, let found = group.species.first(where: { $0.id == speciesID }) {
            return found
        }
        return GuideData.bestSpecies(for: entry.name, in: group) ?? group.primarySpecies
    }

    private var title: String { species?.name ?? group.name }

    private var classSymbol: String {
        switch group.className.lowercased() {
        case "birds": "bird.fill"
        case "reptiles", "amphibians": "pawprint.fill"
        case "other": "ant.fill"
        default: "pawprint.fill"
        }
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    hero
                    if group.species.count > 1 {
                        speciesPicker
                    }
                    liveNotes
                    cleanKillCard
                    habitatCard
                    yieldsCard
                    descriptionCard
                    usesSections
                    credits
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 34)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            if speciesID == nil {
                speciesID = species?.id
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Hero

    private var hero: some View {
        ZStack(alignment: .bottom) {
            RemotePhoto(
                urlString: species?.photo ?? group.photo,
                height: 286,
                fallbackSymbol: classSymbol,
                fallbackTitle: title
            )

            LinearGradient(
                stops: [
                    .init(color: Theme.ink.opacity(0.1), location: 0),
                    .init(color: Theme.ink.opacity(0.35), location: 0.38),
                    .init(color: Theme.ink.opacity(0.96), location: 0.84),
                    .init(color: Theme.ink, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top) {
                    HStack(spacing: 6) {
                        TagPill(text: group.className, tint: Theme.gold, fill: Theme.ink.opacity(0.7))
                        if species?.legendary == true || group.legendary {
                            TagPill(text: "Legendary", tint: Theme.gold, fill: Theme.gold.opacity(0.16))
                        }
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.parchment)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Theme.ink.opacity(0.65)))
                            .overlay(Circle().strokeBorder(Theme.parchment.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(PressableStyle())
                }

                Spacer(minLength: 46)

                Text(group.name.uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.gold)
                Text(title)
                    .font(.display(30, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if let region = species?.region, !region.isEmpty {
                    Text(region)
                        .font(.label(10, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    // MARK: Species

    private var speciesPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 7) {
                ForEach(group.species) { animal in
                    SpeciesPill(
                        name: animal.name,
                        legendary: animal.legendary,
                        selected: animal.id == species?.id
                    ) {
                        speciesID = animal.id
                        Haptics.tap()
                    }
                }
            }
            .padding(.vertical, 1)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Live notes

    private var liveNotes: some View {
        GuideSection(title: "Field Notes", symbol: "scope", tint: Theme.gold) {
            HStack(spacing: 8) {
                GuideStatCell(
                    value: statText("KILLED"),
                    label: "Killed",
                    symbol: "scope",
                    tint: Theme.parchment
                )
                GuideStatCell(
                    value: statText("SKINNED"),
                    label: "Skinned",
                    symbol: "scissors",
                    tint: Theme.parchment
                )
                GuideStatCell(
                    value: statText("TRACKED"),
                    label: "Tracked",
                    symbol: "pawprint.fill",
                    tint: Theme.parchment
                )
                GuideStatCell(
                    value: "\(group.uses.count)",
                    label: "Crafts",
                    symbol: "hammer.fill",
                    tint: Theme.gold
                )
            }

            HStack(spacing: 6) {
                Image(systemName: store.streaming ? "dot.radiowaves.left.and.right" : "wifi.slash")
                    .font(.system(size: 8, weight: .semibold))
                Text(store.streaming ? "Live lifetime tallies from your game" : "Game not streaming; showing last known tallies")
                    .font(.label(8, weight: .medium))
                Spacer()
            }
            .foregroundStyle(Theme.dim.opacity(0.75))
        }
    }

    // MARK: Kill

    private var cleanKillCard: some View {
        GuideSection(title: "Clean Kill Guide", symbol: "scope", tint: Theme.gold) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "target")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                Text(species?.weapon.isEmpty == false ? species!.weapon : "Any clean shot")
                    .font(.display(17, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
            }

            if let cleanKill = species?.cleanKill, !cleanKill.isEmpty {
                Text(cleanKill)
                    .font(.label(10, weight: .regular))
                    .foregroundStyle(Theme.parchmentDim)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let short = species?.shortDescription, !short.isEmpty {
                Text(short)
                    .font(.label(9.5, weight: .regular))
                    .foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Habitat

    private var habitatCard: some View {
        GuideSection(title: "Habitat", symbol: "map.fill", tint: Theme.green) {
            let location = group.location
            if let region = location?.region ?? species?.region, !region.isEmpty {
                GuideInfoRow(symbol: "globe.americas.fill", label: "Region", value: region)
            }
            if let best = location?.best ?? species?.location, !best.isEmpty {
                GuideInfoRow(symbol: "mappin.and.ellipse", label: "Best spot", value: best)
            }
            if let time = location?.time ?? species?.time, !time.isEmpty {
                GuideInfoRow(symbol: "clock.fill", label: "Time", value: time)
            }
            if let habitat = location?.habitat ?? species?.habitat, !habitat.isEmpty {
                GuideInfoRow(symbol: "leaf.fill", label: "Habitat", value: habitat)
            }
            if let bait = location?.bait ?? species?.bait, !bait.isEmpty {
                GuideInfoRow(symbol: "fish.fill", label: "Bait", value: bait)
            }
            if let behaviour = location?.behaviour ?? species?.behaviour, !behaviour.isEmpty {
                GuideInfoRow(symbol: "figure.walk", label: "Behaviour", value: behaviour)
            }
            if let warning = location?.warning ?? species?.warning, !warning.isEmpty {
                GuideInfoRow(symbol: "exclamationmark.triangle.fill", label: "Warning", value: warning, tint: Theme.rust)
            }
            if let note = location?.note, !note.isEmpty {
                Text(note)
                    .font(.label(9.5, weight: .regular))
                    .foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    // MARK: Yields

    private var yieldsCard: some View {
        GuideSection(title: "Quality Yields", symbol: "sparkles", tint: Theme.gold) {
            if let yields = species?.yields, !yields.isEmpty {
                Text(yields)
                    .font(.label(10.5, weight: .medium))
                    .foregroundStyle(Theme.parchmentDim)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !group.yields.isEmpty {
                Text(group.yields)
                    .font(.label(10.5, weight: .medium))
                    .foregroundStyle(Theme.parchmentDim)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !materials.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(materials, id: \.self) { material in
                        HStack(spacing: 4) {
                            Image(systemName: material.localizedCaseInsensitiveContains("legendary") ? "star.fill" : "circle.fill")
                                .font(.system(size: 5))
                                .foregroundStyle(Theme.gold)
                            Text(material)
                                .font(.label(8.5, weight: .semibold))
                        }
                        .foregroundStyle(Theme.parchmentDim)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.parchment.opacity(0.05)))
                    }
                }
            }

            HStack(spacing: 5) {
                Image(systemName: "star.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(Theme.gold)
                Text("Perfect pelts and skins are used by the Trapper and for camp upgrades.")
                    .font(.label(8.5, weight: .regular))
                    .foregroundStyle(Theme.dim)
            }
        }
    }

    // MARK: Description

    private var descriptionCard: some View {
        GuideSection(title: "About", symbol: "text.book.closed.fill", tint: Theme.sage) {
            let text = species?.description.isEmpty == false ? species!.description : group.description
            if text.isEmpty {
                Text("No field description available yet.")
                    .font(.label(10, weight: .regular))
                    .foregroundStyle(Theme.dim)
            } else {
                Text(text)
                    .font(.display(13, weight: .regular))
                    .foregroundStyle(Theme.parchmentDim)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Uses

    @ViewBuilder
    private var usesSections: some View {
        let trapper = group.uses.filter { $0.source == "trapper" }
        let pearson = group.uses.filter { $0.source == "camp" }
        let fence = group.uses.filter { $0.source == "fence" }

        if !trapper.isEmpty {
            usesSection(title: "Trapper Items", symbol: "scissors", tint: Theme.copper, uses: trapper)
        }
        if !pearson.isEmpty {
            usesSection(title: "Pearson Items", symbol: "bag.fill", tint: Theme.sage, uses: pearson)
        }
        if !fence.isEmpty {
            usesSection(title: "Fence Items", symbol: "sparkles", tint: Theme.gold, uses: fence)
        }
    }

    private func usesSection(title: String, symbol: String, tint: Color, uses: [CraftUse]) -> some View {
        GuideSection(title: title, symbol: symbol, tint: tint) {
            VStack(spacing: 0) {
                ForEach(Array(uses.enumerated()), id: \.element.id) { index, use in
                    useRow(use, tint: tint)
                    if index < uses.count - 1 {
                        Divider().overlay(Theme.parchment.opacity(0.05))
                    }
                }
            }
        }
    }

    private func useRow(_ use: CraftUse, tint: Color) -> some View {
        let item = GuideData.craftItem(for: use)
        let done = item.map { guide.isDone($0) } ?? false

        return HStack(alignment: .top, spacing: 9) {
            Image(systemName: use.symbol ?? "hanger")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(Circle().fill(tint.opacity(0.12)))

            VStack(alignment: .leading, spacing: 2) {
                Text(use.item)
                    .font(.label(11, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                    .lineLimit(2)
                if let set = use.set {
                    Text(set)
                        .font(.label(8, weight: .medium))
                        .foregroundStyle(Theme.gold.opacity(0.8))
                } else if let benefit = use.benefit {
                    Text(benefit)
                        .font(.label(8, weight: .medium))
                        .foregroundStyle(Theme.gold.opacity(0.8))
                }
                Text(use.ingredients.map { "\($0.quantity) × \($0.name)" }.joined(separator: " · "))
                    .font(.label(8.5, weight: .regular))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            if let item {
                GuideCheckButton(done: done) { guide.toggle(item) }
            }
        }
        .padding(.vertical, 7)
    }

    // MARK: Data

    private var materials: [String] {
        var seen: [String] = []
        for use in group.uses {
            for ingredient in use.ingredients where !seen.contains(ingredient.name) {
                seen.append(ingredient.name)
            }
        }
        return seen
    }

    private func statText(_ base: String) -> String {
        let ids = group.compendiumIds ?? []
        guard !ids.isEmpty else { return "—" }
        let total = ids.reduce(0.0) { sum, id in
            sum + (store.compStats["\(base)|\(id)"] ?? 0)
        }
        return Fmt.integer(total)
    }

    // MARK: Footer

    private var credits: some View {
        VStack(spacing: 5) {
            GoldRule(width: 110)
            Text("Field ledger · naturalist almanac · photos © Rockstar Games")
                .font(.label(7.5, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6)
    }
}

// MARK: - Tiny flow layout

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
