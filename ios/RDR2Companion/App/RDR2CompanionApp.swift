import SwiftUI
import UIKit

@main
struct RDR2CompanionApp: App {
    @State private var store = GameStore()
    @State private var tiles = TileStore()
    @State private var guide = GuideStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(tiles)
                .environment(guide)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
                .onAppear { updateIdleTimer() }
                .onChange(of: scenePhase) { _, phase in
                    updateIdleTimer()
                    if phase == .active {
                        store.appBecameActive()
                    }
                }
                .onChange(of: store.keepAwake) { _, _ in
                    updateIdleTimer()
                }
        }
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = store.keepAwake && scenePhase == .active
    }
}

struct RootView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        Group {
            if store.hasHost {
                MainTabs()
                    .transition(.opacity)
            } else {
                ConnectView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.hasHost)
        .task { store.start() }
    }
}

enum AppTab: String, Hashable {
    case map, character, journal, codex, crafting
}

struct MainTabs: View {
    @State private var tab: AppTab

    init() {
        #if DEBUG
        let debugTab = ProcessInfo.processInfo.environment["RDR2_COMPANION_TAB"]
        _tab = State(initialValue: debugTab.flatMap(AppTab.init(rawValue:)) ?? .map)
        #else
        _tab = State(initialValue: .map)
        #endif
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Map", systemImage: "map.fill", value: AppTab.map) {
                MapScreen(onOpenCharacter: { tab = .character })
            }
            Tab("Arthur", systemImage: "person.fill", value: AppTab.character) {
                CharacterScreen()
            }
            Tab("Journal", systemImage: "book.closed.fill", value: AppTab.journal) {
                JournalScreen()
            }
            Tab("Animals", systemImage: "pawprint.fill", value: AppTab.codex) {
                CodexScreen()
            }
            Tab("Crafting", systemImage: "hammer.fill", value: AppTab.crafting) {
                CraftingScreen()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(Theme.gold)
    }
}
