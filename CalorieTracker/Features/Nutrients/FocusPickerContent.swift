import SwiftUI

/// "What matters to you?" picker body (onboarding v2 Stage 2): seven
/// multi-select focus cards (max 3 — a fourth tap gives a light haptic and a
/// small shake, nothing gets selected) and, below them, live chips with the
/// resulting key nutrients. Shared by the onboarding step and the Settings /
/// Today sheet (`FocusPickerSheet`); the host owns the selection.
struct FocusPickerContent: View {
    @Binding var focuses: [NutrientFocus]

    /// Per-card refused-tap counter → `ShakeEffect` animatable value.
    @State private var shakes: [NutrientFocus: Int] = [:]

    private var keyNutrientIDs: [String] {
        KeyNutrientMapper.keyNutrientIDs(for: focuses)
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                ForEach(NutrientFocus.allCases) { focus in
                    OnboardingOptionRow(
                        icon: focus.icon,
                        title: focus.label,
                        subtitle: focus.benefit,
                        selected: focuses.contains(focus),
                        showsCheckmark: true
                    ) {
                        toggle(focus)
                    }
                    .modifier(ShakeEffect(animatableData: CGFloat(shakes[focus] ?? 0)))
                }
            }
            KeyNutrientChips(ids: keyNutrientIDs)
        }
    }

    private func toggle(_ focus: NutrientFocus) {
        if let index = focuses.firstIndex(of: focus) {
            withAnimation(.easeOut(duration: 0.15)) {
                _ = focuses.remove(at: index)
            }
            return
        }
        guard focuses.count < KeyNutrientMapper.maxFocuses else {
            Haptics.tap()
            withAnimation(.linear(duration: 0.3)) {
                shakes[focus, default: 0] += 1
            }
            return
        }
        withAnimation(.easeOut(duration: 0.15)) {
            focuses.append(focus)
        }
    }
}

/// Live preview of the key nutrients the chosen focuses produce; chips
/// animate in and out as the selection changes.
struct KeyNutrientChips: View {
    let ids: [String]

    private var defs: [NutrientDef] { ids.compactMap(NutrientCatalog.def) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if defs.isEmpty {
                Text("Pick a focus to see your key nutrients.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            } else {
                Text("Your key nutrients")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                FlowLayout(spacing: 8) {
                    ForEach(defs) { def in
                        Text(def.nameKey)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.accentDeep)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Theme.accentSoft, in: Capsule())
                            .badgeFit()
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy(duration: 0.25), value: ids)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    FocusPickerPreviewHost()
}

private struct FocusPickerPreviewHost: View {
    @State private var focuses: [NutrientFocus] = [.energy]

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                FocusPickerContent(focuses: $focuses)
                    .padding(20)
            }
        }
    }
}
