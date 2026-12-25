import SwiftUI

/// The weekly report behind the Today card: the fuller picture of that week
/// — calories by day, macro averages, weight change when there are
/// weigh-ins, nutrients to watch (locked rows open the paywall) — and a way
/// on to the Trends tab. One scroll, no Close button: swipe down closes.
struct WeeklyReportSheet: View {
    @Environment(\.locale) private var locale

    let report: WeeklyReport
    let settings: UserSettings
    /// Asks the host to close the sheet and switch to the Trends tab.
    let onOpenTrends: () -> Void

    @State private var showPaywall = false

    /// Enough to read at a glance; Trends has the rest.
    private static let maxNutrients = 6

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: report.rangeLabel(locale: locale))
                        .font(.title2.bold())
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 4)
                    WeeklyCaloriesCard(report: report)

                    GoalsSectionCaption("Macros")
                        .padding(.top, 8)
                        .weeklyDebugScrollAnchor("macros")
                    WeeklyMacrosCard(report: report)

                    if let weight = report.weight {
                        GoalsSectionCaption("Weight")
                            .padding(.top, 8)
                        WeeklyWeightCard(weight: weight, unitSystem: settings.unitSystem)
                    }

                    if !report.watchList.isEmpty {
                        GoalsSectionCaption("Nutrients to watch")
                            .padding(.top, 8)
                            .weeklyDebugScrollAnchor("nutrients")
                        WeeklyNutrientsCard(shortfalls: Array(report.watchList.prefix(Self.maxNutrients))) {
                            showPaywall = true
                        }
                    }

                    trendsLink
                        .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .contentColumn()
            }
            .contentMargins(.bottom, 24, for: .scrollContent)
            .background(AppBackground())
            .navigationTitle("Your week")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDragIndicator(.visible)
        .adaptiveSheet(isPresented: $showPaywall) {
            PaywallView(placement: .weeklyReport)
        }
    }

    private var trendsLink: some View {
        Button(action: onOpenTrends) {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "chart.xyaxis.line", tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Trends")
                        .font(.callout)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Calories, macros and nutrients over time")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                SettingsRowChevron()
            }
            .settingsIconRowPadding()
            .contentShape(Rectangle())
            .glassCard(cornerRadius: Theme.cornerRadius)
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WeeklyReportSheet(report: .preview, settings: UserSettings()) {}
        .modelContainer(PreviewData.container)
}

#Preview("Dark · RTL") {
    WeeklyReportSheet(report: .preview, settings: UserSettings()) {}
        .modelContainer(PreviewData.container)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}
