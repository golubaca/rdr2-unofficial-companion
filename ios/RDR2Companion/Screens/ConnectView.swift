import SwiftUI

struct ConnectView: View {
    @Environment(GameStore.self) private var store
    @State private var host = ""
    @State private var appeared = false
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 42)

                    VStack(spacing: 16) {
                        CompassEmblem(size: 128)
                            .opacity(appeared ? 1 : 0)
                            .scaleEffect(appeared ? 1 : 0.85)

                        VStack(spacing: 6) {
                            Text("RED DEAD")
                                .font(.display(36, weight: .semibold))
                                .tracking(7)
                                .foregroundStyle(Theme.goldGradient)
                            Text("COMPANION")
                                .font(.label(11, weight: .bold))
                                .tracking(9)
                                .foregroundStyle(Theme.parchment.opacity(0.8))
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 8)

                        GoldRule(width: 160)

                        Text("YOUR FRONTIER, IN YOUR POCKET")
                            .font(.label(8, weight: .bold))
                            .tracking(2.4)
                            .foregroundStyle(Theme.dim)
                            .multilineTextAlignment(.center)
                            .opacity(appeared ? 1 : 0)
                    }

                    connectCard
                        .padding(.top, 30)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 14)

                    steps
                        .padding(.top, 20)
                        .opacity(appeared ? 1 : 0)

                    Text("RDR2 Companion is an unofficial fan project. Map © Rockstar Games.")
                        .font(.label(8, weight: .regular))
                        .foregroundStyle(Theme.dim.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .padding(.top, 24)
                        .padding(.bottom, 22)
                }
                .padding(.horizontal, 22)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            host = store.host
            withAnimation(.easeOut(duration: 0.6)) { appeared = true }
        }
    }

    // MARK: Background

    private var background: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            RadialGradient(
                colors: [Theme.gold.opacity(0.13), Theme.ink.opacity(0), Theme.inkDeep],
                center: .init(x: 0.5, y: 0.02),
                startRadius: 10,
                endRadius: 520
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [Theme.ink.opacity(0), Theme.inkDeep],
                center: .center,
                startRadius: 120,
                endRadius: 430
            )
            .ignoresSafeArea()

            CompassEmblem(size: 560)
                .opacity(0.045)
                .offset(y: -140)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = false }
    }

    // MARK: Form

    private var connectCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("GAMING PC")
                    .font(.label(9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.dim)
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(store.status == .live ? Theme.green : Theme.dim.opacity(0.5))
                        .frame(width: 5, height: 5)
                    Text(store.status.label)
                        .font(.label(8, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(Theme.dim)
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "network")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.gold.opacity(0.8))
                TextField("192.168.1.20", text: $host)
                    .font(.digits(16, weight: .medium))
                    .foregroundStyle(Theme.parchment)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit(connect)
                Text(":8765")
                    .font(.digits(11, weight: .medium))
                    .foregroundStyle(Theme.dim.opacity(0.7))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 13)
            .background {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Theme.inkDeep.opacity(0.7))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(focused ? Theme.gold.opacity(0.55) : Theme.parchment.opacity(0.09), lineWidth: 1)
                    }
            }
            .animation(.easeOut(duration: 0.2), value: focused)

            Button(action: connect) {
                HStack(spacing: 8) {
                    if store.phase == .connecting && !store.hasConnected {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Theme.ink)
                    } else {
                        Image(systemName: "bolt.horizontal.fill")
                            .font(.system(size: 11, weight: .bold))
                    }
                    Text(store.phase == .connecting ? "CONNECTING" : "CONNECT TO THE GAME")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GoldButtonStyle())
            .disabled(host.trimmingCharacters(in: .whitespaces).isEmpty)

            if let error = store.lastError, store.phase != .live {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.red)
                    Text(error)
                        .font(.label(10, weight: .medium))
                        .foregroundStyle(Theme.parchmentDim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 1)
            }

            if !store.recentHosts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("RECENT")
                        .font(.label(8, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Theme.dim.opacity(0.8))
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(store.recentHosts, id: \.self) { recent in
                                Button {
                                    host = recent
                                    connect()
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.system(size: 8))
                                        Text(recent)
                                            .font(.digits(10, weight: .medium))
                                    }
                                    .foregroundStyle(Theme.parchmentDim)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background {
                                        Capsule()
                                            .fill(Theme.parchment.opacity(0.05))
                                            .overlay(Capsule().strokeBorder(Theme.parchment.opacity(0.08), lineWidth: 1))
                                    }
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.panelGradient)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.18), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.4), radius: 24, y: 12)
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("BEFORE YOU RIDE")
                .font(.label(8, weight: .bold))
                .tracking(1.8)
                .foregroundStyle(Theme.dim)

            step(1, "Start Red Dead Redemption 2 in Story Mode with the companion plugin installed.")
            step(2, "Keep this phone on the same Wi-Fi as the gaming PC, and allow Local Network access when iOS asks.")
            step(3, "Enter the PC's IPv4 address. The plugin listens on port 8765 automatically.")
        }
        .padding(.horizontal, 2)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.digits(9, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Theme.gold.opacity(0.85)))
            Text(text)
                .font(.label(10, weight: .regular))
                .foregroundStyle(Theme.parchmentDim.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func connect() {
        focused = false
        store.connect(host: host)
    }
}
