import SwiftUI

/// "Picking your key nutrients" reveal: the key nutrients of the chosen
/// focuses as chips that turn green and pop in one after another (the same
/// list the plan screen's "Your key nutrients" card shows).
struct BuildingNutrientsReveal: View {
    let ids: [String]
    let revealed: Bool

    /// How many chips have popped in so far.
    @State private var shownCount = 0

    private var defs: [NutrientDef] { ids.compactMap(NutrientCatalog.def) }

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(defs.enumerated()), id: \.element.id) { index, def in
                chip(def, shown: index < shownCount)
            }
        }
        .task(id: revealed) {
            guard revealed else {
                shownCount = 0
                return
            }
            for count in 1...max(defs.count, 1) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { shownCount = count }
                try? await Task.sleep(for: .seconds(0.15))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func chip(_ def: NutrientDef, shown: Bool) -> some View {
        Text(def.nameKey)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accentDeep)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(shown ? Theme.accentSoft : Theme.controlFill))
            .redacted(reason: shown ? [] : .placeholder)
            .scaleEffect(shown ? 1 : 0.9)
    }
}
