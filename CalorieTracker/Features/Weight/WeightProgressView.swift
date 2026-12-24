import SwiftUI
import SwiftData

/// Weight & progress screen (release 1.1): the current weight with the change
/// and what is left to the goal, the goal with its date, the chart (30 days
/// free; 90 days and everything are Premium history) and the list of
/// weigh-ins. Pushed from the Today card (`TodayRoute.weight`) and from the
/// Trends tab — two different navigation stacks, so the screen hides the
/// floating tab bar itself and opens everything further as a sheet, never as
/// a push.
struct WeightProgressView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [UserSettings]
    /// The newest and the very first weigh-in — the headline numbers.
    @Query private var newest: [WeightEntry]
    @Query private var oldest: [WeightEntry]

    @State private var todayKey = DayKey.today
    /// Nil until the user picks: Premium opens on 90 days, free on 30.
    @State private var pickedRange: WeightRange?
    @State private var logRequest: WeightLogRequest?
    @State private var showPaywall = false

    init() {
        var newest = FetchDescriptor<WeightEntry>(sortBy: [
            SortDescriptor(\.dayKey, order: .reverse), SortDescriptor(\.loggedAt, order: .reverse),
        ])
        newest.fetchLimit = 1
        _newest = Query(newest)
        var oldest = FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.dayKey, order: .forward)])
        oldest.fetchLimit = 1
        _oldest = Query(oldest)
    }

    private var settings: UserSettings? { settingsList.first }
    private var unitSystem: UnitSystem { settings?.unitSystem ?? .metric }
    private var progress: WeightProgress? {
        WeightProgress.make(first: oldest.first, latest: newest.first, settings: settings)
    }
    private var range: Binding<WeightRange> {
        Binding(
            get: { pickedRange ?? (WeightRange.quarter.isUnlocked(settings: settings) ? .quarter : .month) },
            set: { pickedRange = $0 }
        )
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let progress {
                        sections(progress)
                    } else {
                        WeightEmptyState(onLog: startLog)
                            .padding(.top, 40)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .contentColumn()
            }
            .weightScreenDebugHooks(proxy: proxy, range: $pickedRange, logRequest: $logRequest)
        }
        .contentMargins(.bottom, 40, for: .scrollContent)
        .background(AppBackground())
        .hidesFloatingTabBar()
        .detailNavBar(title: Text("Weight"), onBack: { dismiss() })
        .onPossibleDayChange { todayKey = DayKey.today }
        .adaptiveSheet(item: $logRequest) { request in
            WeightLogSheet(request: request)
        }
        .adaptiveSheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    @ViewBuilder
    private func sections(_ progress: WeightProgress) -> some View {
        WeightHeadlineCard(progress: progress, unitSystem: unitSystem, todayKey: todayKey,
                           onLog: startLog)
        if let goal = progress.goal {
            WeightGoalCard(progress: progress, goal: goal, unitSystem: unitSystem)
        }
        WeightChartCard(settings: settings, progress: progress, todayKey: todayKey,
                        range: range, onUnlock: { showPaywall = true })
        WeightHistorySection(
            settings: settings, todayKey: todayKey,
            onEdit: { logRequest = WeightLogRequest(dayKey: $0.dayKey) },
            onUnlock: { showPaywall = true }
        )
        .padding(.top, 12)
        .id(WeightProgressView.historyAnchor)
    }

    /// Today by default; the sheet's date row picks a past day.
    private func startLog() {
        logRequest = WeightLogRequest(dayKey: todayKey, allowsDatePick: true)
    }

    static let historyAnchor = "weight.history"
}

/// Nothing is known yet — no weigh-ins and no weight in the profile.
private struct WeightEmptyState: View {
    let onLog: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "scalemass.fill")
                .font(.title)
                .foregroundStyle(Theme.accentIcon)
                .frame(width: 64, height: 64)
                .background(Theme.accentSoftAlt, in: Circle())
            VStack(spacing: 6) {
                Text("Track your weight")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Log it in a few taps")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: onLog) {
                Text("Log weight")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .ctaFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Theme.accentStrong,
                                in: RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous))
            }
            .buttonStyle(.pressableCard)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}

#if DEBUG
#Preview("Free") {
    NavigationStack { WeightProgressView() }
        .modelContainer(WeightPreviewData.container())
}

#Preview("Premium · Dark") {
    NavigationStack { WeightProgressView() }
        .modelContainer(WeightPreviewData.container(premium: true))
        .preferredColorScheme(.dark)
}

#Preview("RTL · lbs") {
    NavigationStack { WeightProgressView() }
        .modelContainer(WeightPreviewData.container(unitSystem: .us))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
#endif
