import SwiftUI

/// The number of the weight log sheet: −/+ steppers of one tenth around a
/// big, directly editable value in the user's units. Holding a stepper
/// repeats it. Typing follows the app's numeric rules (decimal pad, three
/// integer digits, one decimal).
struct WeightLogField: View {
    @Binding var text: String
    let unitSystem: UnitSystem
    var focused: FocusState<Bool>.Binding
    /// Value a stepper starts from while the field is empty or unparsable.
    let fallback: Double

    @State private var stepTick = 0

    private static let step = 0.1
    /// Three integer digits, like the goals calculator's weight field.
    private static let maxDigits = 3

    var body: some View {
        HStack(spacing: 14) {
            GoalsStepperCircle(.decrement, size: 48, glyphSize: 20) { step(-Self.step) }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .numericInputLimit($text, maxDigits: Self.maxDigits)
                    .focused(focused)
                    .selectsNumberOnFocus()
                    .font(.stat(.largeTitle))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize()
                    .accessibilityLabel("Weight")
                Text(verbatim: WeightFormat.unit(unitSystem))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            GoalsStepperCircle(.increment, size: 48, glyphSize: 20) { step(Self.step) }
        }
        .buttonRepeatBehavior(.enabled)
        .sensoryFeedback(.selection, trigger: stepTick)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .glassCard(cornerRadius: 20)
    }

    private func step(_ delta: Double) {
        let current = Format.parse(text) ?? fallback
        let limit = pow(10, Double(Self.maxDigits)) - Self.step
        text = Format.editable(min(max(Format.round1(current + delta), 0), limit))
        stepTick += 1
    }
}

#Preview {
    WeightLogFieldPreview()
}

private struct WeightLogFieldPreview: View {
    @State private var text = "82.4"
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            AppBackground()
            WeightLogField(text: $text, unitSystem: .metric, focused: $focused, fallback: 70)
                .padding(20)
        }
    }
}
