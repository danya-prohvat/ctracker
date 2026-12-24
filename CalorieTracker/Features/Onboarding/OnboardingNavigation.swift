import SwiftUI

/// Step navigation of the onboarding flow: auto-advance on card taps, next /
/// previous over the *visible* steps, persistence of the resume point.
extension OnboardingFlow {
    /// Card steps: show the selected state for a brief beat, then auto-advance.
    func choose(_ assign: () -> Void) {
        guard !isAdvancing else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            assign()
        }
        isAdvancing = true
        Task {
            try? await Task.sleep(for: .seconds(0.2))
            isAdvancing = false
            guard !Task.isCancelled else { return }
            advance()
        }
    }

    /// Next visible step. Welcome's "Get started" is not an answered
    /// question, so it does not stop the iCloud-restore auto-dismiss.
    func advance() {
        guard let next = visibleSteps.first(where: { $0.rawValue > step.rawValue }) else { return }
        if step != .welcome { onStarted() }
        move(to: next, back: false)
    }

    /// Previous visible step; from "Your plan" it lands on meal times,
    /// skipping the building interlude (Continue there re-runs it).
    func back() {
        guard step.canGoBack, !isAdvancing else { return }
        var previous = visibleSteps.last(where: { $0.rawValue < step.rawValue })
        if previous == .building {
            previous = visibleSteps.last(where: { $0.rawValue < OnboardingStep.building.rawValue })
        }
        guard let previous else { return }
        buildPhase = 0
        move(to: previous, back: true)
    }

    private func move(to next: OnboardingStep, back: Bool) {
        goingBack = back
        // The target wheel must hold its suggestion before the step slides
        // in — set in `onAppear` it would visibly jump mid-transition. On
        // maintain the same call drops the target, so a goal changed to
        // maintain leaves no stale one behind.
        if next == .target || effectiveGoal == .maintain { prepareTargetWeight() }
        withAnimation(.easeInOut(duration: 0.3)) {
            step = next
        }
        persistProgress()
    }

    /// Persist the resume point (spec §8), its flow version and the answers so far.
    func persistProgress() {
        settings.onboardingStep = step.rawValue
        settings.onboardingFlowVersion = OnboardingStep.flowVersion
        saveProfile()
        try? context.save()
    }

    /// Resuming mid-flow after a relaunch: answers come back from the
    /// profile; late steps only need their derived values recomputed.
    func resumeIfNeeded() {
        if step.rawValue >= OnboardingStep.target.rawValue {
            prepareTargetWeight()
            // Past the step, the target was accepted there with Continue.
            if step.rawValue > OnboardingStep.target.rawValue, effectiveGoal != .maintain {
                targetInitialized = true
            }
        }
        if step.rawValue >= OnboardingStep.pace.rawValue, weeklyPaceKg == nil,
           effectiveGoal != .maintain {
            weeklyPaceKg = defaultPace
        }
        if step.rawValue >= OnboardingStep.building.rawValue, planCalories <= 0 {
            computePlan()
        }
    }
}
