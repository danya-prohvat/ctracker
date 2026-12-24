import SwiftUI

extension View {
    /// Confirmation before deleting a weigh-in — the same centered alert as
    /// "Delete this entry?" for the diary (`confirmDeleteEntry`): a deletion
    /// can't be undone, so a mis-swipe never drops a weigh-in silently. Bind
    /// `entry` to the pending deletion; `onConfirm` performs it.
    func confirmDeleteWeighIn(
        _ entry: Binding<WeighIn?>,
        unitSystem: UnitSystem,
        onConfirm: @escaping (WeighIn) -> Void
    ) -> some View {
        modifier(ConfirmDeleteWeighIn(entry: entry, unitSystem: unitSystem, onConfirm: onConfirm))
    }
}

private struct ConfirmDeleteWeighIn: ViewModifier {
    @Environment(\.locale) private var locale
    @Binding var entry: WeighIn?
    let unitSystem: UnitSystem
    let onConfirm: (WeighIn) -> Void

    func body(content: Content) -> some View {
        content.alert(
            "Delete this weigh-in?",
            isPresented: Binding(
                get: { entry != nil },
                set: { if !$0 { entry = nil } }
            ),
            presenting: entry
        ) { item in
            Button("Delete", role: .destructive) {
                // Clear the binding first so the message never re-renders
                // against an already-deleted model.
                entry = nil
                onConfirm(item)
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("\(WeightFormat.text(item.weightKg, unitSystem: unitSystem)) on \(dateText(item)) will be removed. This can't be undone.")
        }
    }

    private func dateText(_ item: WeighIn) -> String {
        let date = DayKey.date(from: item.dayKey) ?? item.loggedAt
        return WeightFormat.shortDate(date, locale: locale)
    }
}
