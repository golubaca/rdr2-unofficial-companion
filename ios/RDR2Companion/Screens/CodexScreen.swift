import SwiftUI

struct CodexScreen: View {
    @Environment(GameStore.self) private var store

    @State private var categoryKey = "animals"
    @State private var query = ""
    @State private var filter: CodexFilter = .all
    @State private var loggedFirst = false
    @FocusState private var searchFocused: Bool
    @State private var selectedEntry: CompendiumEntry? = {
        #if DEBUG
        if let id = ProcessInfo.processInfo.environment["RDR2_COMPANION_ANIMAL"] {
            return StaticData.compendium.flatMap(\.entries).first { $0.id == id }
        }
        #endif
        return nil
    }()

    private var category: CompendiumCategory? {
        StaticData.compendiumCategory(for: categoryKey)
    }

    private var entries: [CompendiumEntry] {
        category?.entries ?? []
    }

    private var loggedCount: Int {
        entries.reduce(0) { $0 + (store.compEntryLogged($1) ? 1 : 0) }
    }

    private var filtered: [CompendiumEntry] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        var result = entries.filter { entry in
            if !needle.isEmpty, !entry.name.lowercased().contains(needle) { return false }
            switch filter {
            case .all: return true
            case .logged: return store.compEntryLogged(entry)
            case .missing: return !store.compEntryLogged(entry)
            }
        }
        if loggedFirst {
            result.sort {
                let left = store.compEntryLogged($0)
                let right = store.compEntryLogged($1)
                if left != right { return left }
                return $0.name < $1.name
            }
        }
        return result
    }

    var body: some View {
        ZStack {
            ScreenBackdrop(glow: Theme.sage, showGrid: false)

            ScrollView {
                VStack(spacing: 16) {
                    header
                        .simultaneousGesture(dismissSearchKeyboard)
                    summaryCard
                        .simultaneousGesture(dismissSearchKeyboard)
                    listCard
                    footer
                        .simultaneousGesture(dismissSearchKeyboard)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
        .sheet(item: $selectedEntry) { entry in
            detailSheet(for: entry)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("COMPENDIUM")
                        .font(.label(9, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Theme.gold)
                    Text("Animals")
                        .font(.display(30, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Hunt, track and study every species")
                        .font(.label(11, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                StatusChip()
            }
            if store.compendiumScanProgress < 1 {
                scanBar
            }
            GoldRule()
        }
    }

    private var scanBar: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: "text.magnifyingglass")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                Text("READING FIELD NOTES")
                    .font(.label(7, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.dim)
                Spacer()
                Text("\(Int((store.compendiumScanProgress * 100).rounded()))%")
                    .font(.digits(8, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.parchment.opacity(0.07))
                    Capsule()
                        .fill(Theme.gold.opacity(0.75))
                        .frame(width: max(2, proxy.size.width * store.compendiumScanProgress))
                }
            }
            .frame(height: 2)
        }
        .padding(.bottom, 2)
    }

    private var summaryCard: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(StaticData.compendium) { category in
                    CompendiumTile(
                        title: category.title,
                        symbol: symbol(for: category.key),
                        tint: tint(for: category.key),
                        logged: store.compDone(category: category),
                        total: category.entries.count,
                        discovered: store.discoveredCount(for: category.key)
                    )
                    .onTapGesture {
                        withAnimation(.snappy(duration: 0.2)) { categoryKey = category.key }
                    }
                }
            }

            HStack(spacing: 8) {
                BigCountTile(
                    title: "Horses",
                    symbol: "figure.equestrian.sports",
                    tint: Theme.copper,
                    value: store.discoveredCount(for: "horses").map(String.init),
                    detail: "discovered"
                )
                BigCountTile(
                    title: "Gangs",
                    symbol: "theatermasks.fill",
                    tint: Theme.rust,
                    value: store.discoveredCount(for: "gangs").map(String.init),
                    detail: "of 6 discovered"
                )
            }
        }
    }

    private func symbol(for key: String) -> String {
        switch key {
        case "animals": "pawprint.fill"
        case "fish": "fish.fill"
        case "herbs": "leaf.fill"
        default: "book.closed.fill"
        }
    }

    private func tint(for key: String) -> Color {
        switch key {
        case "animals": Theme.sage
        case "fish": Theme.blue
        case "herbs": Theme.green
        default: Theme.gold
        }
    }

    // MARK: List

    private var listCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text((category?.title ?? "Entries").uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.dim)
                Spacer()
                if let discovered = store.discoveredCount(for: categoryKey) {
                    Text("\(discovered) in compendium")
                        .font(.label(8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.gold.opacity(0.85))
                }
            }
            .simultaneousGesture(dismissSearchKeyboard)

            HStack(spacing: 4) {
                ForEach(StaticData.compendium) { category in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            categoryKey = category.key
                            filter = .all
                        }
                    } label: {
                        Text(category.title)
                            .font(.label(10, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(category.key == categoryKey ? Theme.ink : Theme.dim)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background {
                                Capsule().fill(category.key == categoryKey ? Theme.gold : .clear)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Capsule().fill(Theme.ink.opacity(0.45)))
            .simultaneousGesture(dismissSearchKeyboard)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                TextField("Search \(category?.title.lowercased() ?? "entries")", text: $query)
                    .font(.label(12, weight: .medium))
                    .foregroundStyle(Theme.parchment)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .submitLabel(.done)
                    .onSubmit { searchFocused = false }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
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
                    .fill(Theme.ink.opacity(0.45))
                    .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.07), lineWidth: 1))
            }

            HStack(spacing: 6) {
                ForEach(CodexFilter.allCases, id: \.self) { item in
                    Button {
                        filter = item
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.title)
                            Text("\(count(for: item))")
                                .foregroundStyle(item == filter ? Theme.ink.opacity(0.65) : Theme.dim.opacity(0.7))
                        }
                        .font(.label(8.5, weight: .bold))
                        .foregroundStyle(item == filter ? Theme.ink : Theme.parchmentDim)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background {
                            Capsule().fill(item == filter ? Theme.gold : Theme.parchment.opacity(0.05))
                        }
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 2)

                Button {
                    loggedFirst.toggle()
                    Haptics.tap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: loggedFirst ? "arrow.down.circle.fill" : "arrow.down.circle")
                            .font(.system(size: 9))
                        Text("Logged first")
                            .font(.label(8, weight: .bold))
                    }
                    .foregroundStyle(loggedFirst ? Theme.gold : Theme.dim)
                }
                .buttonStyle(.plain)
            }
            .simultaneousGesture(dismissSearchKeyboard)

            if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(Theme.gold.opacity(0.5))
                    Text("No entries match")
                        .font(.display(16, weight: .semibold))
                        .foregroundStyle(Theme.parchmentDim)
                    Text("Try a different search or filter.")
                        .font(.label(9, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 34)
                .simultaneousGesture(dismissSearchKeyboard)
            } else {
                LazyVStack(spacing: 0) {
                    let bases = store.compBases(for: categoryKey)
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, entry in
                        EntryRow(
                            entry: entry,
                            bases: bases,
                            store: store,
                            categoryKey: categoryKey,
                            onTap: { selectedEntry = entry }
                        )
                        if index < filtered.count - 1 {
                            Divider().overlay(Theme.parchment.opacity(0.04))
                        }
                    }
                }
                .simultaneousGesture(dismissSearchKeyboard)
            }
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

    private var dismissSearchKeyboard: some Gesture {
        TapGesture().onEnded { searchFocused = false }
    }

    private func count(for filter: CodexFilter) -> Int {
        switch filter {
        case .all: entries.count
        case .logged: loggedCount
        case .missing: entries.count - loggedCount
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            GoldRule(width: 120)
            Text("“In compendium” comes from the game itself. Entry tallies come from your lifetime stats and refresh as you play.")
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.65))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private func detailSheet(for entry: CompendiumEntry) -> some View {
        Group {
            if entry.category == "animals", let group = GuideData.group(for: entry.id) {
                AnimalDetailSheet(group: group, entry: entry)
            } else if entry.category == "fish", let fish = GuideData.fish(for: entry.id) {
                FishDetailSheet(fish: fish)
            } else if entry.category == "herbs", let plant = GuideData.plant(for: entry.id) {
                PlantDetailSheet(plant: plant)
            } else {
                CompendiumFallbackSheet(entry: entry)
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Theme.ink)
    }
}

