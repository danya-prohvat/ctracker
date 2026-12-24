import Foundation

/// When a value read from Apple Health may be stored in the app.
enum HealthImportRule {
    /// A weigh-in the app already holds for the reading's day.
    struct StoredWeight {
        /// Nil = typed by the person in the app.
        let healthSampleID: String?
        let loggedAt: Date
    }

    /// What the person typed is never replaced by an import: a reading fills
    /// a day without weigh-ins, or updates one that came from Health itself
    /// (there the later reading of the day wins). `stored` holds every
    /// weigh-in of the day — iCloud can leave twins until they are merged.
    static func takesWeight(sampleID: String, date: Date, stored: [StoredWeight]) -> Bool {
        stored.allSatisfy {
            $0.healthSampleID != nil && $0.healthSampleID != sampleID && date > $0.loggedAt
        }
    }

    /// Active energy never lowers what a day already has: another device may
    /// have read more than this one's Health has received so far.
    /// `ActivityStore` keeps whole calories, so whole calories are compared.
    static func takesActivity(kcal: Double, stored: Double) -> Bool {
        kcal.rounded() > stored
    }
}
