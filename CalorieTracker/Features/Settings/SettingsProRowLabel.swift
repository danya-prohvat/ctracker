import SwiftUI

/// The body of the Settings Pro row for one status: icon tile, title with a
/// subtitle, and the trailing mark — a soft green badge + chevron (free), a
/// chevron (trial and subscriptions) or a green checkmark (Lifetime). Built
/// from the same pieces and type sizes as `SettingsRowLabel`, which has no
/// slot for a badge.
struct SettingsProRowLabel: View {
    let status: ProStatus

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowIcon(systemName: icon, tint: Theme.tileGreen)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.callout)
                    .foregroundStyle(Theme.textPrimary)
                subtitle
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            // No spacer: the texts own all the width the trailing mark
            // leaves, so the subtitle wraps only when it truly does not fit.
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) { trailing }
        }
        .settingsIconRowPadding()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        if case .trial = status { return "clock.fill" }
        return "suit.diamond.fill"
    }

    // MARK: - Texts

    /// The product name is a brand: the app's own display name + "Pro",
    /// never translated.
    private var productName: String {
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        return "\(name ?? "Calorie Tracker") Pro"
    }

    private var title: Text {
        switch status {
        case .free:
            return Text(verbatim: productName)
        case .trial:
            return Text("Pro · \(Text("Trial"))")
        case .subscribed(let plan, _), .cancelled(let plan, _):
            guard let plan else { return Text(verbatim: productName) }
            return Text("Pro · \(Text(plan.displayName))")
        case .lifetime:
            return Text("Pro · \(Text(PaywallPlan.lifetime.displayName))")
        }
    }

    private var subtitle: Text {
        switch status {
        case .free:
            // Only what Pro sells today; the scanner, the food database,
            // Apple Health, weight tracking and iCloud sync are free.
            return Text("All nutrients, trends & full history")
        case .trial(let endsAt):
            return Text("Ends \(ProRowDates.daysLeft(until: endsAt, locale: locale))")
        case .subscribed(_, let renewsAt):
            return Text("Renews \(ProRowDates.day(renewsAt, locale: locale))")
        case .cancelled(_, let until):
            return Text("Active until \(ProRowDates.day(until, locale: locale))")
        case .lifetime:
            return Text("Forever. Thank you!")
        }
    }

    // MARK: - Trailing

    @ViewBuilder
    private var trailing: some View {
        switch status {
        case .free(let trialAvailable):
            Text(trialAvailable ? "Try free" : "Unlock")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accentDeep)
                .badgeFit()
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.accentSoft))
            SettingsRowChevron()
        case .trial, .subscribed, .cancelled:
            SettingsRowChevron()
        case .lifetime:
            Image(systemName: "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
        }
    }
}

/// The small centred text link under the Pro row.
struct SettingsProLink: View {
    let title: LocalizedStringKey
    var isWorking = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(Theme.accentLabel)
                .opacity(isWorking ? 0 : 1)
                .overlay { if isWorking { ProgressView().controlSize(.small) } }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
        .frame(maxWidth: .infinity)
    }
}

/// Dates of the Pro row in the app language (environment locale, never the
/// process one).
enum ProRowDates {
    /// "Dec 24, 2027" in the language's own format.
    static func day(_ date: Date, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }

    /// "in 2 days" / "tomorrow" / "today" — whole calendar days from now,
    /// worded by the system so no language needs a hand-written plural table.
    static func daysLeft(until date: Date, now: Date = Date(), locale: Locale) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)
        ).day ?? 0
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        formatter.formattingContext = .middleOfSentence
        return formatter.localizedString(from: DateComponents(day: max(days, 0)))
    }
}

private struct ProRowStatesPreview: View {
    private func day(_ days: Int) -> Date { Date().addingTimeInterval(TimeInterval(days) * 86_400) }

    var body: some View {
        let states: [ProStatus] = [
            .free(trialAvailable: true), .free(trialAvailable: false), .trial(endsAt: day(2)),
            .subscribed(plan: .yearly, renewsAt: day(365)),
            .cancelled(plan: .monthly, until: day(19)), .lifetime
        ]
        ZStack {
            AppBackground()
            VStack(spacing: 12) {
                ForEach(Array(states.enumerated()), id: \.offset) { _, status in
                    SettingsProRowLabel(status: status)
                        .glassCard(cornerRadius: Theme.cornerRadius)
                }
                SettingsProLink(title: "Restore purchases") {}
            }
            .padding(20)
        }
    }
}

#Preview("States") { ProRowStatesPreview() }

#Preview("Dark") { ProRowStatesPreview().preferredColorScheme(.dark) }

#Preview("RTL") {
    ProRowStatesPreview()
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
}
