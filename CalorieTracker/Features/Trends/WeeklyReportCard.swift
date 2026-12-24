import SwiftUI
import SwiftData

/// "Your week" on the Today root (release 1.1): at the start of a new week,
/// a compact summary of the week that just ended — when it had at least
/// `WeeklyReport.minLoggedDays` logged days. Placed in `DayView` right under
/// the summary card; owns its top padding and takes no space otherwise.
/// When it is on offer and how it goes away: `WeeklyReportWindow`.
struct WeeklyReportCard: View {
    let todayKey: String
    let settings: UserSettings?

    // Per-device "seen" state; read here so `markSeen` re-evaluates the gate.
    @AppStorage(WeeklyReportWindow.seenWeekKey) private var seenWeekStart = ""
    @AppStorage(WeeklyReportWindow.seenDayKey) private var seenOnDay = ""

    var body: some View {
        if let settings, let week = TrendsMath.previousWeek(before: todayKey),
           isOffered(startKey: week.startKey, endKey: week.endKey) {
            WeeklyReportCardHost(startKey: week.startKey, endKey: week.endKey,
                                 todayKey: todayKey, settings: settings)
                // A new week starts from a clean state.
                .id(week.startKey)
        }
    }

    private func isOffered(startKey: String, endKey: String) -> Bool {
        #if DEBUG
        if WeeklyReportDebug.forcesCard { return true }
        #endif
        return WeeklyReportWindow.isOffered(weekStartKey: startKey, weekEndKey: endKey, todayKey: todayKey,
                                            seenWeekStart: seenWeekStart, seenOnDay: seenOnDay)
    }
}

/// Loads the week and owns the card's two taps: the card opens the report,
/// the locked strip under it (free tier) opens the paywall.
private struct WeeklyReportCardHost: View {
    @Environment(\.modelContext) private var context
    @Environment(\.selectTab) private var selectTab

    let startKey: String
    let endKey: String
    let todayKey: String
    let settings: UserSettings

    /// The week's entries — a change signal only; the numbers come from
    /// `TrendsMath` (via `WeeklyReport.load`).
    @Query private var entries: [DiaryEntry]
    /// Same for the week's activity: it can arrive late (iCloud, Health).
    @Query private var activity: [DayActivity]
    @State private var report: WeeklyReport?
    @State private var showReport = false
    @State private var showPaywall = false
    @State private var opensTrendsOnDismiss = false
    #if DEBUG
    @State private var debugOpened = false
    @State private var debugShowsReminders = WeeklyReportDebug.showsReminders
    #endif

    init(startKey: String, endKey: String, todayKey: String, settings: UserSettings) {
        self.startKey = startKey
        self.endKey = endKey
        self.todayKey = todayKey
        self.settings = settings
        _entries = Query(filter: #Predicate<DiaryEntry> { $0.dayKey >= startKey && $0.dayKey <= endKey })
        // Sorted, so `signature` doesn't depend on the fetch order.
        _activity = Query(filter: #Predicate<DayActivity> { $0.dayKey >= startKey && $0.dayKey <= endKey },
                          sort: \.updatedAt)
    }

    var body: some View {
        // A real (possibly empty) container: `onAppear` would never run on
        // an empty `Group`.
        VStack(spacing: 8) {
            if let report, report.isWorthShowing {
                Button(action: openReport) {
                    WeeklyReportCardContent(report: report)
                }
                .buttonStyle(.pressableCard)
                if let teaser = report.lockedTeaser {
                    WeeklyLockedTeaser(shortfall: teaser) { showPaywall = true }
                }
            }
        }
        .padding(.top, report?.isWorthShowing == true ? 12 : 0)
        .weeklyDebugScrollAnchor("card")
        .onAppear(perform: load)
        .onChange(of: signature) { _, _ in load() }
        .adaptiveSheet(isPresented: $showReport, onDismiss: reportDismissed) {
            if let report {
                WeeklyReportSheet(report: report, settings: settings) {
                    opensTrendsOnDismiss = true
                    showReport = false
                }
            }
        }
        .adaptiveSheet(isPresented: $showPaywall) {
            PaywallView()
        }
        // Until `reportDismissed` has run when it still has a tab to switch.
        .preference(key: CardModalOpenKey.self, value: showReport || showPaywall || opensTrendsOnDismiss)
        #if DEBUG
        // `-weeklyDebugReminders 1`: the Reminders screen without a tap.
        .fullScreenCover(isPresented: $debugShowsReminders) {
            NavigationStack { RemindersSettingsView(settings: settings) }
                .presentationLanguage()
        }
        #endif
    }

    /// Everything the summary depends on: the week's entries and activity and
    /// the goals, tier and tracked nutrients it is judged against.
    private var signature: Int {
        var hasher = Hasher()
        hasher.combine(entries.count)
        hasher.combine(entries.reduce(0) { $0 + $1.calories + $1.protein }.rounded())
        for record in activity {
            hasher.combine(record.id)
            hasher.combine(record.activeKcal)
        }
        hasher.combine(settings.calorieGoal)
        hasher.combine(settings.proteinGoal)
        hasher.combine(settings.fatGoal)
        hasher.combine(settings.carbGoal)
        hasher.combine(settings.addActivityCalories)
        hasher.combine(PremiumGate.isPremium(settings: settings))
        hasher.combine(settings.keyNutrientIDs)
        hasher.combine(settings.enabledNutrients)
        return hasher.finalize()
    }

    private func load() {
        #if DEBUG
        WeeklyReportDebug.applyFocusesIfRequested(settings: settings, in: context)
        #endif
        report = WeeklyReport.load(startKey: startKey, endKey: endKey, in: context, settings: settings)
        #if DEBUG
        if WeeklyReportDebug.opensReport, !debugOpened, report?.isWorthShowing == true {
            debugOpened = true
            showReport = true
        }
        #endif
    }

    private func openReport() {
        // Weigh-ins of that week are not part of `signature`
        // (a late sync is rare) — the report is re-read when it is opened.
        load()
        WeeklyReportWindow.markSeen(weekStartKey: startKey, on: todayKey)
        showReport = true
    }

    /// The sheet is fully gone — only now switch the tab, so Trends fades in
    /// instead of tearing the sheet's presenter away mid-dismiss.
    private func reportDismissed() {
        guard opensTrendsOnDismiss else { return }
        opensTrendsOnDismiss = false
        selectTab(.trends)
    }
}
