import Foundation
import HealthKit
import Observation

/// What this device read from Apple Health: active energy per day, the
/// weigh-ins other sources wrote, and where the weigh-in import stopped.
///
/// None of it is in the SwiftData store. That store is CloudKit-backed while
/// iCloud sync is on, and what is read from Health must stay on the device
/// (App Review guideline 5.1.3(ii), user decision 2026-12-24). It lives in
/// one JSON file in Application Support that is left out of backups — an
/// iCloud backup is iCloud too. A missing or unreadable file is an empty
/// store: everything here can be read from Health again.
///
/// The anchor is kept with the weigh-ins it accounts for, so the two are
/// lost or kept together: weigh-ins without their anchor are imported again,
/// an anchor without its weigh-ins would hide them for good.
///
/// `ActivityStore` and `WeightStore` are the only writers and the API the
/// rest of the app calls. A view that reads through them inside `body` is
/// re-rendered by Observation when the data changes; a view that only needs
/// to know that something changed watches `revision`.
@MainActor
@Observable
final class HealthDeviceData {
    static let shared = HealthDeviceData(fileURL: runsInPreview ? nil : defaultFileURL)

    private var activeKcalByDay: [String: Double] = [:]
    private var weighInsByDay: [String: ImportedWeighIn] = [:]
    @ObservationIgnored private var anchorData: Data?
    /// Grows with every change to the activity or the weigh-ins.
    private(set) var revision = 0

    /// Nil = memory only (Xcode previews must not write the app's file).
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var needsWrite = false
    @ObservationIgnored private var writeScheduled = false

    init(fileURL: URL?) {
        self.fileURL = fileURL
        guard let fileURL, let data = try? Data(contentsOf: fileURL),
              let file = try? JSONDecoder().decode(HealthDeviceFile.self, from: data) else { return }
        activeKcalByDay = file.activeKcalByDay ?? [:]
        for reading in file.weighIns ?? [] { weighInsByDay[reading.dayKey] = reading }
        anchorData = file.weightAnchor
    }

    // MARK: - Activity

    func activeKcal(on dayKey: String) -> Double { activeKcalByDay[dayKey] ?? 0 }

    /// Inclusive range of day keys (they compare as strings).
    func activeKcalByDay(from startKey: String, to endKey: String) -> [String: Double] {
        activeKcalByDay.filter { $0.key >= startKey && $0.key <= endKey }
    }

    /// Zero removes the day.
    func setActiveKcal(_ kcal: Double, on dayKey: String) {
        guard activeKcal(on: dayKey) != kcal else { return }
        activeKcalByDay[dayKey] = kcal > 0 ? kcal : nil
        changed()
    }

    func removeAllActivity() {
        guard !activeKcalByDay.isEmpty else { return }
        activeKcalByDay = [:]
        changed()
    }

    // MARK: - Weigh-ins read from Health (one per day)

    var importedWeighIns: [ImportedWeighIn] { Array(weighInsByDay.values) }

    func importedWeighIn(on dayKey: String) -> ImportedWeighIn? { weighInsByDay[dayKey] }

    /// Replaces the reading of its day.
    func setImportedWeighIn(_ reading: ImportedWeighIn) {
        guard weighInsByDay[reading.dayKey] != reading else { return }
        weighInsByDay[reading.dayKey] = reading
        changed()
    }

    func removeImportedWeighIn(on dayKey: String) {
        guard weighInsByDay.removeValue(forKey: dayKey) != nil else { return }
        changed()
    }

    /// The anchor stays: without it the next import would bring every
    /// weigh-in back.
    func removeAllImportedWeighIns() {
        guard !weighInsByDay.isEmpty else { return }
        weighInsByDay = [:]
        changed()
    }

    // MARK: - Import anchor

    /// Where the last body-mass import stopped (`HKAnchoredObjectQuery`).
    /// Kept across sync off/on, so weigh-ins taken while it was off arrive.
    var weightAnchor: HKQueryAnchor? {
        get {
            anchorData.flatMap {
                try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0)
            }
        }
        set {
            let data = newValue.flatMap {
                try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true)
            }
            guard data != anchorData else { return }
            anchorData = data
            scheduleWrite()
        }
    }

    // MARK: - File

    private func changed() {
        revision += 1
        scheduleWrite()
    }

    /// One write for all the changes of a main-actor turn: a first weigh-in
    /// import can bring years of days, and the anchor that follows them
    /// lands in the same file write as the last of them.
    private func scheduleWrite() {
        needsWrite = true
        guard fileURL != nil, !writeScheduled else { return }
        writeScheduled = true
        Task { @MainActor in self.flush() }
    }

    private func flush() {
        writeScheduled = false
        guard needsWrite, let fileURL else { return }
        needsWrite = false
        let file = HealthDeviceFile(
            activeKcalByDay: activeKcalByDay,
            weighIns: weighInsByDay.values.sorted { $0.dayKey < $1.dayKey },
            weightAnchor: anchorData
        )
        file.write(to: fileURL)
    }

    private static var runsInPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private static var defaultFileURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "DeviceOnly", directoryHint: .isDirectory)
            .appending(path: "HealthDeviceData.json")
    }
}
