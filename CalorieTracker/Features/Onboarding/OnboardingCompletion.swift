import SwiftUI
import SwiftData

/// Onboarding flow control that writes to the store: plan computation, the
/// remembered body profile and quiz answers, meal times, Skip and Continue.
/// Split out of OnboardingFlow to keep it under the file-size limit (the
/// state is internal on purpose).
extension OnboardingFlow {
    /// The calculator input for the current answers.
    var planRequest: GoalPlanRequest {
        GoalPlanRequest(
            sex: sex ?? .unspecified,
            age: age,
            heightCm: heightCm,
            weightKg: weightKg,
            activity: activity ?? .moderate,
            goal: goal ?? legacyGoal,
            targetWeightKg: targetInitialized ? targetWeightKg : nil,
            weeklyPaceKg: weeklyPaceKg
        )
    }

    /// Answers restored from the old flow carry no explicit goal — derive it
    /// from the stored target, as the old calculator did.
    private var legacyGoal: CalcGoalDirection {
        targetInitialized
            ? GoalCalculator.direction(currentKg: weightKg, targetKg: targetWeightKg)
            : .maintain
    }

    /// The pace the slider starts from: the legacy −17.5 % / +10 % of TDEE,
    /// capped like every other pace.
    var defaultPace: Double {
        let bmr = GoalCalculator.bmr(sex: sex ?? .unspecified, age: age,
                                     heightCm: heightCm, weightKg: weightKg)
        let tdee = bmr * (activity ?? .moderate).multiplier
        return min(GoalRules.defaultWeeklyPace(tdee: tdee, goal: effectiveGoal),
                   GoalRules.maxWeeklyPace(weightKg: weightKg))
    }

    func computePlan() {
        let result = GoalCalculator.compute(planRequest)
        planResult = result
        planCalories = result.plan.calories
        planProtein = result.plan.protein
        planFat = result.plan.fat
        planCarbs = result.plan.carbs
    }

    /// Remembered answers (user decision 2026-09-28, overrides spec §8 "raw
    /// answers are never stored"): written on every advance so a resumed or
    /// re-run onboarding — and the goals calculator — start from them. The
    /// target is stored only once its step initialised it; otherwise that
    /// step could no longer default to the current weight. The weight wheel
    /// can open on an Apple Health reading (device only): it becomes the
    /// person's answer — and may sync with the profile — only once they have
    /// passed the body step with it or moved the wheel.
    func saveProfile() {
        let weightAnswered = step.rawValue > OnboardingStep.body.rawValue
            || weightKg != unconfirmedWeightKg
        settings.updateBodyProfile(
            sex: sex, age: age, heightCm: heightCm,
            weightKg: weightAnswered ? weightKg : settings.profileWeightKg,
            activity: activity,
            targetWeightKg: targetInitialized ? targetWeightKg : nil
        )
        settings.updateQuizAnswers(
            goal: goal, weeklyPaceKg: weeklyPaceKg,
            obstacles: obstacles, diet: diet, focuses: focuses
        )
    }

    /// Skip (Welcome only): finish immediately, defaults stay untouched (spec §8).
    func skip() {
        settings.onboardingCompleted = true
        settings.onboardingStep = 0
        settings.onboardingFlowVersion = OnboardingStep.flowVersion
        try? context.save()
        onFinish(nil)
    }

    /// Continue on "Your plan": write the resulting plan and the final
    /// answers, then hand off to the host (soft paywall a beat later).
    func finish() {
        if planCalories <= 0 { computePlan() }
        settings.calorieGoal = planCalories
        settings.proteinGoal = planProtein
        settings.fatGoal = planFat
        settings.carbGoal = planCarbs
        saveProfile()
        // Release 1.1: the weight from the quiz becomes today's weigh-in, so
        // the weight card and chart start on day one. Only here — never on
        // Skip — and never over a weigh-in already logged today. Older
        // weigh-ins (onboarding finished after an iCloud restore) do not
        // block it: the card must show the weight the plan was just built on.
        if weightKg > 0, WeightStore.weighIn(on: DayKey.today, in: context) == nil {
            WeightStore.log(kg: weightKg, in: context)
        }
        // Focuses → key nutrients, and the tier's share of them switched on
        // through the tracking log (Stage 2, `NutrientAccessPolicy`).
        NutrientAccessPolicy.saveFocuses(focuses, settings: settings)
        settings.onboardingCompleted = true
        settings.onboardingStep = 0
        settings.onboardingFlowVersion = OnboardingStep.flowVersion
        try? context.save()
        onFinish(paywallContext)
    }

    /// Meal-times Continue: store the chosen times, ask for notification
    /// permission (system prompt, once), replan the smart reminders at the
    /// new times, then move on.
    func continueFromMealTimes() {
        settings.reminderLunchMinutes = lunchMinutes
        settings.reminderDinnerMinutes = dinnerMinutes
        try? context.save()
        Task { @MainActor in
            await NotificationStartupPrompt.requestIfUndetermined(settings: settings, in: context)
            if settings.notificationsEnabled {
                MealReminderScheduler.reschedule(in: context)
                WeeklySummaryScheduler.reschedule(in: context)
            }
            advance()
        }
    }
}
