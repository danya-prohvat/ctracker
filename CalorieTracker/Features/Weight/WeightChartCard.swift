import SwiftUI
import SwiftData

/// Chart card of the progress screen: range picker (30 days free; 90 days
/// and "All" are Premium history), a caption with the change over the shown
/// weigh-ins or the tapped point, the chart and its legend. A locked range
/// stays selectable — it shows the user's own chart blurred under a lock
/// with the way to the paywall, so the free user sees what is there.
struct WeightChartCard: View {
    let settings: UserSettings?
    let progress: WeightProgress?
    let todayKey: String
    @Binding var range: WeightRange
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PillSegmentedControl(options: WeightRange.allCases, label: \.label, selection: $range)
            WeightChartPanel(
                sinceKey: range.sinceKey(todayKey: todayKey),
                range: range,
                progress: progress,
                unitSystem: settings?.unitSystem ?? .metric,
                isLocked: !range.isUnlocked(settings: settings),
                onUnlock: onUnlock
            )
            // A fresh panel per range: the selection resets and the line draws in again.
            .id(range)
        }
        .padding(18)
        .glassCard()
    }
}

/// The part that owns the fetch: weigh-ins of one span, oldest first.
private struct WeightChartPanel: View {
    @Environment(\.locale) private var locale
    @Query private var entries: [WeightEntry]
    @State private var selection: WeightChartPoint?

    let range: WeightRange
    let progress: WeightProgress?
    let unitSystem: UnitSystem
    let isLocked: Bool
    let onUnlock: () -> Void

    init(sinceKey: String, range: WeightRange, progress: WeightProgress?, unitSystem: UnitSystem,
         isLocked: Bool, onUnlock: @escaping () -> Void) {
        _entries = Query(filter: #Predicate<WeightEntry> { $0.dayKey >= sinceKey },
                         sort: \.dayKey)
        self.range = range
        self.progress = progress
        self.unitSystem = unitSystem
        self.isLocked = isLocked
        self.onUnlock = onUnlock
    }

    private var model: WeightChartModel {
        WeightChartModel.make(entries: entries, progress: progress, range: range,
                              unitSystem: unitSystem)
    }

    private var goalLabel: String? {
        guard let goal = progress?.goal else { return nil }
        let target = WeightFormat.text(goal.targetKg, unitSystem: unitSystem)
        return String(localized: "Goal \(target)", bundle: AppLanguage.current)
    }

    var body: some View {
        let model = model
        content(model)
            // An edited or deleted weigh-in must not stay picked with its old number.
            .onChange(of: model.points) { _, points in
                if let picked = selection, !points.contains(picked) { selection = nil }
            }
            #if DEBUG
            .task { if WeightDebug.selectsPoint { selection = model.points.dropLast(4).last } }
            #endif
    }

    @ViewBuilder
    private func content(_ model: WeightChartModel) -> some View {
        if isLocked {
            ZStack {
                chart(model, interactive: false)
                    .blur(radius: 7)
                    .opacity(0.8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                WeightChartLock(since: lockedSince(model), onUnlock: onUnlock)
            }
        } else if model.points.isEmpty && model.forecast.isEmpty {
            WeightChartEmpty()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                WeightChartCaption(model: model, selection: selection, unitSystem: unitSystem)
                chart(model, interactive: true)
                WeightChartLegend(showsWeight: !model.points.isEmpty,
                                  showsForecast: !model.forecast.isEmpty,
                                  showsGoal: model.goalValue != nil)
            }
        }
    }

    private func chart(_ model: WeightChartModel, interactive: Bool) -> some View {
        WeightChart(model: model, goalLabel: goalLabel, selection: $selection,
                    isInteractive: interactive)
            .frame(height: 220)
    }

    /// First weigh-in of the locked span, when it reaches past the free 30
    /// days — "See your weight since 26 Sep". Nil = nothing older yet.
    private func lockedSince(_ model: WeightChartModel) -> String? {
        guard let first = model.points.first,
              let days = Calendar.current.dateComponents([.day], from: first.date, to: Date()).day,
              days >= 30 else { return nil }
        return WeightFormat.shortDate(first.date, locale: locale)
    }
}

/// Lock over the blurred chart of a Premium range.
private struct WeightChartLock: View {
    let since: String?
    let onUnlock: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.accentSoft, in: Circle())
            VStack(spacing: 4) {
                Text("Unlock full history")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Group {
                    if let since {
                        Text("See your weight since \(since)")
                    } else {
                        Text("The free plan shows the last 30 days")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            }
            Button(action: onUnlock) {
                Text("Unlock history")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .ctaFit()
                    .padding(.horizontal, 22)
                    .frame(height: 44)
                    .background(Theme.accentStrong, in: Capsule())
            }
            .buttonStyle(.pressableCard)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Nothing to draw yet: no weigh-ins in the span and no forecast.
private struct WeightChartEmpty: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.xyaxis.line")
                .font(.title2)
                .foregroundStyle(Theme.textTertiary)
            Text("Log today's weight to start your chart")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 160)
    }
}
