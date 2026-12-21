import SwiftUI

/// Quiz answer types of onboarding v2 (2026-11-12). Raw values persist in
/// `UserSettings` — never rename a case. Labels and icons live here so the
/// quiz steps and the plan / paywall screens read the same words.

extension CalcGoalDirection {
    var title: LocalizedStringKey {
        switch self {
        case .lose: return "Lose weight"
        case .maintain: return "Maintain weight"
        case .gain: return "Gain weight"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .lose: return "A steady deficit at a pace you choose"
        case .maintain: return "Hold your weight and eat well"
        case .gain: return "A gentle surplus to build up"
        }
    }

    /// Vertical arrows on purpose: unlike trend-chart symbols they read the
    /// same in RTL layouts.
    var icon: String {
        switch self {
        case .lose: return "arrow.down"
        case .maintain: return "equal"
        case .gain: return "arrow.up"
        }
    }
}

extension CalcActivity {
    var icon: String {
        switch self {
        case .sedentary: return "sofa.fill"
        case .light: return "figure.walk"
        case .moderate: return "figure.run"
        case .intense: return "figure.strengthtraining.traditional"
        }
    }
}

/// "What stopped you before?" — multi-select; each maps to a real feature on
/// the "How we can help" step.
enum OnboardingObstacle: String, CaseIterable, Identifiable {
    case unknownIntake
    case eveningCravings
    case noTime
    case motivation
    case unsureWhatToEat

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .unknownIntake: return "I don't know how much I eat"
        case .eveningCravings: return "Evening cravings"
        case .noTime: return "No time to count"
        case .motivation: return "I lose motivation"
        case .unsureWhatToEat: return "Not sure what to eat"
        }
    }

    var icon: String {
        switch self {
        case .unknownIntake: return "questionmark.circle.fill"
        case .eveningCravings: return "moon.stars.fill"
        case .noTime: return "clock.fill"
        case .motivation: return "bolt.heart.fill"
        case .unsureWhatToEat: return "fork.knife.circle.fill"
        }
    }

    /// The feature that answers this obstacle — only things the app really does.
    var help: OnboardingHelpLine {
        switch self {
        case .unknownIntake:
            return OnboardingHelpLine(
                icon: "chart.pie.fill", title: "Calorie & macro rings",
                body: "See your day at a glance — calories, protein, fat and carbs.")
        case .eveningCravings:
            return OnboardingHelpLine(
                icon: "moon.stars.fill", title: "Evening reminder & daily limits",
                body: "An evening check-in, plus daily limits for sugar and saturated fat.")
        case .noTime:
            return OnboardingHelpLine(
                icon: "barcode.viewfinder", title: "Barcode scanner",
                body: "Scan a package and log it in seconds.")
        case .motivation:
            return OnboardingHelpLine(
                icon: "bell.badge.fill", title: "Smart reminders",
                body: "A nudge only when you haven't logged — never when you're on track.")
        case .unsureWhatToEat:
            return OnboardingHelpLine(
                icon: "leaf.fill", title: "Key nutrients",
                body: "Track the nutrients that matter to you and see what to eat for them.")
        }
    }
}

/// One row of the "How we can help" step.
struct OnboardingHelpLine: Hashable {
    let icon: String
    let title: LocalizedStringKey
    let body: LocalizedStringKey

    static func == (lhs: OnboardingHelpLine, rhs: OnboardingHelpLine) -> Bool { lhs.icon == rhs.icon }
    func hash(into hasher: inout Hasher) { hasher.combine(icon) }
}

enum DietType: String, CaseIterable, Identifiable {
    case regular
    case vegetarian
    case vegan
    case keto
    case lactoseFree

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .regular: return "Regular"
        case .vegetarian: return "Vegetarian"
        case .vegan: return "Vegan"
        case .keto: return "Keto"
        case .lactoseFree: return "Lactose-free"
        }
    }

    var icon: String {
        switch self {
        case .regular: return "fork.knife"
        case .vegetarian: return "leaf.fill"
        case .vegan: return "carrot.fill"
        case .keto: return "flame.fill"
        case .lactoseFree: return "cup.and.saucer.fill"
        }
    }
}
