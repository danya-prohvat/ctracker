import SwiftUI
import SwiftData

/// Calendar tab (spec §5): a week/month grid with per-day calorie progress
/// rings, day details reusing the shared `DayView`, and a premium gate on
/// history deeper than 30 days (spec §9). The segmented control switches the
/// whole view — grid, navigation step and the average cards — between the
/// current week and the current month (user request 2026-07-09).
struct CalendarTabView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Query private var settingsList: [UserSettings]

    /// Time scale of the grid; the segmented control and stat-card taps drive it.
    @State private var mode: CalendarViewMode = CalendarAnchorMath.initialMode()
    /// "Today" as state, not a render-time computation — refreshed via
    /// `onPossibleDayChange` so the grid marker survives midnight (same fix
    /// as TodayView, 2026-07-28).
    @State private var todayKey = DayKey.today
    /// First moment of the visible period (month-start or week-start).
    /// Initial value honours the `-calendarMonthsBack` DEBUG screenshot arg.
    @State private var anchor: Date = CalendarAnchorMath.initialAnchor()
    /// Last period step (-1/+1) — drives the grid's directional slide.
    @State private var stepDirection = 0
    /// Everything derived from the visible period — day totals and stored
    /// activity for the rings, the averages behind the stat cards, the
    /// fully-locked flag. One fetch per period (`CalendarPeriodData`).
    @State private var snapshot = CalendarPeriodSnapshot()
    /// Newest activity record: a write by the Health sync refreshes the period.
    @Query(CalendarPeriodData.latestActivity) private var latestActivity: [DayActivity]
    /// Pushed day detail. Initial value honours `-calendarOpenDaysAgo` (DEBUG).
    @State private var selectedDayKey: String? = CalendarAnchorMath.initialOpenDayKey()
    @State private var showingPaywall = false

    init() {}

    private var settings: UserSettings? { settingsList.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PillSegmentedControl(
                        options: CalendarViewMode.allCases,
                        label: { $0.label },
                        selection: $mode
                    )
                    .padding(.bottom, 16)

                    CalendarGridCard(
                        mode: mode,
                        anchor: anchor,
                        stepDirection: stepDirection,
                        todayKey: todayKey,
                        kcalByDay: snapshot.kcalByDay,
                        calorieBudget: { snapshot.calorieBudget(on: $0, settings: settings) },
                        isDayLocked: { !isDayUnlocked($0) },
                        onStep: changeStep,
                        onTapDay: openDay
                    )
                    .animation(.easeInOut(duration: 0.2), value: mode)

                    if snapshot.fullyLocked {
                        // Whole period behind the 30-day wall: offer the upgrade
                        // instead of averages computed over locked days.
                        CalendarHistoryLockedCard(onUnlock: { showingPaywall = true })
                            .padding(.top, 18)
                    } else {
                        CalendarStatsSection(
                            stats: snapshot.stats,
                            goals: snapshot.statGoals(settings: settings),
                            caption: periodCaption,
                            nutrientAverages: snapshot.nutrientAverages,
                            onLockedNutrientTap: { showingPaywall = true }
                        )
                    }
                }
                .padding(.horizontal, 16)
                .contentColumn()
            }
            .contentMargins(.bottom, 110, for: .scrollContent)
            .background(AppBackground())
            .largeTitleScreen("Calendar")
            .navigationDestination(item: $selectedDayKey) { key in
                DayView(dayKey: key, isToday: key == todayKey)
            }
            .adaptiveSheet(isPresented: $showingPaywall) {
                PaywallView()
            }
            .onAppear { refetch() }
            .onChange(of: settings?.isPremium) {
                // Unlock the grid, stats and CTA right after a purchase, instead
                // of leaving stale locked-state @State until the next refetch.
                refetch()
            }
            .onChange(of: latestActivity.first?.updatedAt) { refetch() }
            .onChange(of: mode) { oldMode, newMode in
                // Scale change is not a step — crossfade, don't slide.
                stepDirection = 0
                // Re-anchor on today when it was on screen; otherwise keep the
                // user near where they were (see CalendarAnchorMath).
                withAnimation(.easeInOut(duration: 0.2)) {
                    anchor = CalendarAnchorMath.switchAnchor(
                        from: oldMode, to: newMode,
                        anchor: anchor, todayKey: todayKey
                    )
                }
                refetch()
            }
            .onPossibleDayChange(perform: dayChanged)
        }
    }

    /// Midnight (or a return from suspension) moved "today": refresh the grid
    /// marker and re-aggregate — the 30-day window shifts with the day.
    private func dayChanged() {
        guard todayKey != DayKey.today else { return }
        todayKey = DayKey.today
        refetch()
    }

    /// Sub-caption for the stat cards: the period being averaged.
    private var periodCaption: Text {
        switch mode {
        case .month: Text(anchor, format: .dateTime.month(.wide))
        case .week: Text(verbatim: CalendarViewMode.weekRangeLabel(anchor, locale: locale))
        }
    }

    // MARK: - Actions

    private func openDay(_ dayKey: String) {
        if isDayUnlocked(dayKey) {
            selectedDayKey = dayKey
        } else {
            showingPaywall = true
        }
    }

    private func isDayUnlocked(_ dayKey: String) -> Bool {
        guard let settings else { return true }
        return PremiumGate.isDayUnlocked(dayKey: dayKey, settings: settings)
    }

    /// Step one period (week or month) forward/back, respecting the mode.
    private func changeStep(_ delta: Int) {
        guard let shifted = Calendar.current.date(
            byAdding: mode.component, value: delta, to: anchor
        ) else { return }
        stepDirection = delta
        withAnimation(CalendarGridCard.stepAnimation) {
            anchor = CalendarAnchorMath.periodStart(of: mode.component, for: shifted)
        }
        refetch()
    }

    // MARK: - Data

    /// One fetch + aggregation per visible period (`CalendarPeriodData`).
    private func refetch() {
        snapshot = CalendarPeriodData.snapshot(
            mode: mode, anchor: anchor, context: context,
            settings: settings, isDayUnlocked: isDayUnlocked
        )
    }
}

#Preview {
    CalendarTabView()
        .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    CalendarTabView()
        .modelContainer(PreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("RTL ar") {
    CalendarTabView()
        .modelContainer(PreviewData.container)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
