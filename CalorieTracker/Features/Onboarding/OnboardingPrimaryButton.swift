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
                .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.7))
                .ctaFit(minimumScale: 0.85, lines: 2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background {
                    // Disabled fades the fill over an opaque base, not the
                    // whole button: the footer floats over the step, and a
                    // see-through button showed the text scrolling under it.
                    let shape = RoundedRectangle(cornerRadius: 14)
                    shape.fill(Theme.background)
                    shape.fill(Theme.accent.opacity(isEnabled ? 1 : 0.45))
                }
        }
        .buttonStyle(.pressableCard)
        .disabled(!isEnabled)
        .animation(.easeInOut(duration: 0.15), value: isEnabled)
    }
}
