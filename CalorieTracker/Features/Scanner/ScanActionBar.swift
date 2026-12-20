import SwiftUI
import UIKit

/// State-dependent bottom action stack of the dark scan flow: a 54pt green
/// primary button plus a 50pt translucent secondary one, per the prototype.
/// Manual barcode entry is not here — it is a link under the status panel
/// opening `ScanManualEntrySheet` (user decision 2026-09-28).
struct ScanActionBar: View {
    let phase: ScanFlowPhase
    let onCreateManually: (String) -> Void
    let onScanAgain: () -> Void
    let onRetry: (String) -> Void

    var body: some View {
        switch phase {
        case .notFound(let code):
            VStack(spacing: 10) {
                primaryButton("Create manually") { onCreateManually(code) }
                secondaryButton("Scan again", action: onScanAgain)
            }
        case .denied:
            VStack(spacing: 10) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Link(destination: url) { primaryLabel("Open Settings") }
                }
                secondaryButton("Add manually instead") { onCreateManually("") }
            }
        case .offline(let code), .serverError(let code):
            VStack(spacing: 10) {
                primaryButton("Retry") { onRetry(code) }
                secondaryButton("Scan again", action: onScanAgain)
            }
        case .scanning, .searching, .found, .requestingPermission, .handedOff:
            EmptyView()
        }
    }

    // MARK: - Buttons

    private func primaryButton(
        _ title: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { primaryLabel(title) }
    }

    private func primaryLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.body.bold())
            .ctaFit()
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.accentStrong)
            )
            .shadow(color: Theme.accentStrong.opacity(0.5), radius: 10, x: 0, y: 8)
    }

    private func secondaryButton(
        _ title: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white)
                .ctaFit()
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.white.opacity(0.1))
                )
        }
    }
}

#Preview {
    ZStack {
        Theme.scanBackground.ignoresSafeArea()
        VStack(spacing: 40) {
            ScanActionBar(
                phase: .notFound("4820000123456"),
                onCreateManually: { _ in },
                onScanAgain: {},
                onRetry: { _ in }
            )
            ScanActionBar(
                phase: .offline("4820000123456"),
                onCreateManually: { _ in },
                onScanAgain: {},
                onRetry: { _ in }
            )
        }
        .padding(.horizontal, 20)
    }
}
