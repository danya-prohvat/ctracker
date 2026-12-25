import SwiftUI

/// Scanner wiring for the add-food flow: routing of scan outcomes into a
/// modal step. Every product the online database finds with its nutrition
/// values is counted towards the free daily scan (`ScanAllowance`, owner
/// decision 2026-12-25); the form it opens decides whether saving needs
/// Premium. No ads.
extension AddFoodSheet {
    var scanFlow: some View {
        ScanFlowView(
            onLocalProduct: { product in
                finishScan(with: .quantity(product.loggable))
            },
            onPrefill: { prefill in
                if prefill.hasNutrition {
                    ScanAllowance.noteFound(barcode: prefill.barcode,
                                            settings: UserSettings.current(in: context))
                }
                finishScan(with: .newProduct(
                    NewProductRoute(prefill: loggable(from: prefill), barcode: prefill.barcode)
                ))
            },
            onCreateManually: { barcode in
                finishScan(with: .newProduct(NewProductRoute(barcode: barcode.isEmpty ? nil : barcode)))
            }
        )
    }

    /// The lead scanner (opened from Today) hands over in place; the
    /// Scan-tile cover closes first and presents the result once dismissed
    /// (`presentPendingScan`).
    private func finishScan(with kind: AddSheet.Kind) {
        if lead.isScanner {
            finishLeadScan(with: kind)
        } else {
            pendingScan = kind
            showScanner = false
        }
    }

    func startScan() {
        // A route left over from an earlier session must never fire when this
        // scanner cover closes.
        pendingScan = nil
        showScanner = true
    }

    private func loggable(from prefill: ScanPrefill) -> LoggableFood {
        LoggableFood(
            productID: nil, name: prefill.name, basis: prefill.basis,
            per100Calories: prefill.calories, per100Protein: prefill.protein,
            per100Fat: prefill.fat, per100Carbs: prefill.carbs,
            per100Micros: prefill.micros, lastQuantity: nil,
            wasScanned: !prefill.barcode.isEmpty
        )
    }
}
