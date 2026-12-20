import SwiftUI

/// Answer types of the goal calculator and the onboarding quiz. Raw values
/// persist in the body profile (`UserSettings.profile*`) — never rename a case.

enum CalcSex: String, CaseIterable, Identifiable {
    case female
    case male
    case unspecified

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .female: return "Female"
        case .male: return "Male"
        case .unspecified: return "Prefer not to say"
        }
    }
}

enum CalcActivity: String, CaseIterable, Identifiable {
    case sedentary
    case light
    case moderate
    case intense

    var id: String { rawValue }

    /// TDEE multiplier applied over BMR.
    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .intense: return 1.725
        }
    }

    /// Short card title.
    var label: LocalizedStringKey {
        switch self {
        case .sedentary: return "Sedentary"
        case .light: return "Lightly active"
        case .moderate: return "Active"
        case .intense: return "Very active"
        }
    }

    /// Plain-life description shown on the onboarding cards.
    var descriptionKey: LocalizedStringKey {
        switch self {
        case .sedentary: return "Desk job, little exercise"
        case .light: return "Light training 1–3× a week"
        case .moderate: return "Training 3–5× a week"
        case .intense: return "Daily intense training"
        }
    }
}

/// Goal direction. Raw values persist in the body profile
/// (`UserSettings.profileGoal`) — never rename a case.
enum CalcGoalDirection: String, CaseIterable, Identifiable {
    case lose
    case maintain
    case gain

    var id: String { rawValue }
}

struct MacroPlan {
    var calories: Double
    var protein: Double
    var fat: Double
    var carbs: Double
}
