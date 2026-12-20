import Foundation

/// Onboarding answers → daily macro plan (spec §8). Pure math, no persistence.
/// Onboarding v2 (2026-11-12) added an explicit goal, a weekly pace, safety
/// rules (`GoalRules`) and a goal date + weight forecast (`GoalForecast`).

/// Everything the calculator needs. `weeklyPaceKg` nil = the legacy default
/// pace (−17.5 % / +10 % of TDEE), so Settings → Goals keeps its numbers.
struct GoalPlanRequest {
    var sex: CalcSex
    var age: Int
    var heightCm: Double
    var weightKg: Double
    var activity: CalcActivity
    var goal: CalcGoalDirection
    var targetWeightKg: Double?
    var weeklyPaceKg: Double?
}

/// The plan plus the numbers the plan screen and the paywall explain it with.
struct GoalPlanResult {
    var plan: MacroPlan
    /// Effective goal — a minor's lose/gain is turned into maintain.
    var goal: CalcGoalDirection
    var bmr: Double
    var tdee: Double
    /// kg per week actually planned, after the pace cap and the calorie floor.
    var weeklyPaceKg: Double
    /// Plan calories minus TDEE: negative deficit, positive surplus.
    var dailyDeltaKcal: Double
    var floorApplied: Bool
    var goalDate: Date?
    var weightForecast: [WeightForecastPoint]
}

enum GoalCalculator {
    /// ±0.5 kg around the current weight counts as "maintain".
    static func direction(currentKg: Double, targetKg: Double) -> CalcGoalDirection {
        let diff = targetKg - currentKg
        if abs(diff) <= 0.5 { return .maintain }
        return diff < 0 ? .lose : .gain
    }

    /// Mifflin-St Jeor (spec §8 step 1); unspecified = average of both sexes.
    static func bmr(sex: CalcSex, age: Int, heightCm: Double, weightKg: Double) -> Double {
        let maleBMR = 10 * weightKg + 6.25 * heightCm - 5 * Double(age) + 5
        let femaleBMR = 10 * weightKg + 6.25 * heightCm - 5 * Double(age) - 161
        switch sex {
        case .male: return maleBMR
        case .female: return femaleBMR
        case .unspecified: return (maleBMR + femaleBMR) / 2
        }
    }

    /// Legacy entry point (Settings → Goals): direction from the target
    /// weight, default pace. Same numbers as before onboarding v2, plus the
    /// calorie floor and the under-18 rule.
    static func plan(
        sex: CalcSex,
        age: Int,
        heightCm: Double,
        weightKg: Double,
        activity: CalcActivity,
        targetWeightKg: Double
    ) -> MacroPlan {
        compute(GoalPlanRequest(
            sex: sex, age: age, heightCm: heightCm, weightKg: weightKg, activity: activity,
            goal: direction(currentKg: weightKg, targetKg: targetWeightKg),
            targetWeightKg: targetWeightKg, weeklyPaceKg: nil
        )).plan
    }

    /// BMR → TDEE → pace (capped) → calorie target (floored) → macros, plus
    /// the goal date from the *effective* deficit and the weekly forecast.
    static func compute(
        _ request: GoalPlanRequest, today: Date = Date(), calendar: Calendar = .current
    ) -> GoalPlanResult {
        let bmr = bmr(sex: request.sex, age: request.age,
                      heightCm: request.heightCm, weightKg: request.weightKg)
        let tdee = bmr * request.activity.multiplier
        let goal = GoalRules.effectiveGoal(request.goal, age: request.age)

        var target = tdee
        var floorApplied = false
        if goal != .maintain {
            let requested = request.weeklyPaceKg
                ?? GoalRules.defaultWeeklyPace(tdee: tdee, goal: goal)
            let pace = min(max(requested, 0), GoalRules.maxWeeklyPace(weightKg: request.weightKg))
            let delta = GoalRules.dailyKcal(forWeeklyPace: pace)
            target = goal == .lose ? tdee - delta : tdee + delta
            if goal == .lose {
                let floor = min(GoalRules.calorieFloor(sex: request.sex), tdee)
                if target < floor {
                    target = floor
                    floorApplied = true
                }
            }
        }

        let dailyDelta = target - tdee
        let effectivePace = GoalRules.weeklyPace(forDailyKcal: abs(dailyDelta))
        let goalDate = goal == .maintain ? nil : GoalForecast.goalDate(
            currentKg: request.weightKg, targetKg: request.targetWeightKg,
            weeklyPaceKg: effectivePace, from: today, calendar: calendar
        )
        return GoalPlanResult(
            plan: macros(forCalories: target, weightKg: request.weightKg),
            goal: goal,
            bmr: bmr,
            tdee: tdee,
            weeklyPaceKg: effectivePace,
            dailyDeltaKcal: dailyDelta,
            floorApplied: floorApplied,
            goalDate: goalDate,
            weightForecast: GoalForecast.points(
                currentKg: request.weightKg,
                targetKg: goal == .maintain ? request.weightKg : (request.targetWeightKg ?? request.weightKg),
                goalDate: goalDate, from: today, calendar: calendar
            )
        )
    }

    /// Protein from body weight, fat 25 % of calories, carbs the rest; whole
    /// grams, and calories set to their exact sum so the plan is consistent.
    static func macros(forCalories target: Double, weightKg: Double) -> MacroPlan {
        let protein = max(30, (1.8 * weightKg).rounded())
        let fat = max(20, (target * 0.25 / 9).rounded())
        let carbs = max(0, ((target - protein * 4 - fat * 9) / 4).rounded())
        return MacroPlan(
            calories: NutritionMath.calories(protein: protein, fat: fat, carbs: carbs),
            protein: protein,
            fat: fat,
            carbs: carbs
        )
    }
}
