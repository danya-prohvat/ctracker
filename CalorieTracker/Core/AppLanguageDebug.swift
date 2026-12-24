#if DEBUG
import Foundation
import SwiftData

/// `-debugSyncedLanguage uk` (or `system`): four seconds after launch the
/// language setting changes the way an iCloud import changes it — in the
/// store, from another context, without this device's `AppleLanguages`.
/// Simulators have no iCloud account, so this is the way to watch the app
/// take a language over mid-session (`AppLanguage.adoptSynced`).
enum AppLanguageDebug {
    static func changeSyncedLanguageIfRequested(in container: ModelContainer) {
        guard let code = UserDefaults.standard.string(forKey: "debugSyncedLanguage") else { return }
        Task.detached {
            try? await Task.sleep(for: .seconds(4))
            let context = ModelContext(container)
            guard let settings = try? context.fetch(FetchDescriptor<UserSettings>()).first else { return }
            settings.languageCode = code == "system" ? nil : code
            try? context.save()
        }
    }
}
#endif