enum CodexFilter: CaseIterable {
    case all, logged, missing

    var title: String {
        switch self {
        case .all: "All"
        case .logged: "Logged"
        case .missing: "Missing"
        }
    }
}

// MARK: - Rows & tiles

private struct EntryRow: View {
    let entry: CompendiumEntry
    let bases: [String]
    let store: GameStore
    let categoryKey: String
    var onTap: () -> Void

    private var logged: Bool { store.compEntryLogged(entry) }
    private var interactionCount: Int { store.compInteractionCount(entry: entry) }

    private var detail: String? {
        let parts = bases.compactMap { base -> String? in
            guard let value = store.compValue(base: base, entry: entry), value > 0 else { return nil }
            let verb = Catalogue.compendiumKinds[categoryKey]?.verbs[base] ?? base.lowercased()
            return "\(Int(value.rounded())) \(verb)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(logged ? Theme.gold.opacity(0.12) : Theme.parchment.opacity(0.035))
                    if entry.isLegendary {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(logged ? Theme.gold : Theme.dim.opacity(0.6))
                    } else {
                        Image(systemName: logged ? "checkmark" : "circle.dotted")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(logged ? Theme.gold : Theme.dim.opacity(0.4))
                    }
                }
                .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(entry.name)
                            .font(.label(12.5, weight: logged ? .semibold : .regular))
                            .foregroundStyle(logged ? Theme.parchment : Theme.dim)
                            .lineLimit(1)
                        if entry.isLegendary {
                            Text("LEGENDARY")
                                .font(.label(6.5, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(Theme.gold.opacity(0.85))
                        }
                    }
                    Text(detail ?? "Not yet logged")
                        .font(.label(8.5, weight: .medium))
                        .foregroundStyle(logged ? Theme.dim : Theme.dim.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    ForEach(bases, id: \.self) { base in
                        let value = store.compValue(base: base, entry: entry) ?? 0
                        Diamond()
                            .fill(value > 0 ? Theme.gold : Theme.parchment.opacity(0.10))
                            .frame(width: 6, height: 6)
                    }
                }
                .padding(.trailing, 1)

                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Theme.dim.opacity(0.45))
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .opacity(logged ? 1 : 0.8)
        }
        .buttonStyle(.plain)
    }
}

