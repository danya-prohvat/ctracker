import SwiftUI

/// "MY MEALS" caption of the Add food block with the new-meal "+" on the
/// trailing side (same glyph and place as "My products"). A free user reads
/// the allowance right next to it — "2 of 3 free" — and at the limit the "+"
/// turns into a lock that opens the paywall.
struct MealsSectionHeader: View {
    let allowance: MealAllowance
    /// A diary day to build a meal from exists.
    let canBuild: Bool
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            AddFoodCaption(title: "My meals")
            Spacer(minLength: 8)
            if canBuild || !allowance.canCreate {
                Button(action: onAdd) {
                    HStack(spacing: 7) {
                        if !allowance.isPremium {
                            Text("\(allowance.used) of \(allowance.limit) free")
                                .font(.footnote)
                                .foregroundStyle(Theme.textTertiary)
                                .lineLimit(1)
                        }
                        Image(systemName: allowance.canCreate ? "plus" : "lock.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accentLabel)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New meal")
                .accessibilityValue(allowance.isPremium
                                    ? Text(verbatim: "")
                                    : Text("\(allowance.used) of \(allowance.limit) free"))
            }
        }
    }
}

/// First-meal invitation, shown in place of the block while the user has no
/// meals but already has a logged day to build one from: one quiet row that
/// opens the save-as-meal form.
struct MealsHintCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "fork.knife", tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Save a meal")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Log your usual foods with one tap")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                SettingsRowChevron()
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .glassCard(cornerRadius: Theme.cornerRadius)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(alignment: .leading, spacing: 16) {
            MealsSectionHeader(allowance: MealAllowance(count: 2, settings: UserSettings()),
                               canBuild: true, onAdd: {})
            MealsSectionHeader(allowance: MealAllowance(count: 5, settings: UserSettings()),
                               canBuild: true, onAdd: {})
            MealsHintCard(action: {})
        }
        .padding(20)
    }
}
