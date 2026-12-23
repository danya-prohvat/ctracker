import SwiftUI

/// The week at a glance: seven small bars, one per day in week order, tall
/// as the day's calories and coloured like the calendar rings (neutral under,
/// green on target, amber over — never red). A day with nothing logged is a
/// short stub in the track colour. Leading-to-trailing like the calendar's
/// week row, so it mirrors under RTL with it.
struct WeeklyMiniBars: View {
    let slots: [WeeklyDaySlot]
    var height: CGFloat = 42

    @State private var grown = false

    private static let barWidth: CGFloat = 7
    private static let stub: CGFloat = 5

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                Capsule()
                    .fill(slot.state?.color ?? Theme.calendarRingTrack)
                    .frame(width: Self.barWidth, height: grown ? barHeight(slot) : Self.stub)
                    // Bars rise one after another on first appearance.
                    .animation(.spring(duration: 0.55, bounce: 0.3).delay(0.15 + Double(index) * 0.04),
                               value: grown)
            }
        }
        .frame(height: height, alignment: .bottom)
        .onAppear { grown = true }
        .accessibilityHidden(true)
    }

    private func barHeight(_ slot: WeeklyDaySlot) -> CGFloat {
        guard let day = slot.day else { return Self.stub }
        return max(Self.barWidth, height * day.calories / slots.tallestValue)
    }
}

#Preview {
    ZStack {
        AppBackground()
        WeeklyMiniBars(slots: WeeklyReport.preview.slots)
            .padding(24)
            .glassCard()
    }
}
