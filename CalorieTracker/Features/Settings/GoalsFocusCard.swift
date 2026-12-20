import SwiftUI

/// Top card of Goals & nutrients (onboarding v2 Stage 2): without focuses a
/// "Choose what matters to you" row; with focuses their chips plus "Edit".
/// Both open `FocusPickerSheet`, whose Save applies `NutrientAccessPolicy`.
struct GoalsFocusCard: View {
    let settings: UserSettings

    @State private var showPicker = false

    private var focuses: [NutrientFocus] { settings.focuses }

    var body: some View {
        Button {
            showPicker = true
        } label: {
            HStack(alignment: focuses.isEmpty ? .center : .top, spacing: 12) {
                SettingsRowIcon(systemName: "sparkles", tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 6) {
                    if focuses.isEmpty {
                        Text("Choose what matters to you")
                            .font(.callout)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Pick up to 3 focuses for your key nutrients")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    } else {
                        Text("Your focuses")
                            .font(.callout)
                            .foregroundStyle(Theme.textPrimary)
                        FlowLayout(spacing: 6) {
                            ForEach(focuses) { focus in
                                Text(focus.label)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Theme.accentDeep)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Theme.accentSoft, in: Capsule())
                                    .badgeFit()
                            }
                        }
                    }
                }
                Spacer(minLength: 12)
                if focuses.isEmpty {
                    SettingsRowChevron()
                } else {
                    Text("Edit")
                        .font(.subheadline)
                        .foregroundStyle(Theme.accentLabel)
                }
            }
            .settingsIconRowPadding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: Theme.cornerRadius)
        .adaptiveSheet(isPresented: $showPicker) {
            FocusPickerSheet(settings: settings)
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            GoalsFocusCard(settings: UserSettings())
            GoalsFocusCard(settings: {
                let s = UserSettings()
                s.profileFocuses = ["energy", "sleep"]
                return s
            }())
        }
        .padding(20)
    }
    .modelContainer(PreviewData.container)
}
