import SwiftUI
import SwiftData

/// Prefill context for the New-product modal: blank, scan-prefilled, or with a
/// scanned barcode to attach.
struct NewProductRoute {
    var prefill: LoggableFood? = nil
    var barcode: String? = nil
    /// What the user had typed into the search — the new product's name.
    var name: String? = nil
}

/// A modal step of the add-food flow. The list is a page (spec §5); quantity and
/// new product are presented as sheets over it.
struct AddSheet: Identifiable {
    enum Kind {
        case quantity(LoggableFood)
        case newProduct(NewProductRoute)
    }
    let id = UUID()
    let kind: Kind
}

/// The New-product modal. The primary Save button saves and dismisses the
/// form itself (no immediate log — the product is then logged from the list,
/// user decision 2026-07-14); only the secondary log-once button continues here.
struct NewProductLogSheet: View {
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [UserSettings]
    /// A scan past the free daily one: the paywall over this form.
    @State private var showingScanPaywall = false

    let route: NewProductRoute
    let dayKey: String
    let onLogged: () -> Void

    var body: some View {
        NavigationStack {
            NewProductForm(mode: .logging,
                           prefill: route.prefill,
                           prefillBarcode: route.barcode,
                           prefillName: route.name,
                           dayKey: dayKey,
                           onContinue: { food in
                               Self.logOnce(food, dayKey: dayKey, in: context)
                               onLogged()
                           },
                           scanLocked: ScanAllowance.isLocked(barcode: route.barcode,
                                                              settings: settingsList.first),
                           onScanLocked: { showingScanPaywall = true })
        }
        .adaptiveSheet(isPresented: $showingScanPaywall) {
            PaywallView(placement: .scanLimit, scannerFirst: true)
        }
    }

    /// Log once: the form's values are already "what was eaten", so write them
    /// as-is — the "Per" base amount arrives via `lastQuantity` (canonical g / ml).
    /// Shared with the inline lead form (AddFoodLead).
    static func logOnce(_ food: LoggableFood, dayKey: String, in context: ModelContext) {
        Haptics.success()
        DiaryLogger.log(food, quantity: food.lastQuantity ?? 100, dayKey: dayKey, in: context)
    }
}
