import SwiftUI
import SwiftData

/// Prototype quantity sheet (spec §5), shared by the add and edit flows:
/// custom header, live glass card and a custom keypad. The input unit is fixed
/// by the global unit-system setting (Settings → Units), no per-entry switcher.
/// Works in canonical g / ml; oz / fl oz convert via `FoodUnit.toCanonical`
/// at input time — commit always receives the canonical quantity.
struct QuantityEditor: View {
    let name: String
    let wasScanned: Bool
    let basis: Basis
    let per100Calories: Double
    let per100Protein: Double
    let per100Fat: Double
    let per100Carbs: Double
    let unit: FoodUnit
    let title: LocalizedStringKey
    let ctaTitle: LocalizedStringKey
    let onBack: () -> Void
    let onDelete: (() -> Void)?
    let onCommit: (Double) -> Void   // receives canonical quantity (g / ml)

    // Not private: key handling lives in QuantityEditor+Keys.swift.
    @State var text: String
    /// The amount on screen is a suggestion (prefill or a quick chip) until
    /// a key edits it: the first digit replaces it, calculator-style.
    /// Typing 200 over a suggested "182" used to give "1822".
    @State var isSuggestion = true
    // Untouched-keypad detection (see commit()): exact amount + its prefill string.
    private let initialCanonical: Double
    private let initialText: String

    init(
        name: String,
        wasScanned: Bool = false,
        basis: Basis,
        per100Calories: Double,
        per100Protein: Double,
        per100Fat: Double,
        per100Carbs: Double,
        unitSystem: UnitSystem,
        initialCanonical: Double,
        title: LocalizedStringKey,
        ctaTitle: LocalizedStringKey,
        onBack: @escaping () -> Void,
        onDelete: (() -> Void)? = nil,
        onCommit: @escaping (Double) -> Void
    ) {
        self.name = name
        self.wasScanned = wasScanned
        self.basis = basis
        self.per100Calories = per100Calories
        self.per100Protein = per100Protein
        self.per100Fat = per100Fat
        self.per100Carbs = per100Carbs
        self.unit = unitSystem.defaultUnit(for: basis)
        self.title = title
        self.ctaTitle = ctaTitle
        self.onBack = onBack
        self.onDelete = onDelete
        self.onCommit = onCommit

        self.initialCanonical = initialCanonical
        self.initialText = Self.inputString(fromCanonical: initialCanonical, unit: unitSystem.defaultUnit(for: basis))
        _text = State(initialValue: initialText)
    }

    /// Quantity in canonical units (g / ml).
    /// An untouched prefill is the exact initial amount: re-parsing its
    /// 1-decimal text drifts it (100 g → "3.5 oz" → 99.2 g), and the card
    /// showed 396.9 kcal for what was then logged as 400.
    private var canonical: Double {
        text == initialText ? initialCanonical : (Format.parse(text) ?? 0) * unit.toCanonical
    }

    /// The whole pad stays on screen: the regular layout where it fits, a
    /// tighter one on small phones (on iPhone SE the floating button used to
    /// cover the 0 and backspace keys until the screen was scrolled), and
    /// that tighter one in a scroll view only when even it does not fit.
    var body: some View {
        ViewThatFits(in: .vertical) {
            fitted(compact: false)
            fitted(compact: true)
            ScrollView { content(compact: true, text: text, amount: canonical) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            QuantityActionBar(
                ctaTitle: ctaTitle,
                isEnabled: canonical > 0,
                onDelete: onDelete,
                onCommit: commit
            )
        }
        .detailNavBar(title: Text(title), onBack: onBack)
    }

    /// One layout, sized by the amount the screen opened with (the hidden
    /// copy), so the choice above never changes while typing: a total that
    /// wraps ("1,517.5") makes the card a line taller, and re-picking the
    /// layout then would resize the keys under the finger. The live copy on
    /// top scrolls instead — and only once it outgrows the screen: keys
    /// inside a scroll view answer a short tap late.
    private func fitted(compact: Bool) -> some View {
        VStack(spacing: 0) {
            content(compact: compact, text: initialText, amount: initialCanonical)
            Spacer(minLength: 0)
        }
        .hidden()
        .accessibilityHidden(true)
        .overlay {
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    content(compact: compact, text: text, amount: canonical)
                    Spacer(minLength: 0)
                }
                ScrollView { content(compact: compact, text: text, amount: canonical) }
            }
        }
    }

    private func content(compact: Bool, text: String, amount: Double) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(name)
                    .font(compact ? .title2.bold() : .title.bold())
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                if wasScanned {
                    ScannedBadge(font: .title3.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, compact ? 0 : 8)
            .padding(.bottom, compact ? 10 : 20)

            QuantityLiveCard(
                quantityText: text,
                unitLabel: unit.label,
                calories: NutritionMath.scaled(per100: per100Calories, quantity: amount),
                protein: NutritionMath.scaled(per100: per100Protein, quantity: amount),
                fat: NutritionMath.scaled(per100: per100Fat, quantity: amount),
                carbs: NutritionMath.scaled(per100: per100Carbs, quantity: amount),
                compact: compact
            )

            // The 400 cap keeps calculator-style key proportions inside
            // an iPad form sheet; equals the widest iPhone width, so no-op
            // there. The header and live card stay at content width.
            QuantityQuickChips(unit: unit) { picked in
                self.text = Self.keypadDigits(picked)
                isSuggestion = true
            }
            .contentColumn(400)
            .padding(.top, compact ? 10 : 16)

            QuantityKeypad(keyHeight: compact ? 44 : 54, onKey: handleKey)
                .contentColumn(400)
                .padding(.top, compact ? 8 : 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, compact ? 4 : 8)
        .padding(.bottom, compact ? 8 : 12)
    }

    // MARK: - Commit

    /// Writes the canonical quantity, with a success haptic on confirm.
    private func commit() {
        Haptics.success()
        onCommit(canonical)
    }
}

#Preview("Add quantity") {
    NavigationStack {
        QuantityEditor(
            name: "Chicken breast", basis: .per100g,
            per100Calories: 165, per100Protein: 31, per100Fat: 3.6, per100Carbs: 0,
            unitSystem: .metric, initialCanonical: 150,
            title: "Add quantity", ctaTitle: "Add to today",
            onBack: {}, onCommit: { _ in }
        )
        .background(AppBackground())
    }
    .modelContainer(PreviewData.container)
}
