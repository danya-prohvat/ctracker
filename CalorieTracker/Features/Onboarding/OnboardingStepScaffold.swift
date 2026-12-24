import SwiftUI

/// Shared layout scaffold for the onboarding question steps and the picker
/// bindings (metric is the stored truth; imperial converts at the binding
/// boundary). Split out of OnboardingFlow to keep files under the 200-line
/// budget.
extension OnboardingFlow {

    /// Question steps: the title + controls block floats vertically centered
    /// above the footer (user decision 2026-07-21 — was pinned top). The
    /// block sits in a scroll view that only scrolls when it doesn't fit
    /// (small phones, large Dynamic Type), and the footer (Continue) floats
    /// over it via `onboardingFloatingFooter` (user decision 2026-12-21).
    func stepScaffold<Content: View, Footer: View>(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) -> some View {
        // Built up front: GeometryReader's closure is escaping and may not
        // capture the non-escaping builder.
        let body = content()
        return GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 6) {
                        Text(title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.center)
                        if let subtitle {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    body
                }
                .padding(.horizontal, 20)
                .contentColumn()
                .padding(.vertical, 24)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onboardingFloatingFooter(footer)
    }

    // MARK: - Picker bindings (metric stored internally, imperial converted)

    var heightCmSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(heightCm.rounded()), 120...220) },
            set: { heightCm = Double($0) }
        )
    }

    var heightInchesSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(BodyUnits.inches(fromCm: heightCm).rounded()), 48...84) },
            set: { heightCm = BodyUnits.cm(fromInches: Double($0)) }
        )
    }

    var weightKgSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(weightKg.rounded()), GoalRules.wheelRangeKg) },
            set: { weightKg = Double($0) }
        )
    }

    var weightLbsSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(BodyUnits.lbs(fromKg: weightKg).rounded()), GoalRules.wheelRangeLbs) },
            set: { weightKg = BodyUnits.kg(fromLbs: Double($0)) }
        )
    }

    var targetKgSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(targetWeightKg.rounded()), GoalRules.wheelRangeKg) },
            set: {
                targetWeightKg = Double($0)
                targetInitialized = true
            }
        )
    }

    var targetLbsSelection: Binding<Int> {
        Binding(
            get: { onboardingClamp(Int(BodyUnits.lbs(fromKg: targetWeightKg).rounded()), GoalRules.wheelRangeLbs) },
            set: {
                targetWeightKg = BodyUnits.kg(fromLbs: Double($0))
                targetInitialized = true
            }
        )
    }
}

fileprivate func onboardingClamp(_ value: Int, _ range: ClosedRange<Int>) -> Int {
    min(max(value, range.lowerBound), range.upperBound)
}
