import Foundation

/// Whether the stored install stamp and weight anchor belong to this device.
/// The stamp lives in UserDefaults, which travel to a new iPhone with a
/// backup or a phone-to-phone transfer; the anchor lives in the device file
/// (`HealthDeviceData`), which backups leave out, and is reset with the stamp
/// all the same. Both mean something only where they were made.
enum HealthDeviceClaim: Equatable {
    case keep
    /// Nothing says whose they are (first launch, or an install from before
    /// the device was remembered): keep them and remember this device.
    case recordDevice
    /// Copied from another device: new stamp, no anchor.
    case startOver

    static func decide(storedDevice: String?, currentDevice: String?) -> HealthDeviceClaim {
        // Unknown right now (the system may return nil) — change nothing.
        guard let currentDevice else { return .keep }
        guard let storedDevice else { return .recordDevice }
        return storedDevice == currentDevice ? .keep : .startOver
    }
}
