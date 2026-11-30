import Foundation
import Observation

/// The user's own crafting checklist. It is intentionally separate from the
/// plugin: the game does not expose crafting progress through ScriptHook.
@MainActor
@Observable
final class GuideStore {
    private(set) var completed: Set<String>

    init() {
        completed = Set(UserDefaults.standard.stringArray(forKey: "guideCompleted") ?? [])
    }

    func isDone(_ item: CraftItem) -> Bool {
        completed.contains(item.id)
    }

    func isDone(_ id: String) -> Bool {
        completed.contains(id)
    }

    func toggle(_ item: CraftItem) {
        if completed.contains(item.id) {
            completed.remove(item.id)
        } else {
            completed.insert(item.id)
        }
        persist()
        Haptics.tap()
    }

    func setDone(_ id: String, _ done: Bool) {
        if done { completed.insert(id) } else { completed.remove(id) }
        persist()
    }

    func completedCount(_ items: [CraftItem]) -> Int {
        items.reduce(0) { $0 + (completed.contains($1.id) ? 1 : 0) }
    }

    func progress(_ items: [CraftItem]) -> Double {
        guard !items.isEmpty else { return 0 }
        return Double(completedCount(items)) / Double(items.count)
    }

    func completedItems() -> [CraftItem] {
        let order: [String: Int] = ["trapper": 0, "camp": 1, "fence": 2, "recipe": 3]
        return GuideData.crafting.allCraftItems
            .filter { completed.contains($0.id) }
            .sorted {
                let left = order[$0.source] ?? 9
                let right = order[$1.source] ?? 9
                if left != right { return left < right }
                return $0.name < $1.name
            }
    }

    func clear() {
        completed.removeAll()
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(Array(completed).sorted(), forKey: "guideCompleted")
    }
}
