import SwiftUI

/// Full-width option row with an icon tile, title, optional subtitle and —
/// for multi-select steps — a trailing checkmark. Every list step of the
/// onboarding uses it (goal and activity too since 2026-12-21, so no step is
/// plain text).
struct OnboardingOptionRow: View {
    let icon: String
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    let selected: Bool
    var showsCheckmark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(selected ? Theme.accent : Theme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(selected ? Theme.accentSoft : Theme.controlFill)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if showsCheckmark {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .fill(selected ? Theme.accentSoft : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .stroke(selected ? Theme.accent : Theme.separator, lineWidth: selected ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            OnboardingOptionRow(icon: "clock.fill", title: "No time to count",
                                selected: true, showsCheckmark: true) {}
            OnboardingOptionRow(icon: "leaf.fill", title: "Vegetarian", selected: false) {}
        }
        .padding(20)
    }
}
