import Foundation

/// Single source of truth for who may track which nutrient (onboarding v2
/// Stage 2, 2026-11-13). Free tier = the four staples (`PremiumGate.
/// freeNutrientIDs`) plus the FIRST key nutrient outside them ("free key
/// nutrient"); the other key nutrients are a visible-but-locked teaser;
/// premium has everything. Enabling always goes through the nutrient
/// tracking log, so past days are never rewritten (spec §2.1).
enum NutrientAccessPolicy {
    enum Access {
        /// Tracked / trackable: free staple, free key nutrient, or premium.
        case unlocked
        /// A key nutrient the free tier shows blurred with a lock.
        case teaser
        /// A regular premium nutrient.
        case locked
    }

    /// The first key nutrient that isn't a free staple; nil when every key
    /// nutrient already is one (then the free tier gets nothing extra).
    static func freeKeyNutrientID(keyNutrientIDs: [String]) -> String? {
        keyNutrientIDs.first { !PremiumGate.freeNutrientIDs.contains($0) }
    }

    /// Key nutrients only Premium tracks — the ones a paywall may promise.
    /// The staples and the free key nutrient are left out: selling "Track
    /// Iron" right after the plan marked Iron "Free" is a false promise.
    static func premiumKeyNutrientIDs(keyNutrientIDs: [String]) -> [String] {
        let freeKey = freeKeyNutrientID(keyNutrientIDs: keyNutrientIDs)
        return keyNutrientIDs.filter { !PremiumGate.freeNutrientIDs.contains($0) && $0 != freeKey }
    }

    /// Nutrients a free user may enable: staples + the free key nutrient.
    static func freeSet(settings: UserSettings) -> Set<String> {
        var set = PremiumGate.freeNutrientIDs
        if let free = freeKeyNutrientID(keyNutrientIDs: settings.keyNutrientIDs) {
            set.insert(free)
        }
        return set
    }

    static func isUnlocked(_ nutrientID: String, settings: UserSettings) -> Bool {
        PremiumGate.isPremium(settings: settings) || freeSet(settings: settings).contains(nutrientID)
    }

    static func access(_ nutrientID: String, settings: UserSettings) -> Access {
        if isUnlocked(nutrientID, settings: settings) { return .unlocked }
        return settings.keyNutrientIDs.contains(nutrientID) ? .teaser : .locked
    }

    /// Key nutrients the current tier shows locked (free users only).
    static func teaserNutrientIDs(settings: UserSettings) -> [String] {
        settings.keyNutrientIDs.filter { access($0, settings: settings) == .teaser }
    }

    /// Persist the chosen focuses, recompute the key nutrients and enable
    /// what the tier allows — from today forward. A previous free key
    /// nutrient that is no longer free switches off the same way.
    static func saveFocuses(_ focuses: [NutrientFocus], settings: UserSettings) {
        let previousFreeKey = freeKeyNutrientID(keyNutrientIDs: settings.keyNutrientIDs)
        settings.profileFocuses = focuses.map(\.rawValue)
        settings.keyNutrientIDs = KeyNutrientMapper.keyNutrientIDs(for: focuses)
        enableKeyNutrients(settings: settings, retiring: previousFreeKey)
    }

    /// Premium → every key nutrient on; free → the free key nutrient on (and
    /// `retiring`, if given and no longer free, off). Baseline first, then
    /// one log point for today, exactly like a manual toggle.
    static func enableKeyNutrients(settings: UserSettings, retiring previousFreeKey: String? = nil) {
        let premium = PremiumGate.isPremium(settings: settings)
        let allowed = premium
            ? settings.keyNutrientIDs
            : [freeKeyNutrientID(keyNutrientIDs: settings.keyNutrientIDs)].compactMap { $0 }
        var enabled = Set(settings.enabledNutrients)
        var changed = false
        if !premium, let previousFreeKey, enabled.contains(previousFreeKey),
           !freeSet(settings: settings).contains(previousFreeKey) {
            enabled.remove(previousFreeKey)
            changed = true
        }
        for id in allowed where !enabled.contains(id) {
            enabled.insert(id)
            changed = true
        }
        guard changed else { return }
        settings.ensureNutrientTrackingBaseline()
        settings.enabledNutrients = NutrientCatalog.all.map(\.id).filter { enabled.contains($0) }
        settings.recordNutrientTrackingChange()
    }
}
