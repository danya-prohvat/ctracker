import SwiftUI

/// In-app language override (Settings → General → Language).
///
/// The picker stores the choice in `UserSettings.languageCode` and writes
/// `AppleLanguages`, which re-languages the whole process on the NEXT launch
/// (`String(localized:)`, notification texts, `Locale.current`). For the
/// current session `appLanguage(_:)` pushes the locale and layout direction
/// into the SwiftUI environment, so every `Text` switches immediately.
enum AppLanguage {
    /// Bundle that serves `String(localized:)` lookups in the chosen language
    /// before the process itself restarts into it. Needed wherever strings are
    /// baked outside the SwiftUI environment — notification texts are built at
    /// scheduling time. Resolves the System case too, so picking System after
    /// an explicit language reschedules notifications in the device language.
    static func bundle(for code: String?) -> Bundle {
        guard let code = effectiveOverride(for: code),
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return .main }
        return bundle
    }

    /// Same bundle for `String(localized:)` call sites that cannot reach
    /// `UserSettings` (unit symbols, enum state names, purchase errors —
    /// values baked as `String`, which the SwiftUI environment locale does
    /// not re-resolve). Reads the app-domain `AppleLanguages` override that
    /// the language picker writes together with `settings.languageCode`; a
    /// choice that arrived through iCloud alone is copied into it by
    /// `adoptSynced`, so the two do not diverge. System (no override)
    /// resolves the stale-process case exactly like `effectiveOverride(nil)`.
    static var current: Bundle {
        bundle(for: pickedCode)
    }

    /// Locale for values formatted outside the SwiftUI environment — numbers
    /// (`Format`), date strings built with `.formatted()`, weekday symbols.
    /// `Locale.current` is frozen at process launch, so without this a month
    /// name or a grouping separator stayed in the previous language until
    /// restart (fix 2026-09-29). Same value `appLanguage(_:)` pushes into the
    /// environment, so baked strings and `Text` never disagree.
    static var locale: Locale {
        westernDigits(effectiveOverride(for: pickedCode).map(overrideLocale) ?? .current)
    }

    /// Locale for a language override. A language chosen in the app's own
    /// picker keeps the bare locale ("en" = that language's own formats, not
    /// the device's — the standing rule). A per-app language set in iOS
    /// Settings (or a launch argument) has no `languageCode`, so the root
    /// screens run on the inherited `Locale.current` — that language with the
    /// device's region and clock — while sheets and baked strings got a bare
    /// `Locale("en")`: "2:00 PM" and "Dec 14–20" next to "14:00" and
    /// "14–20 Dec" on a British iPhone (fix 2026-12-24). There the override
    /// is `Locale.current` too, once the process runs in that language.
    static func overrideLocale(_ code: String) -> Locale {
        let current = Locale.current
        guard !pickedInApp(code),
              code == Bundle.main.preferredLocalizations.first,
              current.language.languageCode == Locale.Language(identifier: code).languageCode
        else { return Locale(identifier: code) }
        return current
    }

    /// The in-app picker (and `adoptSynced`) stores exactly `[code]` in the
    /// app's own domain; iOS stores a region-qualified list
    /// (`["en-GB", "uk-GB"]`), and a launch argument lives in the argument
    /// domain.
    private static func pickedInApp(_ code: String) -> Bool {
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        guard arguments["AppleLanguages"] == nil else { return false }
        return storedLanguages == [code]
    }

    /// The same locale with Western digits (0–9). Arabic and Bengali locales
    /// format numbers with their own digits by default — always for a device
    /// set to ar-SA / ar-EG / bn-BD, and for a bare "ar" on iOS 17 — while
    /// the app's translations write 0–9, so one line mixed two digit sets.
    /// A locale that already uses Western digits is returned untouched.
    static func westernDigits(_ locale: Locale) -> Locale {
        let western = Locale.NumberingSystem("latn")
        guard locale.numberingSystem != western else { return locale }
        var components = Locale.Components(locale: locale)
        components.numberingSystem = western
        return Locale(components: components)
    }

    /// The app-domain `AppleLanguages` override, matched to one of the app's
    /// localizations (nil = none). Written by the in-app picker (`["ar"]`,
    /// mirrored in `UserSettings.languageCode`; `adoptSynced` writes the same
    /// when that setting arrives from another device) OR by iOS itself when the user
    /// sets a per-app language in Settings → Apps → Calorie Tracker → Language
    /// (`["ar-UA", "en-UA", …]`, no `languageCode`). Call sites without a model
    /// context and presentation roots re-apply it (see `presentationLanguage()`).
    /// Matching through `Bundle.preferredLocalizations` folds "ar-UA" → "ar",
    /// so `bundle(for:)` finds the lproj (fix 2026-10-14).
    static var pickedCode: String? {
        guard let list = appDomainLanguages, !list.isEmpty else { return nil }
        return Bundle.preferredLocalizations(from: Bundle.main.localizations,
                                             forPreferences: list).first
    }

    /// Raw app-domain `AppleLanguages`: the launch-argument domain first
    /// (`-AppleLanguages (ar)` from a scheme or devicectl, DEBUG testing),
    /// then the persistent app domain (picker / iOS per-app language).
    private static var appDomainLanguages: [String]? {
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        return arguments["AppleLanguages"] as? [String] ?? storedLanguages
    }

    static func isRTL(_ code: String) -> Bool {
        Locale.Language(identifier: code).characterDirection == .rightToLeft
    }

    /// The code to override the environment with. An explicit choice wins
    /// as-is; for System (`nil`) the language the process SHOULD run in is
    /// applied — but only while the process still runs in a different one (it
    /// was launched under a since-removed `AppleLanguages` override, which
    /// keeps serving old strings until relaunch — fix 2026-09-08: picking
    /// System used to be a silent no-op until restart). The reference is the
    /// app-domain `AppleLanguages` when present (iOS per-app language, launch
    /// argument), else the device language — fix 2026-10-14: comparing against
    /// the device language alone treated a per-app Arabic launch on an English
    /// iPhone as "stale" and forced the UI back to English/LTR. On a launch
    /// already in the right language this returns `nil`, keeping the native
    /// no-override behavior (full region-aware locale).
    static func effectiveOverride(for code: String?) -> String? {
        if let code { return code }
        guard let target = pickedCode ?? systemLanguageCode,
              target != Bundle.main.preferredLocalizations.first else { return nil }
        return target
    }

    /// The device's preferred language among the app's localizations, read
    /// from the GLOBAL preferences domain — unlike `Locale.current`, this is
    /// not masked by the app's own `AppleLanguages` override and not frozen
    /// at process launch. `Bundle.preferredLocalizations` handles fallback
    /// matching ("en-UA" → "en"). On iOS 26 the direct read of the global
    /// domain comes back empty for the app, and System then did nothing until
    /// a restart; the any-application search list still answers (fix
    /// 2026-12-24). It is only asked while the app has no key of its own.
    private static var systemLanguageCode: String? {
        let key = "AppleLanguages" as CFString
        let direct = CFPreferencesCopyValue(key, kCFPreferencesAnyApplication,
                                            kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        guard let global = (direct ?? CFPreferencesCopyAppValue(key, kCFPreferencesAnyApplication)) as? [String],
              !global.isEmpty else { return nil }
        return Bundle.preferredLocalizations(from: Bundle.main.localizations,
                                             forPreferences: global).first
    }
}

