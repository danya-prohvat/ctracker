import SwiftUI

/// The numbers of `CalorieBudgetRow`: goal, plus activity, equals budget.
///
/// One line where it fits — the three numbers always share one size, the
/// largest text style the line has room for (small phones, long words, big
/// Dynamic Type). When even the smallest does not fit (accessibility sizes)
/// it becomes a column sum, caption on one edge and number on the other,
/// instead of squeezing or truncating a number.
///
/// Operators are SF Symbols, not text, so the equation mirrors as a whole
/// under RTL.
struct CalorieBudgetEquation: View {
    let goal: Double
    let bonus: Double
    let budget: Double

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(.title3)
            line(.headline)
            line(.subheadline)
            column
        }
    }

    // MARK: - One line

    private func line(_ style: Font.TextStyle) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            term(alignment: .leading) {
                caption("Goal")
            } value: {
                number(goal, style)
            }
            sign("plus").frame(minWidth: 22, maxWidth: .infinity)
            term(alignment: .center) {
                activityCaption
            } value: {
                activityChip(style)
            }
            sign("equal").frame(minWidth: 22, maxWidth: .infinity)
            term(alignment: .trailing) {
                caption("Budget")
            } value: {
                number(budget, style)
            }
        }
    }

    /// A caption over its value, at its natural width (the signs share the
    /// rest). Every value carries the chip's vertical padding, so the three
    /// captions sit on one line.
    private func term(
        alignment: HorizontalAlignment,
        @ViewBuilder caption: () -> some View,
        @ViewBuilder value: () -> some View
    ) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            caption()
            value().padding(.vertical, 4)
        }
        .fixedSize()
    }

    // MARK: - Column (accessibility sizes)

    private var column: some View {
        VStack(spacing: 6) {
            row(sign: nil) { caption("Goal") } value: { number(goal, .title3) }
            row(sign: "plus") { activityCaption } value: { activityChip(.title3) }
            row(sign: "equal") { caption("Budget") } value: { number(budget, .title3) }
        }
    }

    private func row(
        sign name: String?,
        @ViewBuilder caption: () -> some View,
        @ViewBuilder value: () -> some View
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            caption()
            Spacer(minLength: 0)
            if let name { sign(name) }
            value().padding(.vertical, 4)
        }
    }

    // MARK: - Pieces

    private func caption(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    /// "Activity ⓘ" — the info glyph hints that the row answers a tap.
    private var activityCaption: some View {
        HStack(spacing: 3) {
            caption("Activity")
            Image(systemName: "info.circle")
                .font(.caption2.weight(.medium))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private func activityChip(_ style: Font.TextStyle) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "figure.run")
                .font(.footnote.weight(.bold))
            number(bonus, style, tint: Theme.activity)
        }
        .foregroundStyle(Theme.activity)
        .padding(.horizontal, 10)
        .background(Theme.activity.opacity(0.14), in: Capsule())
    }

    private func number(
        _ value: Double, _ style: Font.TextStyle, tint: Color = Theme.textPrimary
    ) -> some View {
        Text(verbatim: Format.kcal(value))
            .font(.stat(style))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText(value: value))
            .animation(.snappy, value: value)
    }

    /// "+" / "=".
    private func sign(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(Theme.textTertiary)
    }
}
