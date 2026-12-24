import SwiftUI

/// One weigh-in in the history list: the day, the change against the
/// weigh-in before it, and the weight. Tap edits, a leading swipe or a long
/// press deletes — the diary row's pattern (`DiaryRow`).
struct WeightHistoryRow: View {
    @Environment(\.locale) private var locale

    let entry: WeightEntry
    /// The weigh-in before this one; nil = nothing to compare with.
    let previous: WeightEntry?
    let unitSystem: UnitSystem
    var onTap: () -> Void
    var onDelete: () -> Void

    private var delta: Double? {
        previous.map { WeightFormat.delta(from: $0.weightKg, to: entry.weightKg, unitSystem: unitSystem) }
    }

    var body: some View {
        SwipeToDeleteRow(onTap: onTap, onDelete: onDelete,
                         deleteAccessibilityLabel: "Delete weigh-in") {
            rowContent
        }
        .contentShape(.contextMenuPreview,
                      RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
        .contextMenu {
            Button(action: onTap) {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var rowContent: some View {
        HStack(spacing: 10) {
            Text(verbatim: dayText)
                .font(.body)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            if let delta, delta != 0 {
                HStack(spacing: 2) {
                    Image(systemName: delta < 0 ? "arrow.down" : "arrow.up")
                        .font(.caption2.weight(.bold))
                    Text(verbatim: Format.amount(abs(delta)))
                        .font(.footnote.weight(.medium))
                }
                .foregroundStyle(Theme.textTertiary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(delta < 0
                    ? Text("Down \(WeightFormat.text(display: abs(delta), unitSystem: unitSystem))")
                    : Text("Up \(WeightFormat.text(display: abs(delta), unitSystem: unitSystem))"))
            }
            Text(verbatim: WeightFormat.text(entry.weightKg, unitSystem: unitSystem))
                .font(.stat(.body, .semibold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 76, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var dayText: String {
        let date = DayKey.date(from: entry.dayKey) ?? entry.loggedAt
        return WeightFormat.rowDate(date, locale: locale)
    }
}
