import SwiftData

/// Schema v1. Additive changes (a new optional or defaulted property, a new
/// @Model) are made in place: SwiftData infers the lightweight migration, and
/// `Tools/upgrade-test.sh` proves a database from the released 1.0.2 still
/// opens. Only a non-lightweight change (rename, type change, data move)
/// needs a new `VersionedSchema` here + a stage in `AppMigrationPlan`.
///
/// Only what the person entered in the app belongs here: this store is
/// CloudKit-backed while iCloud sync is on. What is read from Apple Health
/// is kept outside SwiftData, in `HealthDeviceData`.
enum AppSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Product.self, DiaryEntry.self, UserSettings.self, WeightEntry.self, SavedMeal.self]
    }
}

/// Single-version plan for now; future versions append their stages here.
enum AppMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [AppSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
