import SwiftUI

/// Product-form actions as the LAST block of the scroll content (user
/// decision 2026-09-27, replaces the pinned bar that covered the fields and
/// collided with the keyboard): filled primary plus an optional soft-green
/// secondary ("log once, don't save"). Both follow the same enabled state.
/// A scan past the free daily one adds a note over them: the buttons then
/// open the paywall instead of writing (`ScanAllowance`).
struct ProductFormActions: View {
    let primaryTitle: LocalizedStringKey
    var secondaryTitle: LocalizedStringKey? = nil
    let enabled: Bool
    var scanLocked = false
    let onPrimary: () -> Void
    var onSecondary: () -> Void = {}

    var body: some View {
        VStack(spacing: 12) {
            if scanLocked { lockNote }
            buttons
                .disabled(!enabled)
                .opacity(enabled ? 1 : 0.5)
        }
    }

    private var lockNote: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill")
            Text("Today's free scan is used. Premium unlocks unlimited scanning.")
        }
        .font(.footnote)
        .foregroundStyle(Theme.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            ProductFormPrimaryButton(title: primaryTitle, action: onPrimary)
            if let secondaryTitle {
                Button(action: onSecondary) {
                    Text(secondaryTitle)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.accentDeep)
                        .ctaFit()
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                                .fill(Theme.accentSoft)
                        )
                }
                .buttonStyle(.pressableCard)
            }
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        ProductFormActions(primaryTitle: "Save to My products",
                           secondaryTitle: "Log today only",
                           enabled: true, onPrimary: {}, onSecondary: {})
            .padding(20)
    }
}
