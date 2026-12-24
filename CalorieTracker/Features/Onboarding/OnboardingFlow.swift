import SwiftUI
import SwiftData

/// Full-screen onboarding v2 (user task 2026-11-12, extends spec §8): a
/// Welcome screen with the only Skip, then one question per screen (block
/// centered vertically), a thin progress bar pinned top, Back on every
/// question, auto-advance on single-choice steps. Raw answers are @State
/// seeded from the body profile in UserSettings and written back on every
/// advance / back (user decision 2026-09-28), so an interrupted onboarding
/// resumes with its answers and the goals calculator starts from them. The
/// resulting plan is written to the daily goals at the end.
/// The closing soft paywall is NOT a step here — after the flow (finished or
/// skipped alike) the host (RootView) dismisses this cover, shows Today for a
/// beat and only then presents the paywall over it (user decision 2026-07-21).
///
/// This file holds the state and the step switch; navigation lives in
/// OnboardingNavigation, the step views in Onboarding*Step(s) files, the
/// shared scaffold and picker bindings in OnboardingStepScaffold, plan /
/// profile / finish in OnboardingCompletion.
struct OnboardingFlow: View {
    // Internal (not private): the step-view extensions in sibling files use
    // the state, settings and context directly.
    @Environment(\.modelContext) var context
    @Environment(\.locale) var locale

    let settings: UserSettings
    /// Fired on every answered question (host stops auto-dismissing then).
    var onStarted: () -> Void = {}
    /// Finished or skipped; the context personalises the paywall (nil on skip).
    let onFinish: (PaywallContext?) -> Void
    /// Set when the weight wheel opens on a weigh-in that is not the profile's
    /// weight — an Apple Health reading (see `saveProfile`).
    let unconfirmedWeightKg: Double?

    // Body answers — seeded from the remembered profile in init.
    @State var sex: CalcSex?
    @State var age: Int
    @State var heightCm: Double
    @State var weightKg: Double
    @State var activity: CalcActivity?
    @State var targetWeightKg: Double
    @State var targetInitialized: Bool
    /// The target this session put on the wheel itself (`prepareTargetWeight`);
    /// while the wheel still shows it, it follows corrected answers.
    @State var autoTargetKg: Double?
    @State var useImperial: Bool

    // Quiz answers (onboarding v2).
    @State var goal: CalcGoalDirection?
    @State var weeklyPaceKg: Double?
    @State var obstacles: Set<OnboardingObstacle>
    @State var diet: DietType?
    /// Up to three focuses → key nutrients (Stage 2).
    @State var focuses: [NutrientFocus]
    @State var lunchMinutes: Int
    @State var dinnerMinutes: Int

    // Computed plan (PlanEditor bindings on the result step).
    @State var planResult: GoalPlanResult?
    @State var planCalories: Double = 0
    @State var planProtein: Double = 0
    @State var planFat: Double = 0
    @State var planCarbs: Double = 0

    @State var step: OnboardingStep
    @State var isAdvancing = false
    @State var goingBack = false
    @State var buildPhase = 0
    // Plan screen (Stage 3).
    @State var planEditorExpanded = false
    @State var showPlanPaywall = false

