import SwiftUI

struct JournalScreen: View {
    @Environment(GameStore.self) private var store

    private var groups: [String] {
        var result: [String] = []
        for spec in Catalogue.stats where !result.contains(spec.group) {
            result.append(spec.group)
        }
        return result
    }

    var body: some View {
        ZStack {
            ScreenBackdrop(glow: Theme.gold, showGrid: false)

            ScrollView {
                VStack(spacing: 16) {
                    header
                    challengesCard
                    ForEach(groups, id: \.self) { group in
                        statsCard(group)
                    }
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("FIELD NOTES")
                        .font(.label(9, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Theme.gold)
                    Text("The Journal")
                        .font(.display(30, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(dateLine)
                        .font(.label(11, weight: .regular))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                StatusChip()
            }

            HStack(spacing: 9) {
                Text("“")
                    .font(.display(28, weight: .bold))
                    .foregroundStyle(Theme.gold.opacity(0.5))
                    .offset(y: 6)
                Text("The land keeps a tally of every mile, every shot, and every name.")
                    .font(.display(14, weight: .regular))
                    .italic()
                    .foregroundStyle(Theme.parchmentDim.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)

            GoldRule()
        }
    }

    private var dateLine: String {
        guard let clock = store.clock else { return "Waiting for the game" }
        return "\(Fmt.gameDate(clock)) · \(Fmt.clock(hour: clock.hour, minute: clock.minute))"
    }

    private var challengesCard: some View {
        DetailCard(
            title: "Challenges",
            trailing: store.challengeMaxTotal() > 0
                ? "\(store.challengeTotal()) / \(store.challengeMaxTotal()) ranks"
                : nil
        ) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Theme.parchment.opacity(0.07), lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: challengeFraction)
                        .stroke(
                            AngularGradient(
                                colors: [Theme.brass, Theme.gold, Theme.brass],
                                center: .center,
                                startAngle: .degrees(-90),
                                endAngle: .degrees(270)
                            ),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: Theme.gold.opacity(0.3), radius: 4)
                    VStack(spacing: 0) {
                        Text("\(Int((challengeFraction * 100).rounded()))%")
                            .font(.digits(16, weight: .semibold))
                            .foregroundStyle(Theme.parchment)
                        Text("DONE")
                            .font(.label(6.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(Theme.dim)
                    }
                }
                .frame(width: 72, height: 72)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Nine trades, ninety ranks")
                        .font(.display(16, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text("Every completed rank is tracked straight from the game. Finish them for the Legend of the East outfit.")
                        .font(.label(9, weight: .regular))
                        .foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: 0) {
                ForEach(Catalogue.challenges) { challenge in
                    let value = store.state?.challenges?[challenge.key]
                    ChallengeBar(
                        name: challenge.name,
                        symbol: challenge.symbol,
                        rank: value?.rank ?? 0,
                        maxRank: value?.max ?? 10
                    )
                }
            }
            .padding(.top, 2)
        }
    }

    private var challengeFraction: Double {
        let max = store.challengeMaxTotal()
        guard max > 0 else { return 0 }
        return min(1, Double(store.challengeTotal()) / Double(max))
    }

    private func statsCard(_ group: String) -> some View {
        let specs = Catalogue.stats.filter { $0.group == group }
        return DetailCard(title: group, trailing: group == "Money & honor" ? "Lifetime" : nil) {
            VStack(spacing: 0) {
                ForEach(Array(specs.enumerated()), id: \.element.id) { index, spec in
                    LedgerRow(
                        label: spec.label,
                        value: store.value(for: spec).map { spec.format.format($0) } ?? "—",
                        tint: store.value(for: spec) == nil ? Theme.dim.opacity(0.6) : Theme.parchment,
                        leader: true
                    )
                    if index < specs.count - 1 {
                        Divider().overlay(Theme.parchment.opacity(0.04))
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            GoldRule(width: 120)
            Text("Stats come from the game's own stat system and update while you play.")
                .font(.label(8, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.65))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }
}
