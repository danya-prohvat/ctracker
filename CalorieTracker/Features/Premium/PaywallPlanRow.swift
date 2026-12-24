import SwiftUI

/// Compact selectable plan row (radio style). Prices come exclusively from the
/// store: `quote == nil` + `isLoadingQuotes` → skeleton, `quote == nil` after
/// loading → "—" (plan unavailable), otherwise the real localized price.
struct PaywallPlanRow: View {
    let plan: PaywallPlan
    let quote: PaywallPlanQuote?
    let isLoadingQuotes: Bool
    let isSelected: Bool
    /// From `PaywallMetrics` — tighter on short screens.
    var verticalPadding: CGFloat = 13
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            // Explicit gaps instead of stack spacing: the spacer between the
            // two columns must not add a gap on each side, or the lifetime
            // captions wrap on an iPhone SE.
            HStack(spacing: 0) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Theme.accent : Theme.textTertiary)
                    .padding(.trailing, 12)

                VStack(alignment: .leading, spacing: 3) {
                    titleLabel
                    if plan == .lifetime {
                        Text("One-time purchase")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    } else if let trial = quote?.trialLabel(locale: locale) {
                        Text("Free for \(trial)")
                            .font(.caption)
                            .foregroundStyle(Theme.accentDeep)
                    } else if reservesSecondLine {
                        Text(verbatim: " ")
                            .font(.caption)
                            .accessibilityHidden(true)
                    }
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 3) {
                    price
                        .font(.stat(.subheadline, .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.trailing)
                    priceDetail
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .stroke(isSelected ? Theme.accent : Theme.separator,
                            lineWidth: isSelected ? 2 : 1)
            )
            // The pill rides the top border instead of taking a line of its
            // own inside the row (release 1.1): beside the title it never
            // fit together with the price, and under it the row grew to
            // three lines. Lifted by a fixed 7 pt — enough to clear the
            // title and the price below it in long languages ("BESTES
            // ANGEBOT" spans both), not enough to touch the row above.
            .overlay(alignment: .top) {
                if plan == .yearly {
                    bestValueBadge.offset(y: -7)
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// The yearly row gains a second line (trial, per-month price) with its
    /// quote; its skeleton holds that height, so the page doesn't move when
    /// prices arrive.
    private var reservesSecondLine: Bool {
        plan == .yearly && quote == nil && isLoadingQuotes
    }

    /// Store product title when the store provided one, static name otherwise.
    private var titleText: Text {
        if let title = quote?.title {
            Text(verbatim: title)
        } else {
            Text(plan.displayName)
        }
    }

    private var titleLabel: some View {
        titleText
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
    }

    private var bestValueBadge: some View {
        Text("BEST VALUE")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .badgeFit()
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.accent))
            // The pill hangs over the row by a fixed offset, so it stops
            // growing where it would cover the title and the price.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder private var price: some View {
        if let quote {
            priceText(for: quote)
        } else if isLoadingQuotes {
            // Dummy width for the skeleton bar; never visible under redaction.
            Text(verbatim: "0.00 / xxxx")
                .redacted(reason: .placeholder)
        } else {
            Text(verbatim: "—")
        }
    }

    private func priceText(for quote: PaywallPlanQuote) -> Text {
        switch plan {
        case .weekly: Text("\(quote.price) / week")
        case .monthly: Text("\(quote.price) / month")
        case .yearly: Text("\(quote.price) / year")
        case .lifetime: Text(verbatim: quote.price)
        }
    }

    @ViewBuilder private var priceDetail: some View {
        if plan == .lifetime {
            Text("Pay once, keep forever")
        } else if let perMonth = quote?.pricePerMonth {
            Text("\(perMonth) / month")
        } else if reservesSecondLine {
            Text(verbatim: "0.00 / xxxx")
                .redacted(reason: .placeholder)
                .accessibilityHidden(true)
        }
    }
}
