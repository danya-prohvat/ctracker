import SwiftUI

/// Layout of the weight log sheet: the day (fixed, or a picker when opened
/// from the progress screen), the number with its steppers, and how the
/// typed value compares with the weigh-in before it.
extension WeightLogSheet {
    var content: some View {
        VStack(spacing: 16) {
            dateRow
            WeightLogField(text: $text, unitSystem: unitSystem, focused: $fieldFocused,
                           fallback: fallbackValue)
            sinceLastLine
                .frame(minHeight: 20)
        }
    }

    /// Where a stepper starts while the field is empty (no weight known yet).
    private var fallbackValue: Double {
        WeightFormat.display(previous?.weightKg ?? settings?.profileWeightKg ?? 70,
                             unitSystem: unitSystem)
    }

    @ViewBuilder
    private var dateRow: some View {
        if request.allowsDatePick {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "calendar", tint: Theme.tileSlate)
                DatePicker(selection: $day, in: earliestDay...Date(), displayedComponents: .date) {
                    Text("Date")
                        .font(.callout)
                        .foregroundStyle(Theme.textPrimary)
                }
                .datePickerStyle(.compact)
            }
            .settingsIconRowPadding()
            .glassCard(cornerRadius: Theme.cornerRadius)
        } else {
            Group {
                if dayKey == DayKey.today {
                    Text("Today · \(day.formatted(.dateTime.day().month(.wide).locale(locale)))")
                } else {
                    Text(verbatim: day.formatted(
                        .dateTime.weekday(.wide).day().month(.wide).locale(locale)))
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
            .padding(.top, 4)
        }
    }

    /// Free users back-fill inside the 30-day window they can see (the
    /// feature's one definition of it, `WeightRange.month`); Premium reaches
    /// five years back.
    private var earliestDay: Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let fullHistory = settings.map { PremiumGate.isUnlocked(.deepHistory, settings: $0) } ?? false
        let earliest = fullHistory
            ? calendar.date(byAdding: .year, value: -5, to: today)
            : DayKey.date(from: WeightRange.month.sinceKey(todayKey: DayKey.today))
        return earliest ?? today
    }

    @ViewBuilder
    private var sinceLastLine: some View {
        Group {
            if let previous, let typedValue {
                let shown = WeightFormat.display(previous.weightKg, unitSystem: unitSystem)
                let diff = Format.round1(typedValue - shown)
                if diff == 0 {
                    Text("Same as the previous weigh-in")
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: diff < 0 ? "arrow.down" : "arrow.up")
                            .font(.caption.weight(.bold))
                        Text("\(WeightFormat.text(display: abs(diff), unitSystem: unitSystem)) since the previous weigh-in")
                            .contentTransition(.numericText(value: diff))
                    }
                }
            } else if previous == nil {
                Text("Your first weigh-in")
            }
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(Theme.textSecondary)
        .multilineTextAlignment(.center)
        .animation(.snappy(duration: 0.2), value: text)
    }
}
