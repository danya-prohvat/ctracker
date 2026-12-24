import Foundation

/// One weigh-in read from Apple Health (release 1.1) — a scale's or another
/// app's reading. Device-only (`HealthDeviceData`): never in the SwiftData
/// store, never in iCloud, never exported back to Health. One per local day,
/// written only by `WeightStore.logImported`.
struct ImportedWeighIn: Codable, Equatable, Identifiable {
    var id = UUID()
    /// Local calendar day, "yyyy-MM-dd" — the same key the diary uses.
    var dayKey: String
    /// When the reading was taken (the Health sample's start date).
    var loggedAt: Date
    /// Canonical kilograms.
    var weightKg: Double
    /// UUID of the Health sample: the same reading is never stored twice.
    var sampleID: String
}

/// The file `HealthDeviceData` keeps. Every field is optional, so a file
/// written by another version of the app still reads.
struct HealthDeviceFile: Codable {
    var activeKcalByDay: [String: Double]?
    var weighIns: [ImportedWeighIn]?
    /// An archived `HKQueryAnchor`.
    var weightAnchor: Data?

    /// Atomic, and out of backups: the file's folder carries the exclusion
    /// (an atomic write replaces the file and drops the file's own flag for
    /// a moment), and the file gets it again after every write.
    func write(to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self) else { return }
        let folder = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Self.excludeFromBackup(folder)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return }
        Self.excludeFromBackup(url)
    }

    private static func excludeFromBackup(_ url: URL) {
        var url = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}
