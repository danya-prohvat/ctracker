import SwiftUI

/// Onboarding top bar: Back chevron (hidden on the first step and the timed
/// interlude), thin progress bar and — on Welcome only — the small Skip.
struct OnboardingTopBar: View {
    /// 0...1 share of the flow already reached.
    let progress: Double
    let canGoBack: Bool
    let onBack: () -> Void
    /// nil hides Skip (every quiz step but Welcome, user task 2026-11-12).
    let onSkip: (() -> Void)?

    var body: some View {
        HStack(spacing: 16) {
            if canGoBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 32, height: 32, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressableScale)
                .accessibilityLabel("Back")
                .transition(.opacity)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.separator)
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(8, geo.size.width * progress))
                        .animation(.easeInOut(duration: 0.3), value: progress)
                }
            }
            .frame(height: 4)

            if let onSkip {
                Button("Skip", action: onSkip)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                    .transition(.opacity)
            }
        }
        .frame(minHeight: 32)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .contentColumn()
    }
}
