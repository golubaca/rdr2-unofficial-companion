import SwiftUI

struct AnimalFilterSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""

    private struct Species: Identifiable {
        let name: String
        let kind: LiveKind
        var id: String { name }
    }

    private var allSpecies: [Species] {
        var map: [String: LiveKind] = [:]
        for model in StaticData.pedModels.values {
            switch model.kind {
            case .animal, .fish, .horse: map[model.name] = model.kind
            default: break
            }
        }
        return map.map { Species(name: $0.key, kind: $0.value) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var counts: [String: (total: Int, perfect: Int)] {
        var result: [String: (total: Int, perfect: Int)] = [:]
        for item in store.nearby {
            guard item.kind == .animal || item.kind == .perfect || item.kind == .fish || item.kind == .horse else { continue }
            var entry = result[item.name] ?? (0, 0)
            entry.total += 1
            if item.kind == .perfect { entry.perfect += 1 }
            result[item.name] = entry
        }
        return result
    }

    private var hiddenList: [Species] {
        allSpecies
            .filter { store.hiddenSpecies.contains($0.name) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var nearbySpecies: [Species] {
        let counts = counts
        return allSpecies
            .filter { !store.hiddenSpecies.contains($0.name) }
            .filter { counts[$0.name]?.total ?? 0 > 0 }
            .filter { matches($0) }
            .sorted {
                let left = counts[$0.name]?.total ?? 0
                let right = counts[$1.name]?.total ?? 0
                if left != right { return left > right }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
    }

    private var otherSpecies: [Species] {
        let counts = counts
        return allSpecies
            .filter { !store.hiddenSpecies.contains($0.name) }
            .filter { counts[$0.name]?.total ?? 0 == 0 }
            .filter { matches($0) }
    }

    private var filterSummary: String {
        if store.hasSpeciesFilter {
            return "Showing \(store.speciesFilterSummary) only"
        }
        if !store.hiddenSpecies.isEmpty {
            return "\(store.hiddenSpecies.count) species hidden"
        }
        return "All species are shown"
    }

    private func matches(_ species: Species) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return needle.isEmpty || species.name.lowercased().contains(needle)
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    searchField
                    allAnimalsRow
                    if !hiddenList.isEmpty {
                        hiddenSection
                    }
                    if query.isEmpty {
                        section(title: "NEARBY NOW", species: nearbySpecies)
                        section(title: "ALL ANIMALS, FISH & HORSES", species: otherSpecies)
                    } else {
                        section(title: "MATCHES", species: nearbySpecies + otherSpecies)
                    }
                    note
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("HUNTING FILTER")
                    .font(.label(9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.gold)
                Text("Animal filter")
                    .font(.display(26, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                Text(filterSummary)
                    .font(.label(10, weight: .medium))
                    .foregroundStyle(Theme.dim)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.dim)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.parchment.opacity(0.06)))
            }
            .buttonStyle(PressableStyle())
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.dim)
            TextField("Search animals and fish", text: $query)
                .font(.label(12, weight: .medium))
                .foregroundStyle(Theme.parchment)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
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

    private var allAnimalsRow: some View {
        Button {
            store.clearSpeciesFilter()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "pawprint.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                    .frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("All animals, fish & horses")
                        .font(.label(12, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(store.hiddenSpecies.isEmpty ? "No species restriction" : "\(store.hiddenSpecies.count) hidden from the map")
                        .font(.label(8, weight: .medium))
                        .foregroundStyle(store.hiddenSpecies.isEmpty ? Theme.dim : Theme.rust)
                }
                Spacer()
                checkmark(store.speciesFilter.isEmpty)
            }
            .padding(11)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.leather.opacity(0.62))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                store.speciesFilter.isEmpty ? Theme.gold.opacity(0.3) : Theme.parchment.opacity(0.06),
                                lineWidth: 1
                            )
                    }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func section(title: String, species: [Species]) -> some View {
        if !species.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.label(8, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Theme.dim)
                    Spacer()
                    Text("\(species.count)")
                        .font(.digits(8, weight: .medium))
                        .foregroundStyle(Theme.dim.opacity(0.7))
                }
                VStack(spacing: 0) {
                    ForEach(Array(species.enumerated()), id: \.element.id) { index, item in
                        speciesRow(item)
                        if index < species.count - 1 {
                            Divider().overlay(Theme.parchment.opacity(0.045))
                        }
                    }
                }
                .padding(.horizontal, 10)
                .background {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Theme.leather.opacity(0.55))
                        .overlay {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Theme.parchment.opacity(0.06), lineWidth: 1)
                        }
                }
            }
        }
    }

    private var hiddenSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("HIDDEN SPECIES")
                    .font(.label(8, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.rust)
                Spacer()
                Button("Show all") {
                    store.clearHiddenSpecies()
                }
                .font(.label(8, weight: .bold))
                .foregroundStyle(Theme.gold)
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(hiddenList.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 10) {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.rust)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.rust.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name)
                                .font(.label(12, weight: .regular))
                                .foregroundStyle(Theme.parchmentDim)
                            Text("Hidden from the map")
                                .font(.label(8, weight: .medium))
                                .foregroundStyle(Theme.rust.opacity(0.8))
                        }
                        Spacer()
                        Button("Show") {
                            store.unhideSpecies(item.name)
                        }
                        .font(.label(9, weight: .bold))
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.gold.opacity(0.1)))
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 8)

                    if index < hiddenList.count - 1 {
                        Divider().overlay(Theme.parchment.opacity(0.045))
                    }
                }
            }
            .padding(.horizontal, 10)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Theme.leather.opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(Theme.rust.opacity(0.16), lineWidth: 1)
                    }
            }
        }
    }

    private func speciesRow(_ species: Species) -> some View {
        let selected = store.speciesFilter.contains(species.name)
        let count = counts[species.name] ?? (0, 0)
        return Button {
            store.toggleSpecies(species.name)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: speciesSymbol(species.kind))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.tint(species.kind.tint))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Theme.tint(species.kind.tint).opacity(0.12)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(species.name)
                        .font(.label(12, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? Theme.parchment : Theme.parchmentDim)
                    HStack(spacing: 5) {
                        Text(count.total == 0 ? "Not loaded nearby" : "\(count.total) nearby")
                        if count.perfect > 0 {
                            Text("·")
                            Image(systemName: "star.fill")
                                .font(.system(size: 6))
                                .foregroundStyle(Theme.gold)
                            Text("\(count.perfect) perfect")
                        }
                    }
                    .font(.label(8, weight: .medium))
                    .foregroundStyle(Theme.dim)
                }
                Spacer()
                checkmark(selected)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func checkmark(_ on: Bool) -> some View {
        ZStack {
            Circle()
                .fill(on ? Theme.gold : Theme.parchment.opacity(0.05))
                .frame(width: 20, height: 20)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Theme.ink)
            } else {
                Circle()
                    .strokeBorder(Theme.parchment.opacity(0.15), lineWidth: 1)
                    .frame(width: 20, height: 20)
            }
        }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: "star.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(Theme.gold)
                Text("PERFECT ANIMALS")
                    .font(.label(7, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Theme.dim)
            }
            Text("Selecting a species turns on the relevant live layers. Perfect animals keep their own layer: turn off Animals and leave Perfect animals on to see only 3-star animals of the selected species.")
                .font(.label(8.5, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.gold.opacity(0.045))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.1), lineWidth: 1)
                }
        }
    }

    private func speciesSymbol(_ kind: LiveKind) -> String {
        switch kind {
        case .fish: "fish.fill"
        case .horse: "figure.equestrian.sports"
        default: "pawprint.fill"
        }
    }
}
