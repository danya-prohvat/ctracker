import SwiftData

/// Apple Health sync (release 1.1) — placeholder so the rest of the app can
/// call it; the real implementation replaces this file.
@MainActor
enum HealthSync {
    /// Called once at launch: start listening to `DataEvents`.
    static func start() {}

    /// Called on every scene activation: pull today's active energy and new
    /// weigh-ins from Apple Health when the user connected it.
    static func appBecameActive(in context: ModelContext) {}
}
