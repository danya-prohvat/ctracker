import SwiftData

/// Schema v1. Additive changes (a new optional or defaulted property, a new
/// @Model) are made in place: SwiftData infers the lightweight migration, and
/// `Tools/upgrade-test.sh` proves a database from the released 1.0.2 still
/// opens. Only a non-lightweight change (rename, type change, data move)
/// needs a new `VersionedSchema` here + a stage in `AppMigrationPlan`.
enum AppSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Product.self, DiaryEntry.self, UserSettings.self,
         WeightEntry.self, DayActivity.self, SavedMeal.self]
    }
}

/// Single-version plan for now; future versions append their stages here.
enum AppMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [AppSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
