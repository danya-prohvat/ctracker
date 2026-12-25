import SwiftUI
import SwiftData

/// "Trends" tab root (release 1.1): the last 7 / 30 / 90 days on one screen —
/// calories per day against the budget, the average macro split, weight and
/// the nutrients that keep falling short. 7 days are free; the longer ranges
/// show the user's real cards blurred behind one unlock action
/// (`PremiumGate.isTrendsRangeUnlocked`).
///
/// Every number comes from `TrendsMath.period` via `TrendsSnapshot`, so the
/// tab and the weekly summary can't disagree. "Today" is state and follows
/// midnight (`onPossibleDayChange`); `TrendsDataWatcher` recomputes when the
/// data changes while the tab is on screen.
struct TrendsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Query private var settingsList: [UserSettings]

    @State private var todayKey = DayKey.today
    @State private var range = TrendsRange.initial
    @State private var snapshot: TrendsSnapshot?
    @State private var showPaywall = false
    /// Untyped on purpose: the pushed weight screen may push routes of its own.
    @State private var path = NavigationPath()

    init() {}

    private var settings: UserSettings? { settingsList.first }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        PillSegmentedControl(options: TrendsRange.allCases,
                                             label: { $0.label }, selection: $range)
                        if let snapshot, let settings {
                            TrendsSections(snapshot: snapshot, settings: settings, todayKey: todayKey,
                                           periodLabel: periodLabel(snapshot.period),
                                           onUnlock: { showPaywall = true })
                        }
                    }
                    .padding(.horizontal, 16)
                    .contentColumn()
                }
                .contentMargins(.bottom, 110, for: .scrollContent)
                .task { await debugScroll(proxy) }
            }
            .background(AppBackground())
            .largeTitleScreen("Trends")
            // Registered on the stack root: a destination declared inside a
            // pushed screen jams the stack (see `TodayView`).
            .navigationDestination(for: TrendsRoute.self) { route in
                switch route {
                case .weight: WeightProgressView()
                }
            }
            .adaptiveSheet(isPresented: $showPaywall) {
                PaywallView(placement: .trends)
            }
            // Also runs on the way back from the pushed weight screen.
            .onAppear { reload() }
        }
        .background {
            let sinceKey = TrendsRange.quarter.startKey(endingOn: todayKey)
            TrendsDataWatcher(sinceKey: sinceKey) { reload() }
                .id(sinceKey)
        }
        .onChange(of: range) { reload(animated: true) }
        // Goals, tracked nutrients or Premium changed (a purchase on the
        // paywall above, a settings merge from iCloud).
        .onChange(of: settingsSignature) { reload(animated: true) }
        .onPossibleDayChange {
            guard todayKey != DayKey.today else { return }
            todayKey = DayKey.today
            reload()
        }
    }

    private func reload(animated: Bool = false) {
        let settings = settings ?? UserSettings.current(in: context)
        #if DEBUG
        TrendsDebug.prepare(settings: settings)
        #endif
        let fresh = TrendsSnapshot.load(range: range, todayKey: todayKey, context: context,
                                        settings: settings)
        if animated {
            withAnimation(.easeInOut(duration: 0.25)) { snapshot = fresh }
        } else {
            snapshot = fresh
        }
    }

    private func periodLabel(_ period: TrendsPeriod) -> String {
        TrendsRange.intervalLabel(startKey: period.startKey, endKey: period.endKey, locale: locale)
    }

    /// Everything in `UserSettings` a snapshot depends on.
    private var settingsSignature: Int {
        guard let settings else { return 0 }
        var hasher = Hasher()
        hasher.combine(PremiumGate.isPremium(settings: settings))
        hasher.combine(settings.calorieGoal)
        hasher.combine(settings.addActivityCalories)
        hasher.combine(settings.enabledNutrients)
        hasher.combine(settings.keyNutrientIDs)
        hasher.combine(settings.nutrientGoalOverrides)
        return hasher.finalize()
    }

    /// DEBUG `-trendsScroll macros|weight|nutrients` opens the tab scrolled
    /// to that card and `-trendsOpen weight` pushes the weight screen — for
    /// screenshots (the simulator can't be swiped or tapped by script).
    private func debugScroll(_ proxy: ScrollViewProxy) async {
        #if DEBUG
        let defaults = UserDefaults.standard
        if defaults.string(forKey: "trendsOpen") == "weight", path.isEmpty {
            path.append(TrendsRoute.weight)
        }
        guard let raw = defaults.string(forKey: "trendsScroll"),
              let target = TrendsSection(rawValue: raw) else { return }
        try? await Task.sleep(for: .milliseconds(600))
        proxy.scrollTo(target, anchor: .top)
        #endif
    }
}

#if DEBUG
#Preview {
    TrendsView()
        .modelContainer(TrendsPreviewData.container)
}

#Preview("Dark") {
    TrendsView()
        .modelContainer(TrendsPreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("RTL ar") {
    TrendsView()
        .modelContainer(TrendsPreviewData.container)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
#endif
