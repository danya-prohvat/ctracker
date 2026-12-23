import SwiftUI

/// DEBUG launch arguments for looking at the paywall without tapping
/// (simulator screenshots). All work on top of `-openPaywall 1`, which opens
/// the sheet from Settings:
/// - `-paywallSampleContext 1` — a paywall opened without a context gets the
///   sample onboarding context (personalised headline and first value row);
/// - `-paywallCover 1` — the post-onboarding full-screen variant (delayed X,
///   no grabber) is presented over the sheet;
/// - `-paywallPlan weekly|monthly|lifetime` — that plan starts selected (the
///   page without the yearly trial: "Continue", no timeline);
/// - `-paywallBottom 1` — the page opens scrolled to its end (trial timeline
///   and legal links).
/// Release builds compile all of them down to nothing.
extension PaywallView {
    /// The context the paywall draws with — the caller's, or the sample one
    /// when a debug launch asks for it.
    var shownContext: PaywallContext? {
        #if DEBUG
        if context == nil, UserDefaults.standard.bool(forKey: "paywallSampleContext") {
            return .sample
        }
        #endif
        return context
    }
}

extension View {
    /// On the paywall's scroll view.
    @ViewBuilder
    func paywallDebugScrollAnchor() -> some View {
        #if DEBUG
        defaultScrollAnchor(UserDefaults.standard.bool(forKey: "paywallBottom") ? .bottom : nil)
        #else
        self
        #endif
    }

    /// `isCover` — the view is already the full-screen variant (never nests).
    @ViewBuilder
    func paywallDebugHooks(isCover: Bool, selected: Binding<PaywallPlan>) -> some View {
        #if DEBUG
        modifier(PaywallDebugHooks(isCover: isCover, selected: selected))
        #else
        self
        #endif
    }
}

#if DEBUG
private struct PaywallDebugHooks: ViewModifier {
    let isCover: Bool
    @Binding var selected: PaywallPlan
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                let defaults = UserDefaults.standard
                if let plan = defaults.string(forKey: "paywallPlan").flatMap(PaywallPlan.init(rawValue:)) {
                    selected = plan
                }
                if !isCover, defaults.bool(forKey: "paywallCover") { showing = true }
            }
            .fullScreenCover(isPresented: $showing) {
                PaywallView(showsCloseButton: true).presentationLanguage()
            }
    }
}
#endif
