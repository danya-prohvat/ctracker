import Foundation

/// Body profile and onboarding-quiz answers (user decision 2026-09-28 /
/// onboarding v2 2026-11-12): the single writers, shared by the onboarding
/// flow and the goals calculator.
extension UserSettings {
    /// The single writer of the body profile. `targetWeightKg` nil = not
    /// chosen yet. `weightKg` is what the person answered, typed or confirmed
    /// in a form: the profile syncs through iCloud, so a reading from Apple
    /// Health never lands here on its own.
    func updateBodyProfile(sex: CalcSex?, age: Int, heightCm: Double, weightKg: Double?,
                           activity: CalcActivity?, targetWeightKg: Double?) {
        profileSex = sex
        profileAge = age
        profileHeightCm = heightCm
        profileWeightKg = weightKg
        profileActivity = activity
        profileTargetWeightKg = targetWeightKg
    }

    /// The single writer of the quiz answers (onboarding v2). Obstacles are
    /// stored in catalog order so the stored list is deterministic.
    func updateQuizAnswers(goal: CalcGoalDirection?, weeklyPaceKg: Double?,
                           obstacles: Set<OnboardingObstacle>,
                           diet: DietType?, focuses: [NutrientFocus]) {
        profileGoal = goal
        profileWeeklyPaceKg = weeklyPaceKg
        profileObstacles = OnboardingObstacle.allCases
            .filter { obstacles.contains($0) }
            .map(\.rawValue)
        profileDiet = diet
        // Answers only — key nutrients are derived and enabled on finish
        // (`NutrientAccessPolicy.saveFocuses`).
        profileFocuses = focuses.map(\.rawValue)
    }

    /// The goals calculator's Apply: the direction picked there is the stated
    /// goal from then on (the weight card reads it — the weight/target pair
    /// cannot say it once the weight has passed the target).
    func updateGoalDirection(_ goal: CalcGoalDirection) {
        profileGoal = goal
    }

    /// Stored obstacles as the enum set (unknown raw values are dropped).
    var quizObstacles: Set<OnboardingObstacle> {
        Set(profileObstacles.compactMap(OnboardingObstacle.init(rawValue:)))
    }

    /// Chosen focuses in pick order (unknown raw values are dropped).
    var focuses: [NutrientFocus] {
        profileFocuses.compactMap(NutrientFocus.init(rawValue:))
    }

    /// "Delete all data": the profile is personal data, so it goes too —
    /// quiz answers and the chosen reminder times included.
    func clearBodyProfile() {
        profileSex = nil
        profileAge = nil
        profileHeightCm = nil
        profileWeightKg = nil
        profileActivity = nil
        profileTargetWeightKg = nil
        profileGoal = nil
        profileWeeklyPaceKg = nil
        profileEventRaw = nil
        profileObstacles = []
        profileDiet = nil
        profileFocuses = []
        keyNutrientIDs = []
        reminderLunchMinutes = nil
        reminderDinnerMinutes = nil
    }

    // MARK: - Smart reminder times

    /// Effective lunch / dinner reminder times, minutes from midnight: the
    /// onboarding choice, else the original 14:00 / 20:00.
    var lunchReminderMinutes: Int {
        reminderLunchMinutes ?? MealReminderScheduler.defaultLunchMinutes
    }

    var dinnerReminderMinutes: Int {
        reminderDinnerMinutes ?? MealReminderScheduler.defaultDinnerMinutes
    }
}
