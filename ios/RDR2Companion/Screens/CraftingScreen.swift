import SwiftUI

// MARK: - Categories

enum CraftCategory: String, CaseIterable, Identifiable {
    case trapper, fence, pearson, plants, recipes, collection

    var id: String { rawValue }

    var title: String {
        switch self {
        case .trapper: "Trapper"
        case .fence: "Fence"
        case .pearson: "Pearson"
        case .plants: "Plants"
        case .recipes: "Craft / Cook"
        case .collection: "My Collection"
        }
    }

    var subtitle: String {
        switch self {
        case .trapper: "Garment Sets & Equipment"
        case .fence: "Trinkets & Talismans"
        case .pearson: "Camp Upgrades & Satchels"
        case .plants: "Locations, Uses & Effects"
        case .recipes: "Campfire Recipes & Provisions"
        case .collection: "Collected Items"
        }
    }

    var symbol: String {
        switch self {
        case .trapper: "scissors"
        case .fence: "sparkles"
        case .pearson: "bag.fill"
        case .plants: "leaf.fill"
        case .recipes: "flame.fill"
        case .collection: "checkmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .trapper: Theme.copper
        case .fence: Theme.gold
        case .pearson: Theme.sage
        case .plants: Theme.green
        case .recipes: Theme.red
        case .collection: Theme.blue
        }
    }

    var items: [CraftItem] {
        switch self {
        case .trapper: GuideData.crafting.trapper
        case .fence: GuideData.crafting.talismans
        case .pearson: GuideData.crafting.camp
        case .recipes: GuideData.crafting.recipes
        case .plants, .collection: []
        }
    }
}

// MARK: - Landing

struct CraftingScreen: View {
    @Environment(GuideStore.self) private var guide
    @State private var category: CraftCategory? = {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["RDR2_COMPANION_CRAFT"] {
            return CraftCategory(rawValue: raw)
        }
        #endif
        return nil
    }()

