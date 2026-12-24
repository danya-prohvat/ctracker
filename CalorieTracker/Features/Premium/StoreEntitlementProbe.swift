import StoreKit

/// Prompt-free answer to "does this Apple Account own one of our products?"
/// straight from StoreKit 2 (fixed 2026-10-15).
///
/// `Transaction.currentEntitlements` is served from the device's StoreKit
/// cache and never asks the user to sign in. That matters for the reconcile
/// step: RevenueCat's `syncPurchases()` posts the AppTransaction when the
/// device holds no transaction, and fetching that from the App Store pops the
/// "Apple Account Sign-In Requested" sheet — in TestFlight for a sandbox
/// account — on every activation while the local premium flag disagrees with
/// the backend. Asking StoreKit first keeps that call to devices that really
/// have something to sync.
enum StoreEntitlementProbe {
    /// True when at least one verified, non-revoked current entitlement
    /// exists (auto-renewable subscription or the Lifetime non-consumable).
    static func hasAnyCurrentEntitlement() async -> Bool {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil
            else { continue }
            return true
        }
        return false
    }

    /// What this Apple Account holds right now, for the Settings Pro row
    /// (2026-12-24): Lifetime wins; otherwise the subscription that runs
    /// longest, with its renewal state — a cancel made in the manage sheet
    /// shows here at once. Nil when the device knows of nothing, which is
    /// also the answer right after a reinstall or while signed out, so nil
    /// alone never means "free". Local, never prompts.
    static func proStatus() async -> ProStatus? {
        var subscription: Transaction?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil
            else { continue }
            switch transaction.productType {
            case .nonConsumable:
                return .lifetime
            case .autoRenewable:
                let known = subscription?.expirationDate ?? .distantPast
                if (transaction.expirationDate ?? .distantPast) >= known {
                    subscription = transaction
                }
            default:
                continue
            }
        }
        guard let subscription, let expires = subscription.expirationDate else { return nil }
        if isFreeTrial(subscription) { return .trial(endsAt: expires) }
        let plan = PaywallPlan(productID: subscription.productID)
        // An unreadable renewal state counts as "renews": the default for a
        // subscription, and the row never claims a cancellation by guesswork.
        guard let status = await subscription.subscriptionStatus,
              case .verified(let renewal) = status.renewalInfo
        else { return .subscribed(plan: plan, renewsAt: expires) }
        return renewal.willAutoRenew
            ? .subscribed(plan: plan, renewsAt: renewal.renewalDate ?? renewal.gracePeriodExpirationDate ?? expires)
            : .cancelled(plan: plan, until: expires)
    }

    /// The transaction is the free-trial period of an introductory offer.
    private static func isFreeTrial(_ transaction: Transaction) -> Bool {
        if #available(iOS 17.2, *) {
            return transaction.offer?.type == .introductory
                && transaction.offer?.paymentMode == .freeTrial
        }
        return transaction.offerType == .introductory
            && transaction.offerPaymentModeStringRepresentation == "FREE_TRIAL"
    }
}
