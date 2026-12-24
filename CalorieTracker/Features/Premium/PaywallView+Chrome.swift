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

    /// Restore and the legal pages — the last thing on the page, after the
    /// trial timeline. One line where the three fit; in long languages
    /// (German, Russian) Restore takes a line of its own instead of every
    /// label breaking mid-word.
    var legalLinks: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) {
                restoreLink
                termsLink
                privacyLink
            }
            VStack(spacing: 10) {
                restoreLink
                HStack(spacing: 18) {
                    termsLink
                    privacyLink
                }
            }
            VStack(spacing: 10) {
                restoreLink
                termsLink
                privacyLink
            }
            // Last resort at the largest text sizes: wrap, never truncate.
            .lineLimit(nil)
            .multilineTextAlignment(.center)
        }
        .font(.footnote)
        .foregroundStyle(Theme.textSecondary)
        .lineLimit(1)
        .disabled(isWorking)
    }

    private var restoreLink: some View { Button("Restore purchases") { restore() } }
    private var termsLink: some View { Button("Terms of Use") { legal = .terms } }
    private var privacyLink: some View { Button("Privacy Policy") { legal = .privacy } }

    /// The main button stays inline in the scroll content (user decision
    /// 2026-07-21), not a pinned bar, so plan rows never slide underneath
    /// it. It closes the first screen, right under the plans (release 1.1):
    /// the trial timeline moved below it, so the button no longer jumps when
    /// the selection adds or removes the timeline.
    func ctaButton(height: CGFloat) -> some View {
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
            .frame(minHeight: height)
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
