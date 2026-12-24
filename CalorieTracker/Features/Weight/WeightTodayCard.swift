import SwiftUI
import SwiftData

/// Compact weight card on the Today root (release 1.1), right under the
/// calorie summary: the current weight, the change since the first weigh-in
/// and the goal with its date; "Log" opens the log sheet for today, the rest
/// of the card pushes the progress screen (`TodayRoute.weight`). States: no
/// weight at all (an invitation), only the profile weight from onboarding,
/// weigh-ins without a target, and the full one. Owns its top padding.
struct WeightTodayCard: View {
    let settings: UserSettings?

    /// The newest and the very first weigh-in — everything the card shows.
    @Query private var newest: [WeightEntry]
    @Query private var oldest: [WeightEntry]
    @State private var todayKey = DayKey.today
    @State private var logRequest: WeightLogRequest?

    init(settings: UserSettings?) {
        self.settings = settings
        var newest = FetchDescriptor<WeightEntry>(sortBy: [
            SortDescriptor(\.dayKey, order: .reverse), SortDescriptor(\.loggedAt, order: .reverse),
        ])
        newest.fetchLimit = 1
        _newest = Query(newest)
        var oldest = FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.dayKey, order: .forward)])
        oldest.fetchLimit = 1
        _oldest = Query(oldest)
    }

    private var unitSystem: UnitSystem { settings?.unitSystem ?? .metric }
    private var progress: WeightProgress? {
        WeightProgress.make(first: oldest.first, latest: newest.first, settings: settings)
    }
    private var loggedToday: Bool { newest.first?.dayKey == todayKey }

    var body: some View {
        NavigationLink(value: TodayRoute.weight) {
            // The sparkline is the first thing to go when the row gets tight
            // (long translations, lbs, a small phone).
            ViewThatFits(in: .horizontal) {
                row(showsSparkline: true)
                row(showsSparkline: false)
            }
            .padding(.leading, 18)
            .padding(.trailing, 12)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .glassCard()
        }
        .buttonStyle(.pressableCard)
        // A sibling above the link, not a button nested inside it: the
        // nested one would fight the link for the tap.
        .overlay(alignment: .trailing) {
            logButton
                .padding(.trailing, 12)
        }
        .padding(.top, 12)
        .adaptiveSheet(item: $logRequest) { request in
            WeightLogSheet(request: request)
        }
        // A day change must not rebuild the day under the open log sheet.
        .preference(key: CardModalOpenKey.self, value: logRequest != nil)
        .onPossibleDayChange { todayKey = DayKey.today }
        .weightCardDebugHooks(logRequest: $logRequest)
    }

    private func row(showsSparkline: Bool) -> some View {
        HStack(spacing: 10) {
            WeightCardSummary(progress: progress, unitSystem: unitSystem)
            Spacer(minLength: 0)
            if showsSparkline {
                WeightSparkline(sinceKey: WeightRange.month.sinceKey(todayKey: todayKey))
            }
            // Reserves exactly the room the overlaid button takes.
            logLabel.hidden()
        }
    }

    private var logButton: some View {
        Button {
            logRequest = WeightLogRequest(dayKey: todayKey)
        } label: {
            logLabel
        }
        // Touch-down feedback like the other CTAs inside the Today scroll —
        // `isPressed` arrives too late there for a quick tap.
        .buttonStyle(.plain)
        .instantPressEffect()
        .accessibilityLabel(loggedToday ? Text("Edit today's weight") : Text("Log weight"))
    }

    /// Soft "Log" capsule until today has a weigh-in, then a quiet checkmark
    /// (still tappable: it reopens today's value for correction).
    @ViewBuilder
    private var logLabel: some View {
        if loggedToday {
            Image(systemName: "checkmark")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.accentIcon)
                .frame(width: 36, height: 36)
                .background(Theme.accentSoftAlt, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        } else {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.footnote.weight(.bold))
                Text("Log")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Theme.accentDeep)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(Theme.accentSoft, in: Capsule())
            .badgeFit()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ScrollView {
            WeightTodayCard(settings: nil)
                .padding(20)
        }
        .background(AppBackground())
    }
    .modelContainer(WeightPreviewData.container())
}

#Preview("Dark · RTL") {
    NavigationStack {
        ScrollView {
            WeightTodayCard(settings: nil)
                .padding(20)
        }
        .background(AppBackground())
    }
    .modelContainer(WeightPreviewData.container())
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
#endif
