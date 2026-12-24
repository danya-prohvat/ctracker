import SwiftUI

/// "1 728 / 2 000 g" of a calendar stat card — neutral average, muted
/// "/ goal" and unit. Shrinks to fit the half-width card rather than
/// truncating; a hidden digit keeps the full line height when it does, so the
/// two cards of a pair stay level.
struct CalendarStatValueLine: View {
    @Environment(\.layoutDirection) private var layoutDirection

    let value: String
    let goal: String?
    let unit: LocalizedStringKey?

    var body: some View {
        ZStack(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline)) {
            Text(verbatim: "0")
                .font(.stat(.title))
                .hidden()
            texts
        }
    }

    /// Three texts at full size; when they do not fit (large text, long
    /// numbers) one text, which shrinks as a whole instead of cutting the value.
    private var texts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                valueText
                if let goalText { goalText }
                if let unitText { unitText }
            }
            joined.minimumScaleFactor(0.5)
        }
        .lineLimit(1)
        .contentTransition(.numericText())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // A text of bare numbers has no direction of its own: the mark keeps the
    // slash between value and goal in right-to-left languages.
    private var mark: String { layoutDirection == .rightToLeft ? "\u{200F}" : "" }

    private var valueText: Text {
        Text(verbatim: mark + value)
            .font(.stat(.title))
            .foregroundStyle(Theme.textPrimary)
    }

    private var goalText: Text? {
        goal.map { muted(Text(verbatim: "\(mark)/ \($0)")) }
    }

    private var unitText: Text? {
        unit.map { muted(Text($0)) }
    }

    private var joined: Text {
        [goalText, unitText].compactMap { $0 }
            .reduce(valueText) { $0 + Text(verbatim: " ") + $1 }
    }

    private func muted(_ text: Text) -> Text {
        text
            .font(.subheadline)
            .foregroundStyle(Theme.textTertiary)
    }

    /// Reads "of 2 000", not "slash 2 000".
    private var spoken: Text {
        var spoken = Text(verbatim: value)
        if let goal { spoken = spoken + Text(verbatim: " ") + Text("of \(goal)") }
        if let unit { spoken = spoken + Text(verbatim: " ") + Text(unit) }
        return spoken
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 16) {
        CalendarStatValueLine(value: "1 728", goal: "2 000", unit: nil)
        CalendarStatValueLine(value: "138", goal: "150", unit: "g")
            .environment(\.layoutDirection, .rightToLeft)
    }
    .padding(16)
}
