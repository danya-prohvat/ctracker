import Foundation

/// When a value read from Apple Health may be stored in the app.
enum HealthImportRule {
    /// A weigh-in the app already holds for the reading's day.
    struct StoredWeight {
        /// Nil = typed by the person in the app (`WeightEntry`); otherwise
        /// the sample an `ImportedWeighIn` was read from.
        let healthSampleID: String?
        let loggedAt: Date
    }

    /// What the person typed is never replaced by an import: a reading fills
    /// a day without weigh-ins, or updates one that came from Health itself
    /// (there the later reading of the day wins). `stored` holds every
    /// weigh-in of the day, of both kinds — iCloud can leave typed twins
    /// until they are merged.
    static func takesWeight(sampleID: String, date: Date, stored: [StoredWeight]) -> Bool {
        stored.allSatisfy {
            $0.healthSampleID != nil && $0.healthSampleID != sampleID && date > $0.loggedAt
        }
    }

    /// Active energy never lowers what a day already has: a budget the day
    /// was already given is not taken back.
    /// `ActivityStore` keeps whole calories, so whole calories are compared.
    static func takesActivity(kcal: Double, stored: Double) -> Bool {
        kcal.rounded() > stored
    }
}
