import SwiftUI
import SwiftData

/// "History" on the progress screen: weigh-ins, newest first. Tap a row to
/// correct it, swipe it to delete (with confirmation). Free users get the
/// last 30 days — the same wall as the diary (`PremiumGate.isDayUnlocked`) —
/// and an upsell row when older weigh-ins exist; Premium pages through
/// everything, 30 at a time.
struct WeightHistorySection: View {
    let settings: UserSettings?
    let todayKey: String
    let onEdit: (WeightEntry) -> Void
    let onUnlock: () -> Void

    @State private var limit = WeightHistorySection.pageSize
    static let pageSize = 30

    private var isPremium: Bool { WeightRange.all.isUnlocked(settings: settings) }

    var body: some View {
        WeightHistoryList(
            sinceKey: isPremium ? DayKey.beginning : WeightRange.month.sinceKey(todayKey: todayKey),
            limit: limit,
            isPremium: isPremium,
            unitSystem: settings?.unitSystem ?? .metric,
            onEdit: onEdit,
            onUnlock: onUnlock,
            onShowEarlier: { limit += Self.pageSize }
        )
    }
}

private struct WeightHistoryList: View {
    @Environment(\.modelContext) private var context
    /// One more than shown: tells whether "Show earlier" has anything to
    /// show, and gives the last row its previous weigh-in.
    @Query private var fetched: [WeightEntry]
    /// Free plan only: is there anything behind the 30-day wall?
    @Query private var beyondWall: [WeightEntry]
    @State private var pendingDelete: WeightEntry?

    let limit: Int
    let isPremium: Bool
    let unitSystem: UnitSystem
    let onEdit: (WeightEntry) -> Void
    let onUnlock: () -> Void
    let onShowEarlier: () -> Void

    init(sinceKey: String, limit: Int, isPremium: Bool, unitSystem: UnitSystem,
         onEdit: @escaping (WeightEntry) -> Void, onUnlock: @escaping () -> Void,
         onShowEarlier: @escaping () -> Void) {
        var shown = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey >= sinceKey },
            sortBy: [SortDescriptor(\.dayKey, order: .reverse),
                     SortDescriptor(\.loggedAt, order: .reverse)])
        shown.fetchLimit = limit + 1
        _fetched = Query(shown)
        var older = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.dayKey < sinceKey })
        older.fetchLimit = 1
        _beyondWall = Query(older)
        self.limit = limit
        self.isPremium = isPremium
        self.unitSystem = unitSystem
        self.onEdit = onEdit
        self.onUnlock = onUnlock
        self.onShowEarlier = onShowEarlier
    }

    private var rows: [WeightEntry] { Array(fetched.prefix(limit)) }
    private var hasEarlier: Bool { fetched.count > limit }

    var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                GoalsSectionCaption("History")
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { SettingsRowDivider() }
                        WeightHistoryRow(entry: entry, previous: previous(at: index),
                                         unitSystem: unitSystem,
                                         onTap: { onEdit(entry) },
                                         onDelete: { pendingDelete = entry })
                            .transition(.opacity)
                    }
                    if hasEarlier {
                        SettingsRowDivider()
                        showEarlierButton
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
                .glassCard()
                .animation(.snappy, value: rows.map(\.id))

                if !isPremium, !beyondWall.isEmpty {
                    WeightHistoryUpsell(action: onUnlock)
                }
                Text("Tap a weigh-in to edit it, swipe to delete.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 6)
            }
            .confirmDeleteWeighIn($pendingDelete, unitSystem: unitSystem) { entry in
                WeightStore.delete(entry, in: context)
            }
        }
    }

    /// The weigh-in before this one. For the free plan the list ends at the
    /// 30-day wall and the row there simply shows no change.
    private func previous(at index: Int) -> WeightEntry? {
        fetched.indices.contains(index + 1) ? fetched[index + 1] : nil
    }

    private var showEarlierButton: some View {
        Button(action: onShowEarlier) {
            Text("Show earlier")
                .font(.body.weight(.medium))
                .foregroundStyle(Theme.accentLabel)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Soft green row under the free list: older weigh-ins live behind Premium.
private struct WeightHistoryUpsell: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "lock.fill", tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unlock full history")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.accentDeep)
                    Text("The free plan shows the last 30 days")
                        .font(.caption)
                        .foregroundStyle(Theme.accentLabel)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accentLabel)
            }
            .settingsIconRowPadding()
            .background(Theme.accentSoft,
                        in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .combine)
    }
}
