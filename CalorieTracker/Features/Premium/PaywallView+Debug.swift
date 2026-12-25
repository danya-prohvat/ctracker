import SwiftUI

/// DEBUG launch arguments for looking at the paywall without tapping
/// (simulator screenshots). All work on top of `-openPaywall 1`, which opens
/// the sheet from Settings:
/// - `-paywallSampleContext 1` — a paywall opened without a context gets the
///   sample onboarding context (personalised headline and first value row);
/// - `-paywallCover 1` — the post-onboarding full-screen variant (no
///   grabber) is presented over the sheet;
/// - `-paywallPlan weekly|monthly|lifetime` — that plan starts selected (the
///   page without the yearly trial: "Continue");
/// - `-paywallBottom 1` — the page opens scrolled to its end (legal links).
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

    @ViewBuilder
    func paywallDebugHooks(selected: Binding<PaywallPlan>) -> some View {
        #if DEBUG
        modifier(PaywallDebugHooks(selected: selected))
        #else
        self
        #endif
    }
}

#if DEBUG
private struct PaywallDebugHooks: ViewModifier {
    /// The cover is itself a paywall: once per launch, so it never nests.
    private static var coverShown = false
    @Binding var selected: PaywallPlan
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                let defaults = UserDefaults.standard
                if let plan = defaults.string(forKey: "paywallPlan").flatMap(PaywallPlan.init(rawValue:)) {
                    selected = plan
                }
                if !Self.coverShown, defaults.bool(forKey: "paywallCover") {
                    Self.coverShown = true
                    showing = true
                }
            }
            .fullScreenCover(isPresented: $showing) {
                PaywallView(placement: nil).presentationLanguage()
            }
    }
}
#endif
