import SwiftUI
import UIKit
#if canImport(RevenueCat)
import RevenueCat
#endif

/// Tells RevenueCat that our own paywall was shown — one event per showing
/// (`Purchases.trackCustomPaywallImpression`, checked against SDK 5.80.3).
///
/// A showing is one presentation: the sheet or cover the paywall sits in.
/// `onAppear` cannot count them — the same view can appear twice, and
/// SwiftUI may rebuild a sheet's content while it is up — so the paywall
/// carries a `PaywallImpressionProbe`, which reports the controller it is
/// presented in, and each controller is counted once. Closing the paywall
/// and opening it again is a new controller, however fast.
///
/// No offering is passed: the paywall always sells the current offering
/// (`RevenueCatPurchaseService.quotes`), which the SDK fills in itself.
/// Nothing is sent from Xcode previews, test hosts, debug-only paywalls
/// (`placement == nil`) or a debug launch that can open a paywall with no
/// tap.
@MainActor
enum PaywallImpressions {
    /// Presentations already counted. Weak: an entry goes with its sheet.
    private static let counted = NSHashTable<AnyObject>.weakObjects()

    static func shown(_ placement: PaywallPlacement, in presentation: AnyObject) {
        guard !counted.contains(presentation) else { return }
        counted.add(presentation)
        send(placement)
    }

    private static func send(_ placement: PaywallPlacement) {
        #if DEBUG
        print("[PaywallImpression] \(placement.rawValue)\(isMuted ? " (not sent)" : "")")
        #endif
        guard !isMuted else { return }
        #if canImport(RevenueCat)
        PurchasesBootstrap.configureIfNeeded()
        guard Purchases.isConfigured else { return }
        Purchases.shared.trackCustomPaywallImpression(
            CustomPaywallImpressionParams(paywallId: placement.rawValue))
        #endif
    }

    /// Not a person looking at a paywall.
    private static let isMuted: Bool = {
        let environment = ProcessInfo.processInfo.environment
        if environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return true }
        if environment["XCTestConfigurationFilePath"] != nil { return true }
        #if DEBUG
        // Screenshot runs: `-openPaywall` and `-mealsOpen` can open a paywall
        // with no tap, `-mockPaywallQuotes` fills it with made-up prices.
        let defaults = UserDefaults.standard
        if ["openPaywall", "mealsOpen", "mockPaywallQuotes"].contains(where: {
            defaults.object(forKey: $0) != nil
        }) { return true }
        #endif
        return false
    }()
}

/// Invisible view behind the paywall: once it is in a window it reports the
/// presentation it landed in (`PaywallImpressions.shown`).
struct PaywallImpressionProbe: UIViewRepresentable {
    let placement: PaywallPlacement?

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.placement = placement
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.placement = placement
    }

    final class ProbeView: UIView {
        var placement: PaywallPlacement?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, let placement else { return }
            PaywallImpressions.shown(placement, in: presentation ?? self)
        }

        /// The controller at the top of the presentation this view is in.
        private var presentation: UIViewController? {
            var responder = next
            while let current = responder, !(current is UIViewController) {
                responder = current.next
            }
            var controller = responder as? UIViewController
            while let parent = controller?.parent { controller = parent }
            return controller
        }
    }
}
