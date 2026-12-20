import SwiftUI

/// Paywall chrome split out of `PaywallView`: the delayed close button of the
/// post-onboarding cover, the CTA and the legal footer.
extension PaywallView {
    /// Close control for the full-screen cover — appears only after a 1.5 s
    /// delay (soft paywall).
    var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Theme.card))
                .overlay(Circle().stroke(Theme.separator, lineWidth: 1))
        }
        .buttonStyle(.pressableScale)
        .padding(.trailing, 20)
        .padding(.top, 14)
        .opacity(closeVisible ? 1 : 0)
        .disabled(!closeVisible)
        .accessibilityLabel("Close")
    }

    /// CTA + legal links, inline at the end of the scroll content (user
    /// decision 2026-07-21) — not a pinned bar, so plan rows never slide
    /// underneath it while scrolling.
    var footer: some View {
        VStack(spacing: 14) {
            ctaButton
            HStack(spacing: 18) {
                Button("Restore purchases") { restore() }
                Button("Terms of Use") { legal = .terms }
                Button("Privacy Policy") { legal = .privacy }
            }
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .disabled(isWorking)
        }
    }

    private var ctaButton: some View {
        Button {
            buy()
        } label: {
            ZStack {
                ctaTitle
                    .font(.headline)
                    .ctaFit(minimumScale: 0.85, lines: 2)
                    .padding(.horizontal, 16)
                    .opacity(isWorking ? 0 : 1)
                if isWorking {
                    ProgressView()
                        .tint(.white)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .fill(Theme.accent)
            )
        }
        .buttonStyle(.pressableCard)
        .disabled(isWorking)
    }

    /// "Start free trial" while the selected plan carries an eligible trial
    /// (yearly, store-confirmed); plain "Continue" otherwise.
    private var ctaTitle: Text {
        selectedTrialDays == nil ? Text("Continue") : Text("Start free trial")
    }
}
