import SwiftUI

/// Code handling of the scan flow: own base → Open Food Facts lookup and the
/// hand-off of the result. Split out of `ScanFlowView` to keep it under the
/// file-size limit (its state is internal on purpose).
extension ScanFlowView {
    func handleCode(_ rawCode: String) {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }

        // Own database first — no network needed for products we already know.
        if let product = ProductStore.existing(scannedCode: code, in: context) {
            phase = .handedOff
            onLocalProduct(product)
            return
        }
        lookup(code)
    }

    func lookup(_ code: String) {
        phase = .searching(code)
        // In-app language for the prefilled product name — `Locale.current` is
        // frozen at launch and lags an in-session language switch.
        let languageCode = UserSettings.current(in: context).languageCode
        lookupTask?.cancel()
        lookupTask = Task {
            do {
                let result = try await BarcodeLookupService.lookup(barcode: code,
                                                                   languageCode: languageCode)
                guard !Task.isCancelled else { return }
                switch result {
                case .found(let prefill):
                    reveal(prefill)
                case .notFound:
                    phase = .notFound(code)
                }
            } catch {
                // Our own cancel also lands here (URLSession throws on it).
                guard !Task.isCancelled else { return }
                if case LookupError.serverError = error {
                    phase = .serverError(code)
                } else {
                    phase = .offline(code)
                }
            }
        }
    }

    private func reveal(_ prefill: ScanPrefill) {
        phase = .found
        onPrefill(prefill)
    }
}