    init(settings: UserSettings, onStarted: @escaping () -> Void = {},
         onFinish: @escaping (PaywallContext?) -> Void) {
        self.settings = settings
        self.onStarted = onStarted
        self.onFinish = onFinish
        // A step saved by another version of the flow restarts at Welcome;
        // the answers below are kept either way.
        _step = State(initialValue: OnboardingStep.restored(
            step: settings.onboardingStep, flowVersion: settings.onboardingFlowVersion))
        _useImperial = State(initialValue: settings.unitSystem == .us)
        _sex = State(initialValue: settings.profileSex)
        _age = State(initialValue: settings.profileAge ?? 25)
        _heightCm = State(initialValue: settings.profileHeightCm ?? 170)
        // The weight this device knows: the profile, or a newer Health reading.
        let known = WeightStore.currentKg(settings: settings)
        unconfirmedWeightKg = known == settings.profileWeightKg ? nil : known
        let weight = known ?? 70
        _weightKg = State(initialValue: weight)
        _activity = State(initialValue: settings.profileActivity)
        _targetWeightKg = State(initialValue: settings.profileTargetWeightKg ?? weight)
        _targetInitialized = State(initialValue: settings.profileTargetWeightKg != nil)
        _goal = State(initialValue: settings.profileGoal)
        _weeklyPaceKg = State(initialValue: settings.profileWeeklyPaceKg)
        _obstacles = State(initialValue: settings.quizObstacles)
        _diet = State(initialValue: settings.profileDiet)
        _focuses = State(initialValue: settings.focuses)
        _lunchMinutes = State(initialValue: settings.lunchReminderMinutes)
        _dinnerMinutes = State(initialValue: settings.dinnerReminderMinutes)
        #if DEBUG
        // `-onboardingStep target -onboardingGoal lose …` (OnboardingDebugLaunch).
        if let debug = OnboardingDebugLaunch.current {
            _step = State(initialValue: debug.step)
            _goal = State(initialValue: debug.goal ?? settings.profileGoal)
            _age = State(initialValue: debug.age ?? settings.profileAge ?? 25)
            _heightCm = State(initialValue: debug.heightCm ?? settings.profileHeightCm ?? 170)
            _weightKg = State(initialValue: debug.weightKg ?? weight)
            _useImperial = State(initialValue: debug.imperial ?? (settings.unitSystem == .us))
            if let picked = debug.focuses { _focuses = State(initialValue: picked) }
            if let target = debug.targetKg {
                _targetWeightKg = State(initialValue: target)
                _targetInitialized = State(initialValue: true)
            }
        }
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ZStack {
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(AppBackground())
        .onAppear(perform: resumeIfNeeded)
    }

    /// Steps for the current answers (target and pace only for lose / gain).
    var visibleSteps: [OnboardingStep] {
        OnboardingStep.visible(goal: goal, age: age)
    }

    /// The chosen goal after the under-18 rule.
    var effectiveGoal: CalcGoalDirection {
        GoalRules.effectiveGoal(goal ?? .maintain, age: age)
    }

    // MARK: - Top bar (Back + progress + Skip on Welcome)

    private var topBar: some View {
        let steps = visibleSteps
        let index = steps.firstIndex(of: step) ?? 0
        return OnboardingTopBar(
            progress: Double(index + 1) / Double(steps.count),
            canGoBack: step.canGoBack,
            onBack: back,
            onSkip: step.showsSkip ? skip : nil
        )
    }

    // MARK: - Steps

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcomeStep.transition(stepTransition)
        case .goal: goalStep.transition(stepTransition)
        case .sex: sexStep.transition(stepTransition)
        case .age: ageStep.transition(stepTransition)
        case .body: bodyStep.transition(stepTransition)
        case .target: targetStep.transition(stepTransition)
        case .pace: paceStep.transition(stepTransition)
        case .activity: activityStep.transition(stepTransition)
        case .obstacles: obstaclesStep.transition(stepTransition)
        case .diet: dietStep.transition(stepTransition)
        case .focus: focusStep.transition(stepTransition)
        case .help: helpStep.transition(stepTransition)
        case .mealTimes: mealTimesStep.transition(stepTransition)
        case .building: buildingStep.transition(stepTransition)
        case .plan: resultStep.transition(stepTransition)
        }
    }

    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: goingBack ? .leading : .trailing).combined(with: .opacity),
            removal: .move(edge: goingBack ? .trailing : .leading).combined(with: .opacity)
        )
    }
}

#Preview {
    let container = PreviewData.container
    return OnboardingFlow(settings: UserSettings.current(in: container.mainContext), onFinish: { _ in })
        .modelContainer(container)
}
