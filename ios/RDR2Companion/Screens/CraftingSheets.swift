import SwiftUI

// MARK: - Item detail

struct CraftItemDetailSheet: View {
    @Environment(GuideStore.self) private var guide
    @Environment(\.dismiss) private var dismiss

    let item: CraftItem

    private var done: Bool { guide.isDone(item) }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    ingredients
                    if let benefit = item.benefit, !benefit.isEmpty {
                        GuideSection(title: "Effect", symbol: "sparkles", tint: Theme.gold) {
                            Text(benefit)
                                .font(.display(15, weight: .semibold))
                                .foregroundStyle(Theme.parchment)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    completion
                    path
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDragIndicator(.visible)
        .onAppear { Haptics.tap() }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(sourceTint.opacity(0.12))
                Image(systemName: item.symbolName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(sourceTint)
            }
            .frame(width: 60, height: 60)
            .overlay(Circle().strokeBorder(sourceTint.opacity(0.22), lineWidth: 1))

            VStack(alignment: .leading, spacing: 4) {
                SourcePill(source: item.source)
                Text(item.name)
                    .font(.display(23, weight: .semibold))
                    .foregroundStyle(Theme.parchment)
                    .fixedSize(horizontal: false, vertical: true)
                if let set = item.set {
                    Text(set)
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.gold.opacity(0.85))
                }
                if let price = item.price {
                    Text(price)
                        .font(.digits(12, weight: .semibold))
                        .foregroundStyle(Theme.gold)
                }
            }
            Spacer(minLength: 0)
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

    private var ingredients: some View {
        GuideSection(title: "Ingredients & Requirements", symbol: "list.bullet", tint: sourceTint) {
            if item.ingredients.isEmpty {
                Text(item.requirementsText.isEmpty ? "No ingredients listed." : item.requirementsText)
                    .font(.label(10, weight: .medium))
                    .foregroundStyle(Theme.parchmentDim)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(item.ingredients.enumerated()), id: \.offset) { index, ingredient in
                        IngredientLine(ingredient: ingredient)
                        if index < item.ingredients.count - 1 {
                            Divider().overlay(Theme.parchment.opacity(0.05))
                        }
                    }
                }
            }
            if let price = item.price {
                HStack(spacing: 6) {
                    Image(systemName: "dollarsign.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.gold)
                    Text("Also costs \(price)")
                        .font(.label(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }
                .padding(.top, 3)
            }
        }
    }

    private var completion: some View {
        Button {
            guide.toggle(item)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(done ? "Crafted" : "Mark as crafted")
                        .font(.label(11, weight: .bold))
                    Text(done ? "Tap to undo" : "Adds it to My Collection")
                        .font(.label(8, weight: .regular))
                        .opacity(0.7)
                }
                Spacer()
            }
            .foregroundStyle(done ? Theme.ink : Theme.gold)
            .padding(13)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(done ? Theme.goldGradient : LinearGradient(colors: [Theme.leather, Theme.leather], startPoint: .leading, endPoint: .trailing))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(done ? Theme.gold : Theme.gold.opacity(0.22), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var path: some View {
        let path = "Crafting / \(item.sourceLabel) / \(item.set ?? item.category?.capitalized ?? "Items")"
        return HStack(spacing: 5) {
            Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                .font(.system(size: 8))
            Text(path)
                .font(.label(8, weight: .medium))
            Spacer()
        }
        .foregroundStyle(Theme.dim.opacity(0.7))
        .padding(.top, 2)
    }

    private var sourceTint: Color {
        switch item.source {
        case "trapper": Theme.copper
        case "camp": Theme.sage
        case "fence": Theme.gold
        case "recipe": Theme.red
        default: Theme.gold
        }
    }
}

// MARK: - Trapper set detail

struct TrapperSetDetailSheet: View {
    @Environment(GuideStore.self) private var guide
    @Environment(\.dismiss) private var dismiss

    let set: TrapperSet

    private var items: [CraftItem] { GuideData.items(forSet: set) }
    private var done: Int { guide.completedCount(items) }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    ForEach(items) { item in
                        setItemCard(item)
                    }
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                ZStack {
                    Circle().fill(Theme.copper.opacity(0.12))
                    Image(systemName: "theatermasks.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Theme.copper)
                }
                .frame(width: 56, height: 56)
                .overlay(Circle().strokeBorder(Theme.gold.opacity(0.2), lineWidth: 1))

                VStack(alignment: .leading, spacing: 3) {
                    Text("GARMENT SET")
                        .font(.label(8, weight: .bold))
                        .tracking(1.3)
                        .foregroundStyle(Theme.dim)
                    Text(set.name)
                        .font(.display(25, weight: .semibold))
                        .foregroundStyle(Theme.parchment)
                    Text(done == items.count ? "Complete — set unlocked" : "This set unlocks when all items below are crafted.")
                        .font(.label(9, weight: .regular))
                        .foregroundStyle(done == items.count ? Theme.gold : Theme.dim)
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

            HStack(spacing: 9) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.parchment.opacity(0.08))
                        Capsule()
                            .fill(LinearGradient(colors: [Theme.brass, Theme.gold], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(2, proxy.size.width * progress))
                    }
                }
                .frame(height: 5)
                Text("\(done) / \(items.count)")
                    .font(.digits(10, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            GoldRule()
        }
    }

    private var progress: Double {
        guard !items.isEmpty else { return 0 }
        return Double(done) / Double(items.count)
    }

    private func setItemCard(_ item: CraftItem) -> some View {
        let done = guide.isDone(item)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: item.symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.copper)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.copper.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.label(12, weight: .semibold))
                        .foregroundStyle(done ? Theme.dim : Theme.parchment)
                        .strikethrough(done, color: Theme.dim.opacity(0.6))
                    if let price = item.price {
                        Text(price)
                            .font(.digits(9, weight: .semibold))
                            .foregroundStyle(Theme.gold)
                    }
                }
                Spacer()
                GuideCheckButton(done: done) { guide.toggle(item) }
            }
            Divider().overlay(Theme.parchment.opacity(0.06))
            VStack(spacing: 0) {
                ForEach(Array(item.ingredients.enumerated()), id: \.offset) { index, ingredient in
                    IngredientLine(ingredient: ingredient)
                    if index < item.ingredients.count - 1 {
                        Divider().overlay(Theme.parchment.opacity(0.04))
                    }
                }
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.leather.opacity(done ? 0.35 : 0.55))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(done ? 0.18 : 0.1), lineWidth: 1)
                }
        }
    }

    private var footer: some View {
        VStack(spacing: 5) {
            GoldRule(width: 110)
            Text("Set membership and ingredients: RDR2 Field Ledger (MIT). Prices are shown where the source provides them.")
                .font(.label(7.5, weight: .regular))
                .foregroundStyle(Theme.dim.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6)
    }
}
