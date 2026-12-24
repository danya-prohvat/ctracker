import Foundation
import Observation

/// The last known Pro status, kept for the life of the process so the
/// Settings row is already there when the tab opens and keeps what it showed
/// while a refresh runs (no flicker).
///
/// Two sources, in this order:
/// 1. The device — StoreKit 2's current entitlements and renewal state
///    (`StoreEntitlementProbe.proStatus`): local, never asks to sign in, and
///    the first to know about a cancel made in the manage sheet.
/// 2. The billing backend (`PurchaseService.proBackendAnswer`) for Pro that no
///    transaction on this device backs.
///
/// The upsell needs BOTH to say "nothing here" in this run, with the stored
/// flag off as well: right after a reinstall that flag is false until iCloud
/// and the store catch up. The flag on with no details from either source is
/// "unknown" too. Nothing here syncs or restores purchases — that only
/// happens on a Restore tap (see "Чесний reconcile" in CLAUDE.md).
@MainActor
@Observable
final class ProStatusCenter {
    static let shared = ProStatusCenter()

    /// nil = unknown, the row is hidden.
    private(set) var status: ProStatus?

    /// The backend's last answer in this run; a failed request (offline)
    /// leaves it as it was.
    @ObservationIgnored private var lastAnswer: ProBackendAnswer?
    @ObservationIgnored private var pending: UserSettings?
    @ObservationIgnored private var isRunning = false

    /// Re-reads the status. Returns at once; calls that arrive while a pass
    /// runs fold into one more pass after it. Deliberately not tied to the
    /// caller's task: a cancelled `for await` over the entitlements would
    /// read as "owns nothing". `backend`: an answer the caller already holds
    /// (every reconciled verdict passes its own).
    func refresh(settings: UserSettings, backend: ProBackendAnswer? = nil) {
        if let backend { lastAnswer = backend }
        pending = settings
        guard !isRunning else { return }
        isRunning = true
        Task {
            while let settings = pending {
                pending = nil
                let resolved = await resolve(settings)
                if status != resolved { status = resolved }
            }
            isRunning = false
        }
    }

    private func resolve(_ settings: UserSettings) async -> ProStatus? {
        #if DEBUG
        if let forced = ProStatusDebug.forced { return forced }
        #endif
        if let owned = await StoreEntitlementProbe.proStatus() {
            // Lifetime held elsewhere (another Apple Account, a grant) still
            // wins over a subscription on this device.
            return lastAnswer == .entitled(.lifetime) ? .lifetime : owned
        }
        if let answer = await PurchaseServices.make(settings: settings).proBackendAnswer() {
            lastAnswer = answer
        }
        switch lastAnswer {
        case .entitled(let status):
            // An answer remembered from earlier in this run says nothing once
            // its own date has passed and no fresh one came (offline): the
            // row hides rather than read "Ends today" for a trial that ended.
            if let end = status.endDate, end <= Date() { return nil }
            return status
        case .notEntitled where !PremiumGate.isPremium(settings: settings):
            return .free(trialAvailable: await trialAvailable(settings))
        default:
            return nil
        }
    }

    /// Whether the paywall has a free trial for this person. Waits for the
    /// store quotes first, so the badge never turns from "Unlock" into
    /// "Try free" a moment after the row appears. Quotes cached while Pro was
    /// on predate the trial that has just been used, so they are asked again.
    private func trialAvailable(_ settings: UserSettings) async -> Bool {
        if status?.isPro == true {
            _ = await PaywallQuotesCache.load(settings: settings)
        } else {
            await PaywallQuotesCache.prefetch(settings: settings)
        }
        return PaywallQuotesCache.cached?.values.contains { $0.trialDays != nil } == true
    }
}