private struct CompendiumTile: View {
    let title: String
    let symbol: String
    let tint: Color
    let logged: Int
    let total: Int
    let discovered: Int?

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(logged) / Double(total))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                ZStack {
                    Circle().fill(tint.opacity(0.12))
                    Image(systemName: symbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 26, height: 26)
                Spacer()
                ZStack {
                    Circle()
                        .stroke(Theme.parchment.opacity(0.08), lineWidth: 2.5)
                    Circle()
                        .trim(from: 0, to: max(0.001, fraction))
                        .stroke(tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 24, height: 24)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.label(10, weight: .bold))
                    .foregroundStyle(Theme.parchmentDim)
                Text("\(logged) / \(total)")
                    .font(.digits(15, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
            }

            Text(discovered.map { "\($0) discovered" } ?? "—")
                .font(.label(7.5, weight: .medium))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.leather.opacity(0.62))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                }
        }
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

private struct BigCountTile: View {
    let title: String
    let symbol: String
    let tint: Color
    let value: String?
    let detail: String

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(tint.opacity(0.12))
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased())
                    .font(.label(8, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.dim)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(value ?? "—")
                        .font(.digits(18, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(detail)
                        .font(.label(7.5, weight: .medium))
                        .foregroundStyle(Theme.dim.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.leather.opacity(0.62))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                }
        }
    }
}
