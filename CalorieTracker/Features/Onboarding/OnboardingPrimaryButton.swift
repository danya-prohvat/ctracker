import SwiftUI

/// Big accent action button pinned near the bottom of an onboarding step.
/// `isEnabled` false dims it and ignores taps (invalid target weight).
struct OnboardingPrimaryButton: View {
    let title: LocalizedStringKey
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .ctaFit(minimumScale: 0.85, lines: 2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.accent))
        }
        .buttonStyle(.pressableCard)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
        .animation(.easeInOut(duration: 0.15), value: isEnabled)
    }
}