/// Single-branch override: an `if/else` around `self` gave the two cases
/// different view identities, so System ↔ language flips rebuilt the whole
/// tree — state reset, animations cut (fix 2026-10-09). With no override the
/// inherited values are written back unchanged.
private struct AppLanguageModifier: ViewModifier {
    let code: String?
    @Environment(\.locale) private var inheritedLocale
    @Environment(\.layoutDirection) private var inheritedDirection

    func body(content: Content) -> some View {
        let override = AppLanguage.effectiveOverride(for: code)
        content
            .environment(\.locale, AppLanguage.westernDigits(
                override.map(AppLanguage.overrideLocale) ?? inheritedLocale))
            .environment(\.layoutDirection, override.map(direction) ?? inheritedDirection)
    }

    private func direction(_ code: String) -> LayoutDirection {
        AppLanguage.isRTL(code) ? .rightToLeft : .leftToRight
    }
}

extension View {
    /// Applies the stored language override immediately. For System the
    /// device language is applied only when the process language is stale
    /// (see `AppLanguage.effectiveOverride`).
    func appLanguage(_ code: String?) -> some View {
        modifier(AppLanguageModifier(code: code))
    }

    /// Re-applies the override at the root of a sheet / full-screen cover.
    /// A presented hosting controller inherits the environment `locale`, but
    /// takes its `layoutDirection` from UIKit — i.e. the PROCESS language —
    /// so with Arabic picked in an English-launched app every modal came up
    /// LTR (and vice versa after a relaunch; fix 2026-10-09). Every
    /// `.sheet`/`.fullScreenCover` content must start with this.
    func presentationLanguage() -> some View {
        appLanguage(AppLanguage.pickedCode)
    }
}
