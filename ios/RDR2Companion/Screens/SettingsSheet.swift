import SwiftUI
import UIKit

struct SettingsSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(TileStore.self) private var tiles
    @Environment(\.dismiss) private var dismiss

    @State private var hostField = ""
    @State private var cacheBytes: Int64?
    @State private var clearingCache = false
    @State private var showCredits = false
    @State private var showRaw = false
    @State private var rawText = ""
    @FocusState private var focused: Bool

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    header
                    connectionCard
                    mapCard
                    feedbackCard
                    deviceCard
                    aboutCard
                    developerCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationDragIndicator(.visible)
        .onAppear {
            hostField = store.host
            loadCacheSize()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("CONNECTION & SETTINGS")
                        .font(.label(9, weight: .bold))
                        .tracking(1.8)
                        .foregroundStyle(Theme.gold)
                    Text("Campfire")
                        .font(.display(26, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                }
                Spacer()
                Button {
                    focused = false
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.dim)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.parchment.opacity(0.06)))
                }
                .buttonStyle(PressableStyle())
            }
            GoldRule()
        }
    }

    // MARK: Connection

    private var connectionCard: some View {
        DetailCard(title: "Connection", trailing: store.status.label) {
            HStack(spacing: 9) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                    .shadow(color: statusColor.opacity(0.6), radius: 5)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.statusDetail)
                        .font(.label(10, weight: .medium))
                        .foregroundStyle(Theme.parchmentDim)
                        .lineLimit(2)
                    if store.hasConnected {
                        Text("Port \(GameStore.port) · \(store.host)")
                            .font(.label(8, weight: .regular))
                            .foregroundStyle(Theme.dim)
                    }
                }
                Spacer()
            }

            HStack(spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: "network")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.gold.opacity(0.8))
                    TextField("192.168.1.20", text: $hostField)
                        .font(.digits(13, weight: .medium))
                        .foregroundStyle(Theme.parchment)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($focused)
                        .onSubmit(connect)
                    Text(":\(GameStore.port)")
                        .font(.digits(9, weight: .medium))
                        .foregroundStyle(Theme.dim.opacity(0.6))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.ink.opacity(0.55))
                        .overlay {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(focused ? Theme.gold.opacity(0.45) : Theme.parchment.opacity(0.08), lineWidth: 1)
                        }
                }

                Button(action: connect) {
                    Text(store.phase == .connecting ? "…" : "CONNECT")
                        .font(.label(9, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(Theme.goldGradient))
                }
                .buttonStyle(PressableStyle())
                .disabled(hostField.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let error = store.lastError {
                Text(error)
                    .font(.label(9, weight: .medium))
                    .foregroundStyle(Theme.red.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if store.phase == .offline {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.gold.opacity(0.8))
                    VStack(alignment: .leading, spacing: 5) {
                        Text("If iOS asked for Local Network access and it was denied, allow it in Settings › Privacy & Security › Local Network.")
                            .font(.label(8, weight: .regular))
                            .foregroundStyle(Theme.dim)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("OPEN iOS SETTINGS")
                                .font(.label(8, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(Theme.gold)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(9)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.gold.opacity(0.05))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Theme.gold.opacity(0.12), lineWidth: 1)
                        }
                }
            }

            if !store.recentHosts.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(store.recentHosts, id: \.self) { recent in
                            Button {
                                hostField = recent
                                store.connect(host: recent)
                                Haptics.tap()
                            } label: {
                                Text(recent)
                                    .font(.digits(9, weight: .medium))
                                    .foregroundStyle(recent == store.host ? Theme.gold : Theme.parchmentDim)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background {
                                        Capsule()
                                            .fill(Theme.parchment.opacity(0.05))
                                            .overlay(Capsule().strokeBorder(
                                                recent == store.host ? Theme.gold.opacity(0.25) : Theme.parchment.opacity(0.07),
                                                lineWidth: 1
                                            ))
                                    }
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            Toggle(isOn: Binding(
                get: { store.autoConnect },
                set: { store.setAutoConnect($0); Haptics.tap() }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Reconnect automatically")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Keep trying while the app is open")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
            }
            .tint(Theme.gold)
            .padding(.top, 2)

            HStack(spacing: 8) {
                Button {
                    focused = false
                    store.connect(host: hostField)
                    Haptics.tap()
                } label: {
                    Text("RECONNECT NOW")
                        .font(.label(8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.gold.opacity(0.08))
                        }
                }
                .buttonStyle(PressableStyle())

                Button {
                    store.disconnect()
                    focused = false
                } label: {
                    Text("DISCONNECT")
                        .font(.label(8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.parchmentDim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.parchment.opacity(0.05))
                        }
                }
                .buttonStyle(PressableStyle())
                .disabled(store.phase == .idle)
                .opacity(store.phase == .idle ? 0.5 : 1)
            }

            Button {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    store.forgetHost()
                }
            } label: {
                Text("FORGET THIS PC")
                    .font(.label(8, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.red.opacity(0.9))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
    }

    private var statusColor: Color {
        switch store.status {
        case .live: Theme.green
        case .connecting, .waiting, .paused: Theme.gold
        case .lost: Theme.red
        case .idle: Theme.dim
        }
    }

    // MARK: Map

    private var mapCard: some View {
        DetailCard(title: "Map") {
            Toggle(isOn: Binding(
                get: { store.showTrail },
                set: { store.setShowTrail($0); Haptics.tap() }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Draw your trail")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Gold line behind you on the map")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
            }
            .tint(Theme.gold)

            Divider().overlay(Theme.parchment.opacity(0.05))

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Trail recorded")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("\(Fmt.distance(store.trailDistanceMeters)) · \(store.trailPoints) points")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Button {
                    store.clearTrail()
                } label: {
                    Text("CLEAR")
                        .font(.label(8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.red)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.red.opacity(0.09)))
                }
                .buttonStyle(PressableStyle())
                .disabled(store.trailPoints == 0)
                .opacity(store.trailPoints == 0 ? 0.5 : 1)
            }

            Divider().overlay(Theme.parchment.opacity(0.05))

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Map tile cache")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(cacheText)
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Button {
                    clearCache()
                } label: {
                    Text(clearingCache ? "CLEARING…" : "CLEAR")
                        .font(.label(8, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.gold.opacity(0.08)))
                }
                .buttonStyle(PressableStyle())
                .disabled(clearingCache)
            }

            Text("The map downloads Rockstar's Social Club tiles once and keeps them cached. Clear only if you need the space; the map will download again.")
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cacheText: String {
        guard let cacheBytes else { return "Calculating…" }
        if cacheBytes == 0 { return "Empty" }
        return ByteCountFormatter.string(fromByteCount: cacheBytes, countStyle: .file)
    }

    // MARK: Feedback

    private var feedbackCard: some View {
        DetailCard(title: "Feedback") {
            Toggle(isOn: Binding(
                get: { store.hapticsEnabled },
                set: { store.setHaptics($0); Haptics.tap() }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Haptics")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Taps when you set a waypoint or connect")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
            }
            .tint(Theme.gold)
        }
    }

    private var deviceCard: some View {
        DetailCard(title: "Device") {
            Toggle(isOn: Binding(
                get: { store.keepAwake },
                set: { store.setKeepAwake($0); Haptics.tap() }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Keep screen awake")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Stops iOS from auto-locking while the app is open. Uses more battery.")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.gold)
        }
    }

    // MARK: About

    private var aboutCard: some View {
        DetailCard(title: "About") {
            LedgerRow(label: "RDR2 Companion", value: version, leader: true)
            LedgerRow(label: "Plugin", value: store.pluginVersion ?? "not connected yet", leader: true)
            LedgerRow(label: "Protocol", value: "WebSocket · port \(GameStore.port)", leader: true)
            LedgerRow(label: "Map tiles", value: "Rockstar Games", leader: true)

            Button {
                withAnimation(.snappy(duration: 0.2)) { showCredits.toggle() }
            } label: {
                HStack {
                    Text("CREDITS & DATA SOURCES")
                        .font(.label(8, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(Theme.gold)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.dim)
                        .rotationEffect(.degrees(showCredits ? 180 : 0))
                }
                .padding(.top, 4)
            }
            .buttonStyle(.plain)

            if showCredits {
                VStack(alignment: .leading, spacing: 7) {
                    credit("Location markers", "jeanropke/RDOMap (public domain), Evasion3356/Rampagio (MIT), the0neWhoKnocks/red-dead-redemption-2-map (MIT)")
                    credit("Animal & horse names", "femga/rdr3_discoveries")
                    credit("Map fit & formula", "RDR2CollectorsMap")
                    credit("Compendium list", "Rampagio, extracted from the game scripts")
                    credit("Animal & crafting guide", "Northy151-91/RDR2-field-ledger (MIT)")
                    credit("Animal prose & photos", "LukyVj/rdr2-naturalist-almanac · photos © Rockstar Games")
                }
                .padding(.top, 3)
            }

            Text("Unofficial fan project. Not affiliated with or endorsed by Rockstar Games. Red Dead Redemption is a trademark of Take-Two Interactive.")
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
    }

    private func credit(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title.uppercased())
                .font(.label(7, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.parchmentDim)
            Text(body)
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Developer

    private var developerCard: some View {
        DetailCard(title: "Developer") {
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    showRaw.toggle()
                    if showRaw { refreshRaw() }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Raw state frame")
                            .font(.label(11, weight: .semibold))
                            .foregroundStyle(Theme.parchment)
                        Text(store.lastRawState == nil ? "Nothing received yet" : "The last JSON frame from the plugin")
                            .font(.label(8, weight: .regular))
                            .foregroundStyle(Theme.dim)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.dim)
                        .rotationEffect(.degrees(showRaw ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if showRaw {
                HStack(spacing: 8) {
                    Button("REFRESH") { refreshRaw(); Haptics.tap() }
                    Button("COPY") {
                        UIPasteboard.general.string = rawText
                        Haptics.success()
                    }
                    Spacer()
                    Text("\(rawText.count) chars")
                        .font(.digits(8, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
                .font(.label(8, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Theme.gold)
                .buttonStyle(.plain)

                ScrollView(.vertical) {
                    Text(rawText)
                        .font(.system(size: 8.5, design: .monospaced))
                        .foregroundStyle(Theme.parchmentDim)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 220)
                .padding(8)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.ink.opacity(0.65))
                }
            }

            Divider().overlay(Theme.parchment.opacity(0.05))

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Connection log")
                        .font(.label(11, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Every attempt, open socket, and failure")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Button("COPY") {
                    UIPasteboard.general.string = store.connectionLog.joined(separator: "\n")
                    Haptics.success()
                }
                .font(.label(8, weight: .bold))
                .foregroundStyle(Theme.gold)
                .buttonStyle(.plain)
                Button("CLEAR") {
                    store.clearConnectionLog()
                    Haptics.tap()
                }
                .font(.label(8, weight: .bold))
                .foregroundStyle(Theme.red.opacity(0.85))
                .buttonStyle(.plain)
            }

            ScrollView(.vertical) {
                Text(store.connectionLog.isEmpty ? "No connection events yet." : store.connectionLog.suffix(20).joined(separator: "\n"))
                    .font(.system(size: 8.5, design: .monospaced))
                    .foregroundStyle(Theme.parchmentDim)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 150)
            .padding(8)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.ink.opacity(0.65))
            }
        }
    }

    private func refreshRaw() {
        guard let raw = store.lastRawState, !raw.isEmpty else {
            rawText = "No state received. Start Story Mode and wait for the connection."
            return
        }
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys]
              ),
              let string = String(data: pretty, encoding: .utf8) else {
            rawText = raw
            return
        }
        rawText = string
    }

    // MARK: Actions

    private func connect() {
        focused = false
        store.connect(host: hostField)
        Haptics.tap()
    }

    private func loadCacheSize() {
        Task {
            cacheBytes = await tiles.cacheSize()
        }
    }

    private func clearCache() {
        clearingCache = true
        Task {
            await tiles.clearCache()
            cacheBytes = 0
            clearingCache = false
            Haptics.success()
        }
    }
}
