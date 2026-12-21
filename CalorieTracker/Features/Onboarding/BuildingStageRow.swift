import SwiftUI

/// One stage of `BuildingPlanCard`: an icon tile (grey → pulsing soft green
/// → filled green with a checkmark), the stage title and its reveal below,
/// indented under the title and redacted while the stage is pending.
struct BuildingStageRow<Reveal: View>: View {
    let icon: String
    let title: LocalizedStringKey
    let state: BuildingPlanCard.StageState
    @ViewBuilder let reveal: Reveal

    private static var tileSize: CGFloat { 32 }
    private static var spacing: CGFloat { 12 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: Self.spacing) {
                tile
                Text(title)
                    .font(.subheadline.weight(state == .pending ? .regular : .semibold))
                    .foregroundStyle(state == .pending ? Theme.textSecondary : Theme.textPrimary)
                Spacer(minLength: 0)
            }
            reveal
                .padding(.leading, Self.tileSize + Self.spacing)
                .redacted(reason: state == .pending ? .placeholder : [])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .animation(.easeInOut(duration: 0.25), value: state)
        .accessibilityElement(children: .combine)
    }

    private var tile: some View {
        Image(systemName: state == .done ? "checkmark" : icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(iconColor)
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.pulse, options: .repeating, isActive: state == .active)
            .frame(width: Self.tileSize, height: Self.tileSize)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tileFill)
            )
            .accessibilityHidden(true)
    }

    private var tileFill: Color {
        switch state {
        case .pending: return Theme.controlFill
        case .active: return Theme.accentSoft
        case .done: return Theme.accent
        }
    }

    private var iconColor: Color {
        switch state {
        case .pending: return Theme.textTertiary
        case .active: return Theme.accent
        // White on the filled accent tile, like `SettingsRowIcon` glyphs.
        case .done: return .white
        }
    }
}