    var body: some View {
        ZStack {
            ScreenBackdrop(glow: Theme.copper)

            if let category {
                CraftCategoryView(category: category) {
                    withAnimation(.snappy(duration: 0.25)) { self.category = nil }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                landing
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.25), value: category)
    }

    private var allItems: [CraftItem] { GuideData.crafting.allCraftItems }
    private var doneCount: Int { guide.completedCount(allItems) }

    private var landing: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                progressCard
                VStack(spacing: 9) {
                    ForEach(CraftCategory.allCases) { item in
                        categoryCard(item)
                    }
                }
                credits
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("WORKSHOPS & VENDORS")
                        .font(.label(9, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Theme.gold)
                    Text("Crafting")
                        .font(.display(32, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("What to hunt, what it makes, and what you still need")
                        .font(.label(11, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                StatusChip()
            }
            GoldRule()
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("CRAFTING CHECKLIST")
                    .font(.label(8, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.dim)
                Spacer()
                Text("\(doneCount) / \(allItems.count)")
                    .font(.digits(11, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.parchment.opacity(0.07))
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.brass, Theme.gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(2, proxy.size.width * progress))
                }
            }
            .frame(height: 4)
            Text("Check items off as you craft them. This checklist is saved on this phone; the game does not expose crafting progress.")
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.leather.opacity(0.65))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.14), lineWidth: 1)
                }
        }
    }

    private var progress: Double {
        guard !allItems.isEmpty else { return 0 }
        return Double(doneCount) / Double(allItems.count)
    }

    private func categoryCard(_ item: CraftCategory) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { category = item }
            Haptics.tap()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(item.tint)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(item.tint.opacity(0.12)))
                    .overlay(Circle().strokeBorder(item.tint.opacity(0.18), lineWidth: 1))

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.display(19, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(item.subtitle)
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                    if let detail = categoryDetail(item) {
                        Text(detail)
                            .font(.label(8, weight: .semibold))
                            .foregroundStyle(item.tint.opacity(0.85))
                    }
                }

                Spacer(minLength: 6)

                if item != .plants, item != .collection {
                    Text("\(guide.completedCount(item.items))/\(item.items.count)")
                        .font(.digits(10, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                } else if item == .collection {
                    Text("\(guide.completedItems().count)")
                        .font(.digits(10, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.dim.opacity(0.7))
            }
            .padding(13)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.panelGradient)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                item == .trapper ? Theme.gold.opacity(0.2) : Theme.parchment.opacity(0.06),
                                lineWidth: 1
                            )
                    }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private func categoryDetail(_ item: CraftCategory) -> String? {
        switch item {
        case .trapper: "\(GuideData.crafting.trapperSets.count) garment sets · \(GuideData.crafting.trapper.count) items"
        case .fence: "\(GuideData.crafting.talismans.count) trinkets & talismans"
        case .pearson: "\(GuideData.crafting.camp.count) camp upgrades & satchels"
        case .plants: "\(GuideData.animals.plants.count) herbs"
        case .recipes: "\(GuideData.crafting.recipes.count) recipes"
        case .collection: nil
        }
    }

    private var credits: some View {
        VStack(spacing: 5) {
            GoldRule(width: 110)
            Text("Crafting data: RDR2 Field Ledger (MIT) · item photos are not included")
                .font(.label(7.5, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }
}

// MARK: - Category screen

struct CraftCategoryView: View {
    @Environment(GuideStore.self) private var guide
    @Environment(GameStore.self) private var store

    let category: CraftCategory
    var onBack: () -> Void

    @State private var query = ""
    @State private var showSets = true
    @State private var recipeFilter: String? = nil
    @State private var selectedItem: CraftItem?
    @State private var selectedSet: TrapperSet?
    @State private var selectedPlant: PlantGuide?

    private var recipeCategories: [String] {
        var result: [String] = []
        for item in GuideData.crafting.recipes {
            if let category = item.category, !result.contains(category) { result.append(category) }
        }
        return result.sorted()
    }

    private var filteredItems: [CraftItem] {
        var items: [CraftItem]
        if category == .collection {
            items = guide.completedItems()
        } else {
            items = category.items
        }
        if category == .recipes, let recipeFilter {
            items = items.filter { $0.category == recipeFilter }
        }
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return items }
        let needle = query.lowercased()
        return items.filter { item in
            item.name.lowercased().contains(needle)
                || item.sourceLabel.lowercased().contains(needle)
                || (item.set?.lowercased().contains(needle) ?? false)
                || (item.benefit?.lowercased().contains(needle) ?? false)
                || (item.category?.lowercased().contains(needle) ?? false)
                || item.ingredients.contains { $0.name.lowercased().contains(needle) }
        }
    }

    private var filteredSets: [TrapperSet] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            return GuideData.crafting.trapperSets
        }
        let needle = query.lowercased()
        return GuideData.crafting.trapperSets.filter { set in
            set.name.lowercased().contains(needle)
                || set.itemNames.contains { $0.lowercased().contains(needle) }
        }
    }

    private var filteredPlants: [PlantGuide] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            return GuideData.animals.plants
        }
        let needle = query.lowercased()
        return GuideData.animals.plants.filter {
            $0.name.lowercased().contains(needle)
                || $0.description.lowercased().contains(needle)
                || $0.comment.lowercased().contains(needle)
        }
    }

    var body: some View {
        ZStack {
            ScreenBackdrop(glow: category.tint)

            ScrollView {
                VStack(spacing: 14) {
                    header
                    searchBar
                    if category == .trapper {
                        trapperPicker
                    }
                    if category == .recipes {
                        recipeFilters
                    }
                    content
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $selectedItem) { item in
            CraftItemDetailSheet(item: item)
                .presentationDetents([.large])
                .presentationBackground(Theme.ink)
        }
        .sheet(item: $selectedSet) { set in
            TrapperSetDetailSheet(set: set)
                .presentationDetents([.large])
                .presentationBackground(Theme.ink)
        }
        .sheet(item: $selectedPlant) { plant in
            PlantDetailSheet(plant: plant)
                .presentationDetents([.large])
                .presentationBackground(Theme.ink)
        }
    }

    private var header: some View {
        VStack(spacing: 13) {
            HStack(alignment: .center, spacing: 10) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.parchment)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Theme.leather))
                        .overlay(Circle().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(PressableStyle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.title)
                        .font(.display(26, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(category.subtitle)
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Text(countText)
                    .font(.digits(10, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            GoldRule()
        }
    }

    private var countText: String {
        switch category {
        case .trapper: "\(guide.completedCount(category.items))/\(category.items.count)"
        case .fence, .pearson, .recipes: "\(guide.completedCount(category.items))/\(category.items.count)"
        case .plants: "\(GuideData.animals.plants.count)"
        case .collection: "\(guide.completedItems().count)"
        }
    }

    private var searchBar: some View {
        GuideSearchBar(
            text: $query,
            placeholder: category == .plants ? "Search plants & effects" : "Search \(category.title.lowercased())"
        )
    }

    private var trapperPicker: some View {
        HStack(spacing: 4) {
            pickerButton("Sets", selected: showSets) { withAnimation(.snappy(duration: 0.2)) { showSets = true } }
            pickerButton("Items", selected: !showSets) { withAnimation(.snappy(duration: 0.2)) { showSets = false } }
        }
        .padding(3)
        .background(Capsule().fill(Theme.leather))
    }

    private func pickerButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.label(10, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(selected ? Theme.ink : Theme.dim)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Capsule().fill(selected ? Theme.gold : .clear))
        }
        .buttonStyle(.plain)
    }

    private var recipeFilters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                recipeChip("All", selected: recipeFilter == nil) { recipeFilter = nil }
                ForEach(recipeCategories, id: \.self) { name in
                    recipeChip(name, selected: recipeFilter == name) {
                        recipeFilter = recipeFilter == name ? nil : name
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func recipeChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.label(8.5, weight: .bold))
                .foregroundStyle(selected ? Theme.ink : Theme.parchmentDim)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? Theme.gold : Theme.leather))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var content: some View {
        switch category {
        case .trapper:
            if showSets { setList } else { itemList }
        case .fence, .pearson, .recipes, .collection:
            itemList
        case .plants:
            plantList
        }
    }

    private var setList: some View {
        LazyVStack(spacing: 9) {
            if filteredSets.isEmpty {
                emptyState("No sets match", symbol: "scissors")
            } else {
                ForEach(filteredSets) { set in
                    setRow(set)
                }
            }
        }
    }

    private func setRow(_ set: TrapperSet) -> some View {
        let items = GuideData.items(forSet: set)
        let done = guide.completedCount(items)
        let fraction = items.isEmpty ? 0 : Double(done) / Double(items.count)
        return Button {
            selectedSet = set
            Haptics.tap()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "theatermasks.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.copper)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.copper.opacity(0.12)))
                VStack(alignment: .leading, spacing: 4) {
                    Text(set.name)
                        .font(.display(17, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    HStack(spacing: 6) {
                        Text("\(done) / \(items.count) crafted")
                            .font(.label(8.5, weight: .medium))
                            .foregroundStyle(done == items.count ? Theme.gold : Theme.dim)
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.parchment.opacity(0.08))
                                Capsule().fill(Theme.gold.opacity(0.8))
                                    .frame(width: max(2, proxy.size.width * fraction))
                            }
                        }
                        .frame(width: 74, height: 3)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.dim)
            }
            .padding(13)
            .background {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(Theme.leather.opacity(0.62))
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .strokeBorder(Theme.gold.opacity(0.14), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var itemList: some View {
        LazyVStack(spacing: 9) {
            if filteredItems.isEmpty {
                emptyState(
                    category == .collection ? "Nothing collected yet" : "No items match",
                    symbol: category == .collection ? "checkmark.circle.fill" : "magnifyingglass"
                )
            } else {
                ForEach(filteredItems) { item in
                    itemRow(item)
                }
            }
        }
    }

    private func itemRow(_ item: CraftItem) -> some View {
        let done = guide.isDone(item)
        return HStack(spacing: 10) {
            Button {
                selectedItem = item
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: item.symbolName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(category.tint)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(category.tint.opacity(0.12)))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(item.name)
                                .font(.label(12, weight: done ? .semibold : .medium))
                                .foregroundStyle(done ? Theme.dim : Theme.parchment)
                                .strikethrough(done, color: Theme.dim.opacity(0.6))
                                .lineLimit(1)
                            if let set = item.set {
                                Text(set)
                                    .font(.label(7, weight: .bold))
                                    .foregroundStyle(Theme.gold.opacity(0.85))
                                    .lineLimit(1)
                            }
                        }
                        detailLine(item)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            GuideCheckButton(done: done) {
                guide.toggle(item)
            }
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.leather.opacity(done ? 0.35 : 0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(
                            done ? Theme.gold.opacity(0.18) : Theme.parchment.opacity(0.06),
                            lineWidth: 1
                        )
                }
        }
    }

    @ViewBuilder
    private func detailLine(_ item: CraftItem) -> some View {
        let detail: String = {
            if let benefit = item.benefit, !benefit.isEmpty { return benefit }
            if let category = item.category { return category.capitalized }
            if let set = item.set { return set }
            switch item.source {
            case "camp": return "Camp upgrade"
            case "fence": return "Trinket"
            default: return ""
            }
        }()
        HStack(spacing: 5) {
            SourcePill(source: item.source)
            if !detail.isEmpty {
                Text(detail)
                    .font(.label(8.5, weight: .medium))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 3)
            if let price = item.price {
                Text(price)
                    .font(.digits(9, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
        }
    }

    private var plantList: some View {
        LazyVStack(spacing: 9) {
            if filteredPlants.isEmpty {
                emptyState("No plants match", symbol: "leaf.fill")
            } else {
                ForEach(filteredPlants) { plant in
                    plantRow(plant)
                }
            }
        }
    }

    private func plantRow(_ plant: PlantGuide) -> some View {
        let picked = store.compStats["PICK|\(plant.compendiumId)"] ?? 0
        return Button {
            selectedPlant = plant
            Haptics.tap()
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.green)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.green.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plant.name)
                        .font(.label(12, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    HStack(spacing: 5) {
                        if !plant.latinName.isEmpty {
                            Text(plant.latinName)
                                .italic()
                            Text("·")
                        }
                        Text(picked > 0 ? "\(Fmt.integer(picked)) picked" : "Not picked yet")
                    }
                    .font(.label(8.5, weight: .medium))
                    .foregroundStyle(Theme.dim)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.dim.opacity(0.7))
            }
            .padding(11)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Theme.leather.opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private func emptyState(_ title: String, symbol: String) -> some View {
        VStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Theme.gold.opacity(0.55))
            Text(title)
                .font(.display(18, weight: .semibold))
                .foregroundStyle(Theme.parchmentDim)
            Text(category == .collection
                 ? "Mark items as crafted in Trapper, Pearson, Fence or Craft / Cook and they will appear here."
                 : "Try a different search.")
                .font(.label(9, weight: .regular))
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
    }
}
