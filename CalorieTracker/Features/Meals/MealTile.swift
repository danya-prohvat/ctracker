import SwiftUI

/// One saved meal in the "My meals" row of Add food. Works like a tile in
/// Shortcuts: a tap on the tile runs it — logs the whole meal — and the "…"
/// in its corner opens it for editing; a long press offers both plus Delete.
/// The filled "+" says what the tap does before it is made.
struct MealTile: View {
    let meal: SavedMeal
    /// "Add to today" / "Add" — the context-menu wording of the tap.
    let addTitle: LocalizedStringKey
    let onLog: () -> Void
    let onOpen: () -> Void
    let onDelete: () -> Void

    var body: some View {
        // One JSON decode per render: the count and the total share it.
        let items = meal.items
        let kcal = items.reduce(0) { $0 + $1.calories }.rounded()
        Button(action: onLog) {
            label(count: items.count, kcal: kcal)
        }
        .buttonStyle(.pressableCard)
        // VoiceOver reads the label's own texts: name, foods, kcal.
        .accessibilityHint("Adds all its foods to the diary")
        .overlay(alignment: .topTrailing) { moreButton }
        .contentShape(.contextMenuPreview,
                      RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .contextMenu {
            Button(action: onLog) {
                Label(addTitle, systemImage: "plus.circle")
            }
            Button(action: onOpen) {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func label(count: Int, kcal: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(meal.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                // Keeps the title clear of the "…" button.
                .padding(.trailing, 30)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(count) foods")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text("\(Format.kcal(kcal)) kcal")
                        .font(.stat(.subheadline))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
                Spacer(minLength: 4)
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accentIcon)
                    .accessibilityHidden(true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(cornerRadius: Theme.cornerRadius)
        .contentShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    /// 26 pt circle inside a 44 pt hit area in the tile's corner.
    private var moreButton: some View {
        Button(action: onOpen) {
            Image(systemName: "ellipsis")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.textDim)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.stepperFill))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressableScale)
        // Lines the circle up with the tile's 14 pt content inset.
        .padding(.top, 1)
        .padding(.trailing, 3)
        .accessibilityLabel("Edit meal")
    }
}
extension MealTile {
    /// Width of a tile in the "My meals" row (the row has 20 pt gutters and
    /// 10 pt gaps): one meal takes the row, two split it, three or more
    /// leave room for the next tile to show that the row scrolls.
    static func width(container: CGFloat, count: Int, large: Bool) -> CGFloat {
        let row = container - 40
        // Accessibility text sizes: one tile per screen, the next peeking in.
        if large, count > 1 { return row - 28 }
        switch count {
        case 1: return row
        case 2: return (row - 10) / 2
        default: return (row - 10) / 2 - 18
        }
    }
}

