import SwiftUI

/// Health focuses of the "What matters to you?" step (onboarding v2 Stage 2,
/// 2026-11-13). Each maps to catalog nutrient ids; `KeyNutrientMapper` merges
/// the chosen focuses into the user's key nutrients. Raw values persist in
/// `UserSettings.profileFocuses` — never rename a case.
enum NutrientFocus: String, CaseIterable, Identifiable {
    case energy
    case sport
    case plantBased
    case heart
    case sleep
    case skinHair
    case bones

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .energy: return "Energy"
        case .sport: return "Sport & recovery"
        case .plantBased: return "Plant-based"
        case .heart: return "Heart"
        case .sleep: return "Sleep"
        case .skinHair: return "Skin & hair"
        case .bones: return "Bones"
        }
    }

    /// One-line benefit under the name — informational wording only.
    var benefit: LocalizedStringKey {
        switch self {
        case .energy: return "Feel less tired during the day"
        case .sport: return "Support training and recovery"
        case .plantBased: return "Cover what plant diets often miss"
        case .heart: return "Keep an eye on salt and fats"
        case .sleep: return "Nutrients linked to rest"
        case .skinHair: return "Vitamins for skin and hair"
        case .bones: return "Calcium, D and K"
        }
    }

    var icon: String {
        switch self {
        case .energy: return "bolt.fill"
        case .sport: return "figure.run"
        case .plantBased: return "leaf.fill"
        case .heart: return "heart.fill"
        case .sleep: return "moon.zzz.fill"
        case .skinHair: return "sparkles"
        case .bones: return "figure.stand"
        }
    }

    /// Catalog ids in priority order (the first ones win the 5-nutrient cap).
    var nutrientIDs: [String] {
        switch self {
        case .energy: return ["iron", "vitaminB12", "magnesium"]
        case .sport: return ["magnesium", "potassium", "calcium"]
        case .plantBased: return ["vitaminB12", "iron", "zinc", "calcium", "omega3"]
        case .heart: return ["potassium", "sodium", "fiber", "saturatedFat"]
        case .sleep: return ["magnesium", "calcium", "vitaminD"]
        case .skinHair: return ["vitaminC", "vitaminA", "vitaminE", "zinc"]
        case .bones: return ["calcium", "vitaminD", "vitaminK"]
        }
    }
}
