import SwiftUI

/// Onboarding v2 step 13 — lunch & dinner times for the smart reminders
/// (replacing the fixed 14:00 / 20:00), then the system notification prompt
/// on Continue (`OnboardingFlow.continueFromMealTimes`).
extension OnboardingFlow {
    var mealTimesStep: some View {
        stepScaffold(
            title: "When do you usually eat?",
            subtitle: "We'll check in at lunch if nothing is logged, and in the evening if you're well under your goal — never when you're on track."
        ) {
            VStack(spacing: 0) {
                timeRow(title: "Lunch", icon: "sun.max.fill", minutes: $lunchMinutes)
                SettingsRowDivider()
                timeRow(title: "Dinner", icon: "moon.fill", minutes: $dinnerMinutes)
            }
            .glassCard(cornerRadius: Theme.cornerRadius)
        } footer: {
            OnboardingPrimaryButton(title: "Continue") { continueFromMealTimes() }
        }
    }

    private func timeRow(title: LocalizedStringKey, icon: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 12) {
            SettingsRowIcon(systemName: icon, tint: Theme.tileCoral)
            Text(title)
                .font(.callout)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 12)
            DatePicker("", selection: timeBinding(minutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.compact)
                .accessibilityLabel(Text(title))
        }
        .settingsIconRowPadding()
    }

    /// Minutes-from-midnight ↔ a Date on today, for the picker.
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: minutes.wrappedValue / 60,
                    minute: minutes.wrappedValue % 60,
                    second: 0, of: Date()
                ) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}
