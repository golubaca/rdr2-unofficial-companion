import SwiftUI

// MARK: - Layer filters

struct MapLayersSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showSpeciesFilter = false

    private var groups: [(name: String, categories: [MapCategory])] {
        var seen: [String] = []
        var result: [(String, [MapCategory])] = []
        for category in StaticData.categories {
            if let index = seen.firstIndex(of: category.group) {
                result[index].1.append(category)
            } else {
                seen.append(category.group)
                result.append((category.group, [category]))
            }
        }
        return result
    }

    private var staticCount: Int {
        StaticData.categories.reduce(0) { $0 + $1.points.count }
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                LazyVStack(spacing: 18) {
                    ForEach(groups, id: \.name) { group in
                        groupSection(name: group.name, categories: group.categories)
                    }
                    liveSection
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.ink)
        .sheet(isPresented: $showSpeciesFilter) {
            AnimalFilterSheet()
                .presentationDetents([.large])
                .presentationBackground(Theme.ink)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Map layers")
                        .font(.display(24, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("\(staticCount) places surveyed · live finds refresh each second")
                        .font(.label(10, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Button("Reset") {
                    store.resetLayers()
                }
                .font(.label(10, weight: .bold))
                .foregroundStyle(Theme.gold)
            }
            Rectangle().fill(Theme.gold.opacity(0.16)).frame(height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private func groupSection(name: String, categories: [MapCategory]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name.uppercased())
                    .font(.label(9, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(Theme.dim)
                Spacer()
                Button("All") { store.setGroup(name, enabled: true) }
                Text("·").foregroundStyle(Theme.dim.opacity(0.5))
                Button("None") { store.setGroup(name, enabled: false) }
            }
            .font(.label(9, weight: .bold))
            .foregroundStyle(Theme.gold)
            .buttonStyle(.plain)

            VStack(spacing: 0) {
                ForEach(categories) { category in
                    layerRow(
                        key: category.key,
                        name: category.name,
                        symbol: category.symbol,
                        tint: category.tint,
                        count: category.points.count
                    )
                    if category.id != categories.last?.id {
                        Divider().overlay(Theme.parchment.opacity(0.05))
                    }
                }
            }
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.leather.opacity(0.6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                    }
            }
        }
    }

    private var liveSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NEARBY (LIVE)")
                    .font(.label(9, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(Theme.dim)
                Spacer()
                Button("All") { store.setGroup("Nearby (live)", enabled: true) }
                Text("·").foregroundStyle(Theme.dim.opacity(0.5))
                Button("None") { store.setGroup("Nearby (live)", enabled: false) }
            }
            .font(.label(9, weight: .bold))
            .foregroundStyle(Theme.gold)
            .buttonStyle(.plain)

            Button {
                showSpeciesFilter = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.gold)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.gold.opacity(0.12)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Animal species")
                            .font(.label(12, weight: .semibold))
                            .foregroundStyle(Theme.parchment)
                        Text(store.speciesFilterSummary)
                            .font(.label(8, weight: .medium))
                            .foregroundStyle(store.hasSpeciesFilter ? Theme.gold : Theme.dim)
                            .lineLimit(1)
                    }
                    Spacer()
                    if store.hasSpeciesFilter {
                        Text("\(store.speciesFilter.count)")
                            .font(.digits(9, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.gold))
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.dim)
                }
                .padding(10)
                .contentShape(Rectangle())
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.leather.opacity(0.62))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    store.hasSpeciesFilter ? Theme.gold.opacity(0.28) : Theme.parchment.opacity(0.06),
                                    lineWidth: 1
                                )
                        }
                }
            }
            .buttonStyle(.plain)

            VStack(spacing: 0) {
                ForEach(LiveKind.allCases) { kind in
                    layerRow(
                        key: kind.key,
                        name: kind.name,
                        symbol: kind.symbol,
                        tint: kind.tint,
                        count: store.liveCount(for: kind)
                    )
                    if kind != LiveKind.allCases.last {
                        Divider().overlay(Theme.parchment.opacity(0.05))
                    }
                }
            }
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.leather.opacity(0.6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                    }
            }

            Text("Live layers show what the game has loaded around Arthur — roughly a few hundred metres. Dead animals are faded on the map.")
                .font(.label(9, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.85))
                .padding(.top, 4)
        }
    }

    private func layerRow(key: String, name: String, symbol: String, tint: MapTint, count: Int) -> some View {
        Toggle(isOn: Binding(
            get: { store.isEnabled(key) },
            set: { store.setLayer(key, enabled: $0); Haptics.tap() }
        )) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.tint(tint))
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Theme.tint(tint).opacity(0.12)))
                Text(name)
                    .font(.label(12, weight: .medium))
                    .foregroundStyle(Theme.parchment)
                Spacer(minLength: 6)
                Text("\(count)")
                    .font(.digits(10, weight: .medium))
                    .foregroundStyle(Theme.dim)
            }
            .padding(.vertical, 9)
        }
        .tint(Theme.gold)
    }
}

