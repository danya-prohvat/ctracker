import Foundation

#if canImport(RevenueCat)
import RevenueCat

/// The backend's word on Pro for the Settings row (2026-12-24).
extension RevenueCatPurchaseService {
    /// A plain read of the customer info: no reconcile, no App Store.
    /// `.notStaleCachedOrFetched` — a cached answer only while it is fresh
    /// (minutes), otherwise a fetch, and no answer when that fetch fails;
    /// the default policy would hand back a stale "active" after expiry.
    func proBackendAnswer() async -> ProBackendAnswer? {
        guard Purchases.isConfigured else { return nil }
        await RevenueCatIdentity.identifyIfNeeded()
        guard let info = try? await Purchases.shared
            .customerInfo(fetchPolicy: .notStaleCachedOrFetched)
        else { return nil }
        return Self.proAnswer(from: info, now: Date())
    }

    static func proAnswer(from info: CustomerInfo, now: Date) -> ProBackendAnswer? {
        guard let entitlement = info.entitlements[PurchasesConfig.premiumEntitlementID],
              entitlement.isActive
        else { return .notEntitled }
        let ownsLifetime = info.nonSubscriptions.contains {
            PaywallPlan(productID: $0.productIdentifier) == .lifetime
        }
        let plan = PaywallPlan(productID: entitlement.productIdentifier)
        // No end date = bought once (or granted for good).
        guard !ownsLifetime, plan != .lifetime, let expires = entitlement.expirationDate
        else { return .entitled(.lifetime) }
        // The SDK calls a cached entitlement active for a while past its end
        // date; past that date only a fresh fetch can say what is true.
        guard expires > now else { return nil }
        if entitlement.periodType == .trial { return .entitled(.trial(endsAt: expires)) }
        return .entitled(entitlement.willRenew
            ? .subscribed(plan: plan, renewsAt: expires)
            : .cancelled(plan: plan, until: expires))
    }
}
#endif
