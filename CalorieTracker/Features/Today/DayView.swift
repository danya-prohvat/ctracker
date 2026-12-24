import SwiftUI
import SwiftData

/// Day summary + diary list per the approved prototype. Drives both the Today
/// tab and the Calendar day-details screen. `isToday` follows the date; the
/// pushed (day-detail) chrome — back header, add footer, hint — follows
/// `\.isPresented` so a pushed "today" still gets a back button.
struct DayView: View {
    // Internal (not private): DayLoggedSection.swift extends this type.
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) var isPresented
    // In-app language switch: eager `formatted(...)` strings must follow the
    // environment locale, not the launch-frozen `Locale.current`.
    @Environment(\.locale) private var locale

    let dayKey: String
    let isToday: Bool
    /// Reported to TodayView so a midnight day-key refresh is deferred while
    /// an add/edit flow is open (see TodayView). Nil on calendar day details.
    private let modalFlowActive: Binding<Bool>?

    @Query private var entries: [DiaryEntry]
    @Query private var settingsList: [UserSettings]
    // Brand-new user (nothing in the base at all) → the empty state shows
    // the scan / add CTAs; otherwise the plain "+" hint (see DiaryPresence).
    @Query(DiaryPresence.anyProduct) private var anyProduct: [Product]
    @Query(DiaryPresence.anyEntry) private var anyEntry: [DiaryEntry]

    @State var showingAdd = false
    /// Lead step of the add flow being presented (the nav-bar scan button and
    /// the empty-state "Scan a barcode" CTA open the scanner directly).
    /// Read by the presentation modifier together with `showingAdd`.
    @State private var addStart: AddFoodStart = .list
    /// IDs of the entries on screen when the add flow opened. While set, entries
    /// logged inside the flow stay hidden, so the ring fill / row slide-in play
    /// after the cover is gone instead of behind it (user request 2026-09-17).
    /// Holding IDs (not objects) keeps deleted models out of the render.
    @State private var heldEntryIDs: Set<PersistentIdentifier>?
    @State var editing: EditingEntry?
    /// Entry awaiting delete confirmation (swipe or context menu). Deleting a
    /// logged entry is irreversible, so we always ask first.
    @State var pendingDelete: DiaryEntry?

    init(dayKey: String, isToday: Bool, modalFlowActive: Binding<Bool>? = nil) {
        self.dayKey = dayKey
        self.isToday = isToday
        self.modalFlowActive = modalFlowActive
        let key = dayKey
        _entries = Query(
            filter: #Predicate<DiaryEntry> { $0.dayKey == key },
            sort: \.loggedAt, order: .forward
        )
    }

    var settings: UserSettings? { settingsList.first }
    var isFreshUser: Bool { anyProduct.isEmpty && anyEntry.isEmpty }
    /// What the screen renders: the live query, minus entries held back while
    /// the add flow is up.
    var shownEntries: [DiaryEntry] {
        guard let heldEntryIDs else { return entries }
        return entries.filter { heldEntryIDs.contains($0.persistentModelID) }
    }
    var totalCalories: Double { shownEntries.reduce(0) { $0 + $1.calories } }
    private var dayDate: Date { DayKey.date(from: dayKey) ?? Date() }
    var dayLabel: String { dayDate.formatted(.dateTime.month(.wide).day().locale(locale)) }
    /// Native large-title subtitle for the Today root, e.g. "Wednesday, 8 July".
    private var daySubtitle: String {
        dayDate.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(locale))
    }
    /// A sheet or paywall presented by one of the cards is up.
    @State private var cardModalOpen = false
    /// True while any modal of this screen is up.
    private var hasModalFlow: Bool { showingAdd || editing != nil || cardModalOpen }

    /// The Today root shows the floating "+"; the pushed day-detail doesn't.
    private var showsAddButton: Bool { isToday && !isPresented }
    /// Bottom scroll inset. With the FAB (62pt at bottom 88) present, keep the
    /// last card clear of it; otherwise just clear the floating tab bar.
    private var scrollBottomInset: CGFloat { showsAddButton ? 164 : 110 }

    /// Tab-root large title vs. pushed-detail inline bar. Both use the native
    /// nav bar so the title pins and the top blurs on scroll; the detail adds
    /// the green back button.
    private var navigationChrome: DayNavigationChrome {
        DayNavigationChrome(
            isPresented: isPresented,
            dayLabel: dayLabel,
            subtitle: daySubtitle,
            onBack: { dismiss() },
            onScan: showsAddButton ? { startAdd(.scanner) } : nil
        )
    }

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .contentColumn()
                // Diary rows slide in/out and the empty state swaps smoothly
                // when entries are logged or deleted.
                .animation(.snappy(duration: 0.35), value: shownEntries.count)
        }
        .contentMargins(.bottom, scrollBottomInset, for: .scrollContent)
        .background(AppBackground())
        .modifier(navigationChrome)
        .hidesFloatingTabBar(isPresented)
        .overlay(alignment: .bottom) {
            // Day details keep an in-card add footer instead of the FAB, so
            // any day stays fully editable from the Calendar too (spec §5).
            // The 640 frame pins the FAB to the content column's trailing
            // edge on iPad instead of the screen corner.
            if showsAddButton {
                FloatingAddButton { startAdd(.list) }
                    .padding(.trailing, 26)
                    .padding(.bottom, 88)
                    .frame(maxWidth: 640, alignment: .bottomTrailing)
            }
        }
        // Today keeps the full-screen add flow under the FAB; a pushed calendar
        // day presents the same flow as a card sheet so it reads as a modal
        // (user request 2026-07-16). See AddFoodPresentation for the
        // own-NavigationStack rationale.
        .modifier(AddFoodPresentation(asSheet: isPresented, isActive: $showingAdd, dayKey: dayKey,
                                      start: addStart,
                                      onDismiss: addFlowDismissed))
        .task {
            #if DEBUG
            // Launch with `-showAddSheet 1` to open the add flow immediately.
            if isToday && !isPresented && UserDefaults.standard.bool(forKey: "showAddSheet") {
                showingAdd = true
            }
            #endif
        }
        .adaptiveSheet(item: $editing) { wrapper in
            QuantityEditSheet(entry: wrapper.entry)
        }
        .confirmDeleteEntry($pendingDelete, onConfirm: delete)
        .onPreferenceChange(CardModalOpenKey.self) { cardModalOpen = $0 }
        .onChange(of: hasModalFlow) { _, active in modalFlowActive?.wrappedValue = active }
        .onChange(of: showingAdd) { _, active in
            if active { heldEntryIDs = Set(entries.map(\.persistentModelID)) }
        }
    }

    /// Opens the add flow in the given lead step. Both state changes land in
    /// one transaction so the cover is built with the right start.
    func startAdd(_ start: AddFoodStart) {
        addStart = start
        showingAdd = true
    }

    /// Cover fully dismissed: reveal what was logged. The value-driven
    /// animations on the rings, numbers and rows take it from here.
    private func addFlowDismissed() {
        heldEntryIDs = nil
        addStart = .list
    }

    @ViewBuilder
    private var content: some View {
        if !isToday && shownEntries.isEmpty {
            // Prototype: an empty past day shows only the gray empty card;
            // the add affordance stays for spec compliance.
            DayEmptyStateCard(isToday: false, dateLabel: dayLabel, onAdd: { startAdd(.list) })
                .padding(.top, 40)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                DaySummaryCard(entries: shownEntries, settings: settings, isToday: isToday, dayKey: dayKey)
                // Today root only (release 1.1). Each card owns its top
                // padding and renders nothing when it has nothing to show.
                if showsAddButton {
                    WeeklyReportCard(todayKey: dayKey, settings: settings)
                    WeightTodayCard(settings: settings)
                }
                loggedSection
                    .padding(.top, 26)
                // Today root only: the last past day with entries.
                if showsAddButton {
                    PreviousDaySection(todayKey: dayKey, settings: settings,
                                       unitSystem: settings?.unitSystem ?? .metric)
                        .padding(.top, 26)
                }
            }
        }
    }
}

#Preview("Day detail") {
    NavigationStack {
        DayView(dayKey: DayKey.today, isToday: false)
    }
    .modelContainer(PreviewData.container)
}
