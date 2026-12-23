import SwiftUI
import Charts

/// Calories by day for the reported week: one bar per logged day in the
/// calendar's ring colours (neutral under, green on target, amber over —
/// never red) and a short tick at that day's budget, so every bar is read
/// against its own line (activity moves the budget from day to day). A day
/// with nothing logged keeps its place on the axis with a stub.
struct WeeklyCaloriesChart: View {
    @Environment(\.locale) private var locale

    let slots: [WeeklyDaySlot]

    @State private var grown = false

    /// Head-room above the tallest bar or tick.
    private var top: Double { slots.tallestValue * 1.1 }

    var body: some View {
        Chart {
            ForEach(slots) { slot in
                if let day = slot.day {
                    BarMark(x: .value("Day", slot.dayKey),
                            y: .value("Calories", grown ? day.calories : 0),
                            width: .ratio(0.5))
                        .foregroundStyle(slot.state?.color ?? Theme.calendarRingUnder)
                        .cornerRadius(5)
                        // VoiceOver: "Monday, on target, 1 850 kcal" — the
                        // state by name, not only by colour.
                        .accessibilityLabel(Text(verbatim: spokenLabel(slot)))
                        .accessibilityValue(Text("\(Format.kcal(day.calories)) kcal"))
                    if let budget = day.budget {
                        RectangleMark(x: .value("Day", slot.dayKey), y: .value("Goal", budget),
                                      width: .ratio(0.78), height: .fixed(2))
                            .foregroundStyle(Theme.textSecondary)
                            .accessibilityHidden(true)
                    }
                } else {
                    RectangleMark(x: .value("Day", slot.dayKey), y: .value("Calories", 0),
                                  width: .ratio(0.5), height: .fixed(4))
                        .foregroundStyle(Theme.calendarRingTrack)
                        .accessibilityHidden(true)
                }
            }
        }
        .chartYScale(domain: 0...top)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let key = value.as(String.self) {
                        Text(verbatim: weekday(key))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                    .foregroundStyle(Theme.separator)
                AxisValueLabel {
                    if let kcal = value.as(Double.self) {
                        Text(verbatim: Format.kcal(kcal))
                            .font(.stat(.caption2, .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }
        }
        .onAppear {
            // Bars rise once, with a spring — the same restraint as the rings.
            withAnimation(.spring(duration: 0.7, bounce: 0.2).delay(0.2)) { grown = true }
        }
    }

    private func spokenLabel(_ slot: WeeklyDaySlot) -> String {
        let weekday = slot.date.formatted(.dateTime.weekday(.wide).locale(locale))
        guard let state = slot.state else { return weekday }
        return [weekday, state.name].formatted(.list(type: .and, width: .narrow).locale(locale))
    }

    /// Narrow weekday letter in the app's language.
    private func weekday(_ dayKey: String) -> String {
        guard let date = DayKey.date(from: dayKey) else { return "" }
        return date.formatted(.dateTime.weekday(.narrow).locale(locale))
    }
}

#Preview {
    ZStack {
        AppBackground()
        WeeklyCaloriesChart(slots: WeeklyReport.preview.slots)
            .frame(height: 168)
            .padding(20)
            .glassCard(cornerRadius: 18)
            .padding(20)
    }
}
