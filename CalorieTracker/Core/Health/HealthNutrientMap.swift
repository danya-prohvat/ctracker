import Foundation
import HealthKit

/// The one table that says what the app's nutrition means in Apple Health:
/// app nutrient id (`NutrientCatalog`) → HealthKit dietary type. The unit is
/// not repeated here — it is the catalog's fixed unit, converted by
/// `NutrientUnit.healthUnit`, so a value is never scaled by hand.
///
/// Five catalog nutrients have no HealthKit type and are never written:
/// fluoride, trans fat, omega-3, omega-6 and choline (`unmappedIDs`). Omega-3
/// and omega-6 are deliberately NOT sent as "polyunsaturated fat": each is
/// only a part of it, so the Health total would be wrong.
enum HealthNutrientMap {
    static let energy = HKQuantityTypeIdentifier.dietaryEnergyConsumed
    static let protein = HKQuantityTypeIdentifier.dietaryProtein
    static let fat = HKQuantityTypeIdentifier.dietaryFatTotal
    static let carbs = HKQuantityTypeIdentifier.dietaryCarbohydrates

    static let nutrients: [String: HKQuantityTypeIdentifier] = [
        // Macrominerals
        "calcium": .dietaryCalcium,
        "phosphorus": .dietaryPhosphorus,
        "magnesium": .dietaryMagnesium,
        "sodium": .dietarySodium,
        "potassium": .dietaryPotassium,
        "chloride": .dietaryChloride,
        // Trace elements
        "iron": .dietaryIron,
        "zinc": .dietaryZinc,
        "copper": .dietaryCopper,
        "manganese": .dietaryManganese,
        "iodine": .dietaryIodine,
        "selenium": .dietarySelenium,
        "chromium": .dietaryChromium,
        "molybdenum": .dietaryMolybdenum,
        // Vitamins
        "vitaminA": .dietaryVitaminA,
        "vitaminC": .dietaryVitaminC,
        "vitaminD": .dietaryVitaminD,
        "vitaminE": .dietaryVitaminE,
        "vitaminK": .dietaryVitaminK,
        "vitaminB1": .dietaryThiamin,
        "vitaminB2": .dietaryRiboflavin,
        "vitaminB3": .dietaryNiacin,
        "vitaminB5": .dietaryPantothenicAcid,
        "vitaminB6": .dietaryVitaminB6,
        "vitaminB7": .dietaryBiotin,
        "vitaminB9": .dietaryFolate,
        "vitaminB12": .dietaryVitaminB12,
        // Other
        "fiber": .dietaryFiber,
        "sugar": .dietarySugar,
        "saturatedFat": .dietaryFatSaturated,
        "cholesterol": .dietaryCholesterol,
        "caffeine": .dietaryCaffeine,
    ]

    /// Catalog nutrients Apple Health has no type for.
    static var unmappedIDs: [String] {
        NutrientCatalog.all.map(\.id).filter { nutrients[$0] == nil }
    }

    /// Every dietary type the app may write: energy, the three macros and
    /// the mapped nutrients. Asked for in one go when sync is switched on, so
    /// tracking a new nutrient later never raises a second permission sheet.
    static let dietaryTypes: [HKQuantityType] = {
        let ids = [energy, protein, fat, carbs] + nutrients.values.sorted { $0.rawValue < $1.rawValue }
        return ids.map { HKQuantityType($0) }
    }()

    /// The unit the app writes a type in; nil for a type it never writes.
    static func unit(of type: HKQuantityTypeIdentifier) -> HKUnit? { units[type] }

    private static let units: [HKQuantityTypeIdentifier: HKUnit] = {
        var units: [HKQuantityTypeIdentifier: HKUnit] = [
            energy: .kilocalorie(), protein: .gram(), fat: .gram(), carbs: .gram(),
            .bodyMass: .gramUnit(with: .kilo),
        ]
        for (id, type) in nutrients {
            units[type] = NutrientCatalog.def(id)?.unit.healthUnit
        }
        return units
    }()
}

extension NutrientUnit {
    /// The catalog unit as a HealthKit unit — the only place app amounts are
    /// converted for Health.
    var healthUnit: HKUnit {
        switch self {
        case .g: return .gram()
        case .mg: return .gramUnit(with: .milli)
        case .mcg: return .gramUnit(with: .micro)
        }
    }
}
