import SwiftUI
import SwiftData

/// "Add food" page (spec §5; food database search — release 1.1): a pinned
/// search over the user's products and the built-in food database, Recent
/// chips, New product / Scan cards, "My products" and "Popular foods".
/// Presented from the day screen in its own NavigationStack — full-screen
/// cover on Today, card sheet from a calendar day detail (see
/// AddFoodPresentation); the quantity and new-product steps are presented
/// modally (see AddFoodRoutes). Today's scan buttons open the flow straight
/// in the scanner (`AddFoodStart`); that lead step renders in place of the
/// list and hands over to it when done (see AddFoodLead.swift).
struct AddFoodSheet: View {
    // Internal (not private): the type is split across files — the list and
    // its search (AddFoodListPage.swift), the scanner wiring
    // (AddFoodScanFlow.swift) and the lead steps (AddFoodLead.swift).
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss

    let dayKey: String

    @Query(sort: [SortDescriptor(\Product.lastLoggedAt, order: .reverse),
                  SortDescriptor(\Product.createdAt, order: .reverse)])
    var products: [Product]
    @Query var settingsList: [UserSettings]

    @State var search = ""
    /// Food database matches for `search`; set together with it (`updateSearch`).
    @State var catalogHits: [CatalogFood] = []
    /// Everyday foods listed before anything is typed; loaded once.
    @State var popularFoods: [CatalogFood] = []
    @State var editingProduct: Product?
    @State var productToDelete: Product?
    @State var creatingProduct = false
    @State var showScanner = false
    // Set by the scanner, presented once its cover finishes dismissing.
    @State var pendingScan: AddSheet.Kind?
    @State var addSheet: AddSheet?
    /// Lead step shown instead of the list until it completes.
    @State var lead: AddFoodLead
    /// The saved-meals limit paywall. Hosted here, not in the meals block: a
    /// sheet presented from this page's scroll content is rebuilt on every
    /// re-render of the page (see `MealDetailPage`).
    @State var showingMealsPaywall = false
    @State var mealsPaywallClosed = 0
    /// The paywall of a scan past the free daily one, over the lead form
    /// (`leadForm`) — hosted here for the same reason.
    @State var showingScanPaywall = false

    init(dayKey: String, start: AddFoodStart = .list) {
        self.dayKey = dayKey
        _lead = State(initialValue: AddFoodLead(start))
    }

    var unitSystem: UnitSystem { settingsList.first?.unitSystem ?? .metric }

    var body: some View {
        Group {
            switch lead {
            case .scanner: scanFlow.transition(.opacity)
            case .newProduct(let route): leadForm(route).transition(.opacity)
            case .list: listPage.transition(.opacity)
            }
        }
            .background(AppBackground())
            // The dark scanner draws its own header; the list and the form
            // use the navigation bar.
            .toolbar(lead.isScanner ? .hidden : .visible, for: .navigationBar)
            .hidesFloatingTabBar()
            .adaptiveSheet(item: $addSheet) {
                addStep($0.kind)
                    .presentationDragIndicator(.visible)
            }
            .adaptiveSheet(item: $editingProduct) { product in
                NavigationStack { NewProductForm(mode: .editing(product)) }
                    .presentationDragIndicator(.visible)
            }
            .adaptiveSheet(isPresented: $creatingProduct) {
                NavigationStack { NewProductForm(mode: .saving) }
                    .presentationDragIndicator(.visible)
            }
            .adaptiveSheet(isPresented: $showingMealsPaywall,
                           onDismiss: { mealsPaywallClosed += 1 }) {
                PaywallView(placement: .mealsAddFood)
            }
            .adaptiveSheet(isPresented: $showingScanPaywall) {
                PaywallView(placement: .scanLimit, scannerFirst: true)
            }
            .fullScreenCover(isPresented: $showScanner, onDismiss: presentPendingScan) {
                scanFlow.presentationLanguage()
            }
            .confirmDeleteProduct($productToDelete, onConfirm: delete)
            .task { applyDebugRoute() }
    }

    @ViewBuilder
    private func addStep(_ kind: AddSheet.Kind) -> some View {
        switch kind {
        case .quantity(let food):
            NavigationStack {
                // A database food has no product behind it yet (`productID`
                // nil): the quantity screen starts from its typical serving,
                // and logging saves it to "My products" (DiaryLogger).
                QuantityLogView(food: food,
                                product: products.first { $0.id == food.productID },
                                dayKey: dayKey,
                                unitSystem: unitSystem, onLogged: logFinished)
            }
        case .newProduct(let route):
            NewProductLogSheet(route: route, dayKey: dayKey, onLogged: logFinished)
        }
    }

    // MARK: - Actions (scan wiring lives in AddFoodScanFlow.swift)

    func log(_ product: Product) {
        addSheet = AddSheet(kind: .quantity(product.loggable))
    }

    func log(_ food: CatalogFood) {
        addSheet = AddSheet(kind: .quantity(LoggableFood(catalog: food)))
    }

    /// A completed log closes the whole add flow in ONE step: dismissing this
    /// page takes the quantity/new-product modal down with it. Closing the
    /// modal first and popping afterwards (the earlier two-step exit) kept the
    /// day screen covered long enough to hide its ring animation (user
    /// request 2026-09-17).
    func logFinished() {
        dismiss()
    }

    /// Present the scan result only after the scanner cover has dismissed, so
    /// the cover→sheet transition doesn't collide.
    private func presentPendingScan() {
        guard let kind = pendingScan else { return }
        pendingScan = nil
        addSheet = AddSheet(kind: kind)
    }

    private func delete(_ product: Product) {
        // Deleting a product removes it from the database; history stays intact
        // because diary entries carry their own snapshot (spec §2.1). A product
        // saved from the food database simply shows up in search again.
        context.delete(product)
        try? context.save()
    }
}

#Preview {
    NavigationStack {
        AddFoodSheet(dayKey: DayKey.today)
    }
    .modelContainer(PreviewData.container)
}

#Preview("Dark") {
    NavigationStack {
        AddFoodSheet(dayKey: DayKey.today)
    }
    .modelContainer(PreviewData.container)
    .preferredColorScheme(.dark)
}

#Preview("RTL ar") {
    NavigationStack {
        AddFoodSheet(dayKey: DayKey.today)
    }
    .modelContainer(PreviewData.container)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
