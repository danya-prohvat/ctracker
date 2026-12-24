import Foundation

/// This device's own copy of the in-app language choice: the `AppleLanguages`
/// key in the app's preferences. iOS starts the process in it, and through
/// `pickedCode` it serves everything baked outside the SwiftUI environment —
/// unit symbols, numbers and dates, sheets, the food database's names and
/// search index.
///
/// `UserSettings.languageCode` is the same choice in the synced store. The
/// picker writes both, but after a reinstall or on a second device the synced
/// one arrives alone: the interface was in the chosen language while
/// everything behind `pickedCode` stayed in the device's — English food
/// names and "g" on a Ukrainian screen, a Ukrainian search that found nothing
/// (fix 2026-12-24).
extension AppLanguage {
    private static let deviceKey = "AppleLanguages"

    /// How many times in this process the synced choice replaced the device's
    /// copy and the app language changed with it. `RootView` keys the tab
    /// content on it, so strings baked before the switch are baked again.
    @MainActor private(set) static var adoptions = 0

    /// The language everything outside the SwiftUI environment is served in
    /// right now — one of the app's localizations ("en", "uk", "pt-BR", …).
    static var servedCode: String {
        effectiveOverride(for: pickedCode) ?? Bundle.main.preferredLocalizations.first ?? "en"
    }

    /// The key as stored for this app alone — not the launch-argument domain
    /// and not the device-wide language list.
    static var storedLanguages: [String]? {
        Bundle.main.bundleIdentifier
            .flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
            .flatMap { $0[deviceKey] as? [String] }
    }

    /// Writes the device's copy. System (`nil`) removes the key — and with it
    /// a per-app language set in iOS Settings, which is the picker's intent.
    static func store(_ code: String?) {
        if let code {
            UserDefaults.standard.set([code], forKey: deviceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: deviceKey)
        }
    }

    /// Makes the synced choice this device's own, and returns it for
    /// `appLanguage(_:)`. Called from `RootView.body` on purpose: the key is
    /// written before any child view renders, so a string baked in the same
    /// pass in which the environment language changes already reads the new
    /// language — at launch and when an iCloud import lands mid-session.
    /// Call it only with the code of an existing settings row: "no row yet"
    /// is not a choice.
    ///
    /// - An explicit code replaces whatever the device holds, a per-app
    ///   language from iOS Settings included. A code this build has no
    ///   translation for (picked in a newer version elsewhere) is not
    ///   written: the process could not start in it.
    /// - System (`nil`) removes the key only when this app wrote it (the
    ///   picker here, or an earlier adoption): the language was returned to
    ///   System on another device. A per-app language from iOS Settings is
    ///   iOS's own and stays.
    /// - A run pinned by the `-AppleLanguages` launch argument writes nothing.
    @MainActor static func adoptSynced(_ code: String?) -> String? {
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        guard arguments[deviceKey] == nil else { return code }
        let before = servedCode
        if let code {
            guard storedLanguages != [code], Bundle.main.localizations.contains(code) else { return code }
            store(code)
        } else {
            guard writtenByApp else { return nil }
            store(nil)
        }
        if servedCode != before { adoptions += 1 }
        return code
    }

    /// The picker and `adoptSynced` store exactly one bare code (`["uk"]`);
    /// iOS stores a region-qualified list for a per-app language
    /// (`["ar-UA", "en-UA"]`).
    private static var writtenByApp: Bool {
        guard let stored = storedLanguages, stored.count == 1 else { return false }
        return Bundle.main.localizations.contains(stored[0])
    }
}
