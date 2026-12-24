import SwiftUI

/// A key on the custom quantity keypad.
enum QuantityKey: Hashable {
    case digit(Int)
    case separator
    case backspace
}

/// Prototype-style 3-column glass keypad that replaces the system keyboard.
/// The bottom row is separator · 0 · backspace — one decimal place allowed
/// (user decision 2026-07-16, replaces the whole-numbers-only rule).
/// The pad is never mirrored: like the system number pad, it reads 1 2 3
/// in Arabic and Hebrew too (it showed 3 2 1 until 2026-12-24).
struct QuantityKeypad: View {
    /// 54 pt keys; 44 on screens where the full pad does not fit.
    var keyHeight: CGFloat = 54
    let onKey: (QuantityKey) -> Void

    // Bumped on every key press to fire the keyboard-like tap haptic.
    @State private var tapCount = 0

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(0..<3) { row in
                GridRow {
                    ForEach(1..<4) { column in
                        keyButton(.digit(row * 3 + column))
                    }
                }
            }
            GridRow {
                keyButton(.separator)
                keyButton(.digit(0))
                keyButton(.backspace)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: tapCount)
    }

    // The card background lives inside the label so the whole key squeezes.
    private func keyButton(_ key: QuantityKey) -> some View {
        Button {
            tapCount += 1
            onKey(key)
        } label: {
            keyLabel(for: key)
                .frame(maxWidth: .infinity)
                .frame(height: keyHeight)
                .contentShape(RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous))
                .glassCard(cornerRadius: Theme.radiusButton)
        }
        .buttonStyle(.pressableScale)
    }

    @ViewBuilder
    private func keyLabel(for key: QuantityKey) -> some View {
        switch key {
        case .digit(let value):
            Text(verbatim: "\(value)")
                .font(.stat(.title2, .regular))
                .foregroundStyle(Theme.textPrimary)
        case .separator:
            Text(verbatim: Locale.current.decimalSeparator ?? ".")
                .font(.stat(.title2, .regular))
                .foregroundStyle(Theme.textPrimary)
        case .backspace:
            Image(systemName: "delete.backward")
                .font(.stat(.title2, .regular))
                .foregroundStyle(Theme.textPrimary)
                // The symbol's own name is not translated everywhere:
                // Arabic VoiceOver read the key as "⌦".
                .accessibilityLabel(Text("Delete"))
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        QuantityKeypad(onKey: { _ in })
            .padding(20)
    }
}
