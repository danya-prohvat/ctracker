import SwiftUI

/// What a newcomer sees before anything is logged in the range: a ghost of
/// the chart that will grow here, one sentence on what the tab will show,
/// and a way to start (the Today tab).
struct TrendsEmptyState: View {
    @Environment(\.selectTab) private var selectTab

    /// Column heights of the ghost chart, as shares of its height; the two
    /// highlighted ones are the "days on target".
    private static let ghost: [(height: CGFloat, strong: Bool)] = [
        (0.46, false), (0.70, false), (0.58, true), (0.88, false),
        (0.64, true), (0.80, false), (0.40, false),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ghostChart
                .frame(height: 116)
                .frame(maxWidth: 250)
                .padding(.bottom, 24)
                .accessibilityHidden(true)

            Text("Your trends start here")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Log your meals for a few days and you'll see your calories, macros, weight and nutrients over time.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 290)
                .padding(.top, 6)

            Button {
                selectTab(.today)
            } label: {
                Text("Go to Today")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.accentDeep)
                    .ctaFit()
                    .padding(.horizontal, 28)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                            .fill(Theme.accentSoft)
                    )
            }
            .buttonStyle(.pressableCard)
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 24)
        .glassCard()
    }

    private var ghostChart: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: geo.size.width * 0.055) {
                    ForEach(Array(Self.ghost.enumerated()), id: \.offset) { _, column in
                        UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6,
                                               style: .continuous)
                            .fill(Theme.emptyCircleRing.opacity(column.strong ? 0.85 : 0.3))
                            .frame(height: geo.size.height * column.height)
                    }
                }
                // The goal line the bars will be measured against.
                Line()
                    .stroke(Theme.chevron, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 6]))
                    .frame(height: 1)
                    .offset(y: -geo.size.height * 0.74)
            }
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}
