import Foundation

/// Chosen focuses → key nutrients (onboarding v2 Stage 2): merge the focus
/// lists in the order the focuses were picked, drop duplicates, keep the
/// first five. Pure functions; persistence lives in `NutrientAccessPolicy`.
enum KeyNutrientMapper {
    static let maxFocuses = 3
    static let maxKeyNutrients = 5

    static func keyNutrientIDs(for focuses: [NutrientFocus]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for focus in focuses.prefix(maxFocuses) {
            for id in focus.nutrientIDs where NutrientCatalog.def(id) != nil && seen.insert(id).inserted {
                result.append(id)
            }
        }
        return Array(result.prefix(maxKeyNutrients))
    }

    /// Focuses to preselect from the diet answer: plant diets start with
    /// "Plant-based" ticked (the user can untick it).
    static func preselected(for diet: DietType?) -> [NutrientFocus] {
        switch diet {
        case .vegan, .vegetarian: return [.plantBased]
        default: return []
        }
    }
}
