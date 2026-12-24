import SwiftUI
import SwiftData

/// "My meals" block of the Add food page (release 1.1), between the action
/// cards and "My products", shown while the search field is empty.
///
/// Saved meals sit in ONE horizontal row of tiles, most recently used first:
/// a tap on a tile logs the whole meal into `dayKey` and closes the add flow,
/// the "…" opens the meal. The row keeps its height whatever the number of
/// meals — one meal fills the width, two share it, more scroll sideways — so
/// "My products" is never pushed out of reach. With no meals the block is a
/// single invitation row, and nothing at all until there is a logged day to
/// build a meal from. Owns its bottom spacing; renders nothing when empty.
///
/// The meal's page and the new-meal form are PUSHED onto the add flow's
/// navigation stack (the section must stay inside it, outside lazy
/// containers) — not sheets: see `MealDetailPage` for why. The paywall of
/// the free limit is hosted by `AddFoodSheet` for the same reason.
struct AddFoodMealsSection: View {
    let dayKey: String
    let unitSystem: UnitSystem
    /// Bumped by the host each time its meals paywall has closed.
    let paywallClosed: Int
    let onPaywall: () -> Void
    /// Called after a meal was logged; closes the add flow.
    let onLogged: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var meals: [SavedMeal]
    @Query private var settingsList: [UserSettings]
    @Query private var dayEntries: [DiaryEntry]
    @Query(MealDraftSource.recentEntries) private var recentEntries: [DiaryEntry]

    @State private var opened: SavedMeal?
    @State private var draft: MealDraft?
    @State private var mealToDelete: SavedMeal?
    /// Delete confirmed on the meal's page — carried out once it has closed.
    @State private var deleteAfterClose: SavedMeal?
    /// One tap = one log: taps landing while the flow is closing are dropped.
    @State private var didLog = false
    @State private var todayKey = DayKey.today

    init(dayKey: String, unitSystem: UnitSystem, paywallClosed: Int,
         onPaywall: @escaping () -> Void, onLogged: @escaping () -> Void) {
        self.dayKey = dayKey
        self.unitSystem = unitSystem
        self.paywallClosed = paywallClosed
        self.onPaywall = onPaywall
        self.onLogged = onLogged
        let key = dayKey
        _dayEntries = Query(filter: #Predicate<DiaryEntry> { $0.dayKey == key },
                            sort: \.loggedAt, order: .forward)
    }

    private var allowance: MealAllowance {
        MealAllowance(count: meals.count, settings: settingsList.first)
    }

    private func source(minimum: Int) -> (dayKey: String, entries: [DiaryEntry])? {
        let settings = settingsList.first
        return MealDraftSource.pick(dayKey: dayKey, dayEntries: dayEntries,
                                    recent: recentEntries, minimum: minimum) { key in
            settings.map { PremiumGate.isDayUnlocked(dayKey: key, settings: $0) } ?? false
        }
    }

    var body: some View {
        let ordered = MealStore.byRecency(meals)
        VStack(alignment: .leading, spacing: 0) {
            if !ordered.isEmpty {
                MealsSectionHeader(allowance: allowance, canBuild: source(minimum: 1) != nil,
                                   onAdd: { startNewMeal() })
                    .padding(.bottom, 10)
                tiles(ordered)
                    .padding(.bottom, 12)
            } else if source(minimum: 2) != nil {
                // The hint is shown for a day with two foods — open that day.
                MealsHintCard(action: { startNewMeal(minimum: 2) })
                    .padding(.bottom, 16)
            }
        }
        .animation(.snappy(duration: 0.35), value: meals.count)
        .navigationDestination(item: $opened) { meal in
            MealDetailPage(meal: meal, dayKey: dayKey, unitSystem: unitSystem,
                           onLogged: onLogged, onDelete: { deleteAfterClose = meal })
        }
        .navigationDestination(item: $draft) { draft in
            SaveMealPage(draft: draft)
                .detailNavBar(title: Text("New meal"), onBack: { self.draft = nil })
        }
        .onChange(of: opened) { _, now in
            if now == nil { deletePending() }
        }
        .onChange(of: paywallClosed) { presentDraftIfAllowed() }
        .confirmDeleteMeal($mealToDelete) { MealStore.delete($0, in: context) }
        .onPossibleDayChange { todayKey = DayKey.today }
        .task { await applyDebugRoute() }
    }

    /// Full-bleed like the Recent chips: the row cancels the page's 20 pt
    /// gutters and insets its own content, so tiles clip at the screen (or,
    /// on iPad, the column) edge and the next one peeks in.
    private func tiles(_ ordered: [SavedMeal]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(ordered) { meal in
                    MealTile(meal: meal,
                             addTitle: dayKey == todayKey ? "Add to today" : "Add",
                             onLog: { log(meal) },
                             onOpen: { opened = meal },
                             onDelete: { mealToDelete = meal })
                        .containerRelativeFrame(.horizontal) { width, _ in
                            MealTile.width(container: width, count: ordered.count,
                                           large: typeSize.isAccessibilitySize)
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 4)
        }
        .padding(.horizontal, -20)
    }

    // MARK: - Actions

    private func log(_ meal: SavedMeal) {
        guard !didLog else { return }
        didLog = true
        MealStore.log(meal, dayKey: dayKey, in: context)
        onLogged()
    }

    /// The free limit is checked before the form: a user at three meals
    /// sees the paywall, not a form that cannot be saved.
    private func startNewMeal(minimum: Int = 1) {
        if allowance.canCreate { presentDraft(minimum: minimum) } else { onPaywall() }
    }

    private func presentDraft(minimum: Int = 1) {
        guard let source = source(minimum: minimum) else { return }
        draft = MealDraft(dayKey: source.dayKey, entries: source.entries)
    }

    /// Paywall closed: a user who has just upgraded goes straight on.
    private func presentDraftIfAllowed() {
        if allowance.canCreate { presentDraft() }
    }

    /// The meal's page is on its way out: the delete waits for the pop to
    /// finish, so the page never renders a deleted model — and the tile is
    /// seen leaving the row.
    private func deletePending() {
        guard let meal = deleteAfterClose else { return }
        deleteAfterClose = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            MealStore.delete(meal, in: context)
        }
    }

    private func applyDebugRoute() async {
        #if DEBUG
        MealsDebug.seedIfRequested(context)
        guard let route = MealsDebug.route, MealsDebug.claim("addFood") else { return }
        await MealsDebug.settle(seconds: 1.5)
        let first = MealStore.byRecency((try? context.fetch(FetchDescriptor<SavedMeal>())) ?? []).first
        switch route {
        case "detail", "qty", "deleteMeal", "edit", "deleteNow": opened = first
        case "new", "newNow": startNewMeal()
        case "delete": mealToDelete = first
        case "log": if let first { log(first) }
        default: break
        }
        #endif
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ScrollView {
            AddFoodMealsSection(dayKey: DayKey.today, unitSystem: .metric,
                                paywallClosed: 0, onPaywall: {}, onLogged: {})
                .padding(20)
        }
        .background(AppBackground())
    }
    .modelContainer(MealsPreviewData.container)
}
#endif
