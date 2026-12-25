import SwiftUI

/// Where the add flow opens. Scanning is one tap from Today (user decision
/// 2026-11-11): the nav-bar button and the first-run "Scan a barcode" open
/// the flow straight in the scanner. Presenting the list first and the
/// scanner over it a moment later flashed the list, so the lead step renders
/// in place of the list and hands over to it when done. The first-run "Add
/// food" opens the list itself — with the food database behind its search it
/// is no longer an empty page (release 1.1; it used to jump into the
/// new-product form).
enum AddFoodStart {
    case list
    case scanner
}

/// The step `AddFoodSheet` currently shows: the scanner, the new-product
/// form a lead scan continues in, or the regular list page.
enum AddFoodLead {
    case scanner
    case newProduct(NewProductRoute)
    case list

    init(_ start: AddFoodStart) {
        switch start {
        case .list: self = .list
        case .scanner: self = .scanner
        }
    }

    var isScanner: Bool {
        if case .scanner = self { return true }
        return false
    }
}

extension AddFoodSheet {
    /// New-product form as the lead step (a lead scan found a product that
    /// is not saved yet). Save lands on the list, where the product is logged
    /// by tapping it (user decision 2026-07-14 stays); log-once closes the
    /// whole flow; Back dismisses to the day screen. A scan past the free
    /// daily one opens the paywall from both buttons; the form stays as it
    /// is under it, whatever the paywall ends with.
    func leadForm(_ route: NewProductRoute) -> some View {
        NewProductForm(mode: .logging,
                       prefill: route.prefill,
                       prefillBarcode: route.barcode,
                       dayKey: dayKey,
                       onContinue: { food in
                           NewProductLogSheet.logOnce(food, dayKey: dayKey, in: context)
                           logFinished()
                       },
                       onSaved: showList,
                       scanLocked: ScanAllowance.isLocked(barcode: route.barcode,
                                                          settings: settingsList.first),
                       onScanLocked: { showingScanPaywall = true })
    }

    /// Scanner outcome while the scanner is the lead step: a new product
    /// continues in the form in place; a product already in the base goes to
    /// the quantity sheet over the list.
    func finishLeadScan(with kind: AddSheet.Kind) {
        switch kind {
        case .newProduct(let route):
            withAnimation(.easeInOut(duration: 0.25)) { lead = .newProduct(route) }
        case .quantity:
            showList()
            // Next run-loop turn: let the list mount before presenting over it.
            Task { @MainActor in addSheet = AddSheet(kind: kind) }
        }
    }

    func showList() {
        withAnimation(.easeInOut(duration: 0.25)) { lead = .list }
    }

    func applyDebugRoute() {
        #if DEBUG
        let defaults = UserDefaults.standard
        // `-addFoodSearch apple` opens the page with a prefilled search.
        let query = defaults.string(forKey: "addFoodSearch") ?? ""
        updateSearch(query)
        // `-initialAddRoute new|scan|qty|food|logfood` jumps into a substep;
        // `food` / `logfood` take the first database food for the prefilled
        // search (else the first popular one).
        let food = FoodCatalog.search(query, limit: 1).first
            ?? FoodCatalog.suggestions(limit: 1).first
        switch defaults.string(forKey: "initialAddRoute") {
        case "new": addSheet = AddSheet(kind: .newProduct(NewProductRoute()))
        case "scan": showScanner = true
        case "qty": if let product = products.first { log(product) }
        case "food": if let food { log(food) }
        case "logfood":
            // Logs it at its typical serving, as the quantity screen's CTA
            // would — the diary and "My products" after a database food
            // without a tap.
            guard let food else { break }
            DiaryLogger.log(LoggableFood(catalog: food), quantity: food.servingAmount ?? 100,
                            dayKey: dayKey, in: context)
            logFinished()
        default: break
        }
        #endif
    }
}
