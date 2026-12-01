import SwiftUI

/// The compendium page for an entry, shared by the Animals tab and the map.
struct CompendiumEntrySheet: View {
    let entry: CompendiumEntry

    var body: some View {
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
}
