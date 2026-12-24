import Foundation

/// What a person has of Pro, as the Settings row shows it (owner's
/// requirement 2026-12-24). Where this type is optional, nil means "not known
/// yet" — the row stays hidden rather than offer Pro to someone who has paid.
enum ProStatus: Equatable {
    /// Not Pro. `trialAvailable`: the store confirmed a free trial this
    /// person may still take (never assumed, see `PaywallPlanQuote.trialDays`).
    case free(trialAvailable: Bool)
    /// A free trial is running, cancelled or not.
    case trial(endsAt: Date)
    /// A subscription that will renew. `plan` is nil for a product this app
    /// does not know by name.
    case subscribed(plan: PaywallPlan?, renewsAt: Date)
    /// Cancelled, paid until `until`.
    case cancelled(plan: PaywallPlan?, until: Date)
    /// The one-time purchase. Wins over any subscription held with it.
    case lifetime

    var isPro: Bool {
        if case .free = self { return false }
        return true
    }

    /// When what this status reports runs out; nil for free and Lifetime.
    var endDate: Date? {
        switch self {
        case .trial(let date), .subscribed(_, let date), .cancelled(_, let date): return date
        case .free, .lifetime: return nil
        }
    }
}

/// The billing backend's word on Pro — the fallback for Pro that no
/// transaction on this device backs (a promotional grant, a purchase made
/// under another Apple Account, the first minutes after a reinstall).
enum ProBackendAnswer: Equatable {
    case notEntitled
    case entitled(ProStatus)
}

extension PaywallPlan {
    /// The plan a store product stands for, read from the end of its
    /// identifier: `com.calorietracker.pro.yearly`, RevenueCat's promotional
    /// `rc_promo_…_monthly`. Nil for anything else.
    init?(productID: String) {
        let id = productID.lowercased()
        guard let plan = PaywallPlan.allCases.first(where: { id.hasSuffix($0.rawValue) })
        else { return nil }
        self = plan
    }
}

#if DEBUG
/// `-debugProStatus <state>`: forces what the Settings Pro row shows, so
/// every state can be looked at without a store. States: `tryFree`, `unlock`,
/// `trial` (2 days left), `trialTomorrow`, `trialToday`, `weekly`, `monthly`,
/// `yearly`, `cancelled` (monthly), `lifetime`, `unknown` (row hidden).
enum ProStatusDebug {
    /// nil = no argument; `.some(nil)` = the "unknown" state.
    static var forced: ProStatus?? {
        guard let name = UserDefaults.standard.string(forKey: "debugProStatus") else { return nil }
        switch name {
        case "tryFree": return .free(trialAvailable: true)
        case "unlock": return .free(trialAvailable: false)
        case "trial": return .trial(endsAt: date(.day, 2))
        case "trialTomorrow": return .trial(endsAt: date(.day, 1))
        case "trialToday": return .trial(endsAt: Date())
        case "weekly": return .subscribed(plan: .weekly, renewsAt: date(.day, 5))
        case "monthly": return .subscribed(plan: .monthly, renewsAt: date(.month, 1))
        case "yearly": return .subscribed(plan: .yearly, renewsAt: date(.year, 1))
        case "cancelled": return .cancelled(plan: .monthly, until: date(.day, 19))
        case "lifetime": return .lifetime
        default: return .some(nil)
        }
    }

    private static func date(_ unit: Calendar.Component, _ value: Int) -> Date {
        Calendar.current.date(byAdding: unit, value: value, to: Date()) ?? Date()
    }
}
#endif