// MARK: - Places & nearby library

enum MapLibraryTab: String, CaseIterable, Identifiable {
    case places = "Places"
    case nearby = "Nearby"
    var id: String { rawValue }
}

struct MapLibrarySheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let initialTab: MapLibraryTab
    let camera: MapCamera
    var onFly: (WorldPoint, String?) -> Void
    var onWaypoint: (WorldPoint, String?) -> Void

    @State private var tab: MapLibraryTab
    @State private var query = ""
    @State private var placeGroup: String? = nil
    @State private var liveKind: LiveKind? = nil

    init(
        initialTab: MapLibraryTab,
        camera: MapCamera,
        onFly: @escaping (WorldPoint, String?) -> Void,
        onWaypoint: @escaping (WorldPoint, String?) -> Void
    ) {
        self.initialTab = initialTab
        self.camera = camera
        self.onFly = onFly
        self.onWaypoint = onWaypoint
        _tab = State(initialValue: initialTab)
    }

    private var playerPoint: WorldPoint? { store.player?.point }

    private var referencePoint: WorldPoint { playerPoint ?? camera.center }

    private var groups: [String] {
        var seen: [String] = []
        for category in StaticData.categories where !seen.contains(category.group) {
            seen.append(category.group)
        }
        return seen
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchField
            segmented
            if tab == .places {
                placeFilters
            } else {
                nearbyFilters
            }
            Rectangle().fill(Theme.parchment.opacity(0.06)).frame(height: 1)
            if tab == .places {
                placesList
            } else {
                nearbyList
            }
        }
        .background(Theme.ink)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tab == .places ? "Places" : "Nearby")
                    .font(.display(24, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                Text(tab == .places ? "Find a shop, treasure or point of interest" : "What the game has loaded around Arthur")
                    .font(.label(10, weight: .medium))
                    .foregroundStyle(Theme.dim)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.dim)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Theme.parchment.opacity(0.06)))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.dim)
            TextField(tab == .places ? "Search the frontier" : "Search what's nearby", text: $query)
                .font(.label(13, weight: .medium))
                .foregroundStyle(Theme.parchment)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.dim)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            Capsule()
                .fill(Theme.leather)
                .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 1))
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }

    private var segmented: some View {
        HStack(spacing: 4) {
            ForEach(MapLibraryTab.allCases) { item in
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        tab = item
                        query = ""
                    }
                } label: {
                    Text(item.rawValue)
                        .font(.label(11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(tab == item ? Theme.ink : Theme.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            Capsule()
                                .fill(tab == item ? Theme.gold : .clear)
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.leather))
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }

    private var placeFilters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                filterChip("All", selected: placeGroup == nil) { placeGroup = nil }
                ForEach(groups, id: \.self) { group in
                    filterChip(group, selected: placeGroup == group) {
                        placeGroup = placeGroup == group ? nil : group
                    }
                }
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
        .padding(.bottom, 10)
    }

    private var nearbyFilters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                filterChip("All", selected: liveKind == nil) { liveKind = nil }
                ForEach(LiveKind.allCases) { kind in
                    Button {
                        liveKind = liveKind == kind ? nil : kind
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: kind.symbol)
                                .font(.system(size: 8, weight: .semibold))
                            Text(kind.name)
                        }
                        .font(.label(9, weight: .bold))
                        .foregroundStyle(liveKind == kind ? Theme.ink : Theme.parchmentDim)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background {
                            Capsule().fill(liveKind == kind ? Theme.tint(kind.tint) : Theme.leather)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
        .padding(.bottom, 10)
    }

    private func filterChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.label(9, weight: .bold))
                .foregroundStyle(selected ? Theme.ink : Theme.parchmentDim)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background {
                    Capsule().fill(selected ? Theme.gold : Theme.leather)
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: Places

    private var placeResults: [POIResult] {
        var results: [POIResult] = []
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let reference = referencePoint
        for category in StaticData.categories {
            if let placeGroup, category.group != placeGroup { continue }
            for poi in category.points {
                if !needle.isEmpty {
                    let haystack = (poi.name + " " + category.name + " " + category.group).lowercased()
                    if !haystack.contains(needle) { continue }
                }
                results.append(
                    POIResult(
                        poi: poi,
                        category: category,
                        distance: poi.point.distance(to: reference)
                    )
                )
            }
        }
        results.sort { $0.distance < $1.distance }
        return Array(results.prefix(needle.isEmpty ? 60 : 120))
    }

    private var placesList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if query.isEmpty {
                    HStack {
                        Text(placeGroup.map { "NEAREST \($0.uppercased())" } ?? "NEAREST TO ARTHUR")
                            .font(.label(8, weight: .bold))
                            .tracking(1.4)
                            .foregroundStyle(Theme.dim)
                        Spacer()
                        Text("\(placeResults.count) shown")
                            .font(.label(8, weight: .medium))
                            .foregroundStyle(Theme.dim.opacity(0.7))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                }
                if placeResults.isEmpty {
                    emptyState(title: "No places match", message: "Try another name, or clear the filters.", symbol: "magnifyingglass")
                } else {
                    ForEach(placeResults) { result in
                        placeRow(result)
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    private func placeRow(_ result: POIResult) -> some View {
        HStack(spacing: 10) {
            Button {
                onFly(result.poi.point, result.poi.name)
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: result.category.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.tint(result.category.tint))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.tint(result.category.tint).opacity(0.12)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.poi.name)
                            .font(.label(13, weight: .semibold))
                            .foregroundStyle(Theme.parchment)
                            .lineLimit(1)
                        HStack(spacing: 5) {
                            Text(result.category.name)
                            Text("·")
                            Text(Fmt.distance(result.distance))
                        }
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onWaypoint(result.poi.point, result.poi.name)
                dismiss()
            } label: {
                Image(systemName: "mappin")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.gold.opacity(0.1)))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    // MARK: Nearby

    private var nearbyResults: [NearbyResult] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let reference = referencePoint
        return store.nearby
            .filter { item in
                if !store.isLiveVisible(item) { return false }
                if let liveKind, item.kind != liveKind { return false }
                if !needle.isEmpty, !item.name.lowercased().contains(needle) { return false }
                return true
            }
            .map { item in
                NearbyResult(item: item, distance: item.point.distance(to: reference))
            }
            .sorted { $0.distance < $1.distance }
    }

    private var nearbyList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if !store.streaming {
                    HStack(spacing: 7) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 10))
                        Text(store.status == .waiting ? "Waiting for a fresh state from the game" : store.statusDetail)
                            .lineLimit(2)
                        Spacer()
                    }
                    .font(.label(9, weight: .medium))
                    .foregroundStyle(Theme.gold)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                }
                if nearbyResults.isEmpty {
                    emptyState(
                        title: "Nothing close by",
                        message: "The game loads animals, horses and loot as you ride. This list refreshes every second.",
                        symbol: "binoculars"
                    )
                } else {
                    HStack {
                        Text("\(nearbyResults.count) LOADED AROUND YOU")
                            .font(.label(8, weight: .bold))
                            .tracking(1.4)
                            .foregroundStyle(Theme.dim)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                    ForEach(nearbyResults) { result in
                        nearbyRow(result)
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    private func nearbyRow(_ result: NearbyResult) -> some View {
        let item = result.item
        return HStack(spacing: 10) {
            Button {
                onFly(item.point, item.name)
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Theme.tint(item.kind.tint).opacity(0.12))
                        Image(systemName: item.kind.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.tint(item.kind.tint))
                        if item.kind == .perfect {
                            Image(systemName: "star.fill")
                                .font(.system(size: 5, weight: .bold))
                                .foregroundStyle(Theme.gold)
                                .padding(2)
                                .background(Circle().fill(Theme.ink))
                                .offset(x: 10, y: -10)
                        }
                    }
                    .frame(width: 30, height: 30)
                    .opacity(item.dead ? 0.55 : 1)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(item.name)
                                .font(.label(13, weight: .semibold))
                                .foregroundStyle(item.dead ? Theme.dim : Theme.parchment)
                                .lineLimit(1)
                            if item.showsStars {
                                Text(item.stars)
                                    .font(.label(8, weight: .bold))
                                    .foregroundStyle(Theme.gold)
                            }
                            if item.dead {
                                Text("DEAD")
                                    .font(.label(7, weight: .bold))
                                    .foregroundStyle(Theme.red)
                            }
                        }
                        HStack(spacing: 5) {
                            Text(item.kind.name)
                            Text("·")
                            Text(Fmt.distance(result.distance))
                        }
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onWaypoint(item.point, item.name)
                dismiss()
            } label: {
                Image(systemName: "mappin")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.gold.opacity(0.1)))
            }
            .buttonStyle(PressableStyle())
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    // MARK: Shared

    private func emptyState(title: String, message: String, symbol: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Theme.gold.opacity(0.65))
            Text(title)
                .font(.display(19, weight: .semibold))
                .foregroundStyle(Theme.parchment)
            Text(message)
                .font(.label(11, weight: .regular))
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .padding(.top, 55)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }
}

private struct POIResult: Identifiable {
    let poi: POI
    let category: MapCategory
    let distance: Double
    var id: String { poi.id }
}

private struct NearbyResult: Identifiable {
    let item: NearbyItem
    let distance: Double
    var id: String { item.id }
}

private extension NearbyItem {
    var showsStars: Bool { (kind == .animal || kind == .perfect) && quality >= 0 }
    var stars: String {
        guard showsStars else { return "" }
        return String(repeating: "★", count: quality + 1) + String(repeating: "☆", count: 2 - quality)
    }
}
