import SwiftUI

/// Face of the weekly card on Today: the week's dates, average calories
/// against the budget, days logged, seven tiny day bars and one or two human
/// highlights. Pure layout — the host makes it a button.
struct WeeklyReportCardContent: View {
    @Environment(\.locale) private var locale

    let report: WeeklyReport

    private var highlights: [WeeklyHighlight] {
        [report.positiveHighlight, report.watchHighlight].compactMap { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(alignment: .bottom, spacing: 16) {
                WeeklyAverageBlock(report: report)
                Spacer(minLength: 0)
                WeeklyMiniBars(slots: report.slots)
                    .padding(.bottom, 4)
            }
            if !highlights.isEmpty {
                Rectangle()
                    .fill(Theme.separator)
                    .frame(height: 1)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(highlights) { WeeklyHighlightRow(highlight: $0) }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .glassCard()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Your week")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .layoutPriority(1)
            Spacer(minLength: 8)
            // Shrinks instead of truncating: the week around New Year reads
            // "Dec 28, 2026 – Jan 3, 2027".
            Text(verbatim: report.rangeLabel(locale: locale))
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.chevron)
                .accessibilityHidden(true)
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 8) {
            WeeklyReportCardContent(report: .preview)
            if let teaser = WeeklyReport.preview.lockedTeaser {
                WeeklyLockedTeaser(shortfall: teaser) {}
            }
        }
        .padding(20)
    }
}

#Preview("Dark · RTL") {
    ZStack {
        AppBackground()
        WeeklyReportCardContent(report: .preview)
            .padding(20)
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
