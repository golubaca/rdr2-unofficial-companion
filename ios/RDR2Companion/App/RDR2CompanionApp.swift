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
                .task { await DataFiles.shared.update() }
                .onChange(of: scenePhase) { _, phase in
                    updateIdleTimer()
                    if phase == .active {
                        store.appBecameActive()
                        Task { await DataFiles.shared.update() }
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
        // tabItem/tag instead of Tab(...), which needs iOS 18.
        TabView(selection: $tab) {
            MapScreen(onOpenCharacter: { tab = .character })
                .tabItem { Label("Map", systemImage: "map.fill") }
                .tag(AppTab.map)
            CharacterScreen()
                .tabItem { Label("Arthur", systemImage: "person.fill") }
                .tag(AppTab.character)
            JournalScreen()
                .tabItem { Label("Journal", systemImage: "book.closed.fill") }
                .tag(AppTab.journal)
            CodexScreen()
                .tabItem { Label("Animals", systemImage: "pawprint.fill") }
                .tag(AppTab.codex)
            CraftingScreen()
                .tabItem { Label("Crafting", systemImage: "hammer.fill") }
                .tag(AppTab.crafting)
        }
        .minimizesTabBarOnScroll()
        .tint(Theme.gold)
    }
}

private extension View {
    /// The tab bar shrinks on scroll from iOS 26; older versions keep a fixed tab bar.
    @ViewBuilder func minimizesTabBarOnScroll() -> some View {
        if #available(iOS 26, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
