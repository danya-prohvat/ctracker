import SwiftUI
import SwiftData

/// "Add activity calories" card of the Apple Health screen: the switch for
/// `UserSettings.addActivityCalories` and the active energy stored for today
/// — the only visible proof that reading works, since HealthKit never says
/// whether read access was granted.
struct HealthActivityCard: View {
    @Environment(\.modelContext) private var context
    @Query private var records: [DayActivity]

    let settings: UserSettings
    let syncOn: Bool

    init(settings: UserSettings, syncOn: Bool, dayKey: String) {
        self.settings = settings
        self.syncOn = syncOn
        // Newest first: among twins of one day (two devices) the newest wins,
        // the same record `ActivityStore` hands to the budget.
        _records = Query(filter: #Predicate<DayActivity> { $0.dayKey == dayKey },
                         sort: \.updatedAt, order: .reverse)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "flame.fill", tint: Theme.tileSand)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add activity calories")
                        .font(.callout)
                        .foregroundStyle(hasEffect ? Theme.textPrimary : Theme.textTertiary)
                    Text("To your daily calorie budget")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer(minLength: 12)
                Toggle(isOn: bonusBinding) { Text("Add activity calories") }
                    .labelsHidden()
                    .tint(Theme.accent)
                    .disabled(!hasEffect)
            }
            .settingsIconRowPadding()
            if hasEffect {
                SettingsRowDivider()
                HealthActiveTodayRow(activeKcal: activeKcal)
            }
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
    }

    private var activeKcal: Double { records.first?.activeKcal ?? 0 }

    /// The budget counts whatever activity is stored for the day — also
    /// activity another device read and iCloud brought here. So the switch
    /// is live while this device syncs or today already has activity, and
    /// only dims when there is nothing it could add.
    private var hasEffect: Bool { syncOn || activeKcal > 0 }

    /// Always the stored preference: the budget reads the same field
    /// (`CalorieBudget.bonus`), so the switch never shows a different state.
    private var bonusBinding: Binding<Bool> {
        Binding(
            get: { settings.addActivityCalories },
            set: { newValue in
                settings.addActivityCalories = newValue
                try? context.save()
            }
        )
    }
}

/// "Active today · 324 kcal" — the day's `DayActivity`, live.
private struct HealthActiveTodayRow: View {
    let activeKcal: Double


    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("Active today")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 12)
            Text(Format.kcal(activeKcal))
                .font(.stat(.title3))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .multilineTextAlignment(.trailing)
                .contentTransition(.numericText(value: activeKcal))
            Text("kcal")
                .font(.footnote)
                .foregroundStyle(Theme.textQuaternary)
        }
        .animation(.snappy, value: activeKcal)
        // Under the title, not under the icon tile (16 + 28 + 12).
        .padding(.leading, 56)
        .padding(.trailing, 16)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

/// "How it works": what is written, what is read, and who decides.
struct HealthHowItWorksCard: View {
    var body: some View {
        VStack(spacing: 0) {
            row(icon: "arrow.up", tint: Theme.tileGreen, title: "Saved to Health",
                text: "Calories, protein, fat, carbs and the nutrients you track for every food you log, and the weigh-ins you enter here. Edits and deletions follow.")
            SettingsRowDivider()
            row(icon: "arrow.down", tint: Theme.tileBlue, title: "Read from Health",
                text: "Weigh-ins from a smart scale or other apps, and the active calories you burn each day.")
            SettingsRowDivider()
            row(icon: "hand.raised.fill", tint: Theme.tileGray, title: "You're in control",
                text: "You choose what to share in the Health app, and can change it at any time. Nothing else is read.")
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
    }

    private func row(icon: String, tint: Color, title: LocalizedStringKey,
                     text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SettingsRowIcon(systemName: icon, tint: tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.callout)
                    .foregroundStyle(Theme.textPrimary)
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            HealthActivityCard(settings: UserSettings(), syncOn: true, dayKey: DayKey.today)
            HealthHowItWorksCard()
        }
        .padding(20)
    }
    .modelContainer(PreviewData.container)
}
