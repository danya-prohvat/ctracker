import SwiftUI
import SwiftData
import AVFoundation

/// Full-screen barcode scan flow (spec §7), dark-themed per the prototype.
///
/// State machine: scanning → (own DB hit → `onLocalProduct`) → searching →
/// found (`onPrefill`) / not found (`onCreateManually`) / offline (retry),
/// plus camera-permission-denied. Scanning and looking up are never blocked
/// and there are no ads; the free daily scan is enforced where a found
/// product is saved or logged (`ScanAllowance`, owner decision 2026-12-25).
/// The caller owns navigation: this view only reports outcomes through its
/// callbacks and dismisses itself.
struct ScanFlowView: View {
    // Internal (not private): ScanFlowLookup.swift extends this type.
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) private var dismiss

    let onLocalProduct: (Product) -> Void
    let onPrefill: (ScanPrefill) -> Void
    let onCreateManually: (String) -> Void

    @State var phase: ScanFlowPhase = .requestingPermission
    /// Bumped to recreate the scanner view — it reports each code only once.
    @State private var scanToken = 0
    @State private var didRequestPermission = false
    /// Manual barcode entry (user decision 2026-09-28): the sheet hands its
    /// code over, the lookup runs after the sheet is gone (`finishManualEntry`).
    @State private var showManualEntry = false
    @State private var pendingManualCode: String?
    /// Last camera-reported code, for the same-code debounce.
    @State private var lastScan: (code: String, at: Date)?
    /// In-flight OFF lookup — cancelled when the scanner is dismissed, so a
    /// late response can't fire callbacks over an unrelated screen.
    @State var lookupTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            // Cancel on the tap, not in onDisappear: that fires only after
            // the ~0.4 s close animation, and a response landing in that
            // window still opened the form (fix 2026-10-10, closes the §17
            // race).
            ScanFlowHeader(onBack: { lookupTask?.cancel(); dismiss() })
            ScanCenterContent(
                phase: phase,
                scanToken: scanToken,
                onScannedCode: handleScannedCode,
                onEnterManually: { showManualEntry = true }
            )
            ScanBottomBar(
                phase: phase,
                onCreateManually: onCreateManually,
                onScanAgain: restartScanning,
                onRetry: lookup
            )
        }
        .background(Theme.scanBackground.ignoresSafeArea())
        // Viewfinder, status panel and action bar fade between phases.
        .animation(.easeInOut(duration: 0.2), value: phase)
        .adaptiveSheet(isPresented: $showManualEntry, onDismiss: finishManualEntry) {
            ScanManualEntrySheet { code in pendingManualCode = code }
        }
        .task {
            await ensurePermission()
            #if DEBUG
            // Screenshot flow: `-scanAutoLookup <code>` fires the lookup as if
            // that barcode was just scanned (pairs with `-scanMockPhoto`).
            if let code = UserDefaults.standard.string(forKey: "scanAutoLookup"),
               !code.isEmpty {
                try? await Task.sleep(for: .milliseconds(800))
                handleCode(code)
            }
            #endif
        }
        .onDisappear { lookupTask?.cancel() }
    }

    // MARK: - Logic (lookup and hand-off live in ScanFlowLookup.swift)

    private func ensurePermission() async {
        guard !didRequestPermission else { return }
        didRequestPermission = true
        #if targetEnvironment(simulator)
        // No camera hardware — go straight to scanning; the manual-entry
        // link covers the missing camera.
        phase = .scanning
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            phase = .scanning
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            phase = granted ? .scanning : .denied
        default: // .denied, .restricted
            phase = .denied
        }
        #endif
    }

    /// Camera path only: haptic + sound on recognition, and a re-report of the
    /// same code within the debounce window silently resumes scanning instead
    /// of looping the lookup. Manual entry feeds `handleCode` directly, silent.
    private func handleScannedCode(_ rawCode: String) {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        // The camera keeps running under the manual-entry sheet — ignore it.
        guard !code.isEmpty, !showManualEntry else { return }
        if let last = lastScan, last.code == code,
           Date().timeIntervalSince(last.at) < ScanFeedback.debounceInterval {
            scanToken += 1
            return
        }
        lastScan = (code, Date())
        ScanFeedback.success()
        handleCode(code)
    }

    private func restartScanning() {
        scanToken += 1
        phase = .scanning
    }

    /// Runs after the manual-entry sheet is fully gone, so a local hand-off
    /// never races the sheet's dismissal. Closed without a
    /// code: recreate the scanner — it reports each code once, and a code
    /// seen while the sheet was up was ignored.
    private func finishManualEntry() {
        if let code = pendingManualCode {
            pendingManualCode = nil
            handleCode(code)
        } else if case .scanning = phase {
            scanToken += 1
        }
    }
}

#Preview {
    ScanFlowView(
        onLocalProduct: { _ in },
        onPrefill: { _ in },
        onCreateManually: { _ in }
    )
    .modelContainer(PreviewData.container)
}
