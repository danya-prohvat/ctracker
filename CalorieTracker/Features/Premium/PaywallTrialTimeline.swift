import SwiftUI

/// What happens during the free trial, under the plan rows — shown only while
/// the selected plan carries a store-confirmed trial. The day numbers come
/// from the store product's trial length, never a constant.
struct PaywallTrialTimeline: View {
    let trialDays: Int

    var body: some View {
        // A grid, so the second column starts level even where one day label
        // is wider than the rest ("Сьогодні" / "День 2").
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 14) {
            row(icon: "lock.open.fill", when: Text("Today"), what: "Full access starts")
            if trialDays > 2 {
                row(icon: "bell.fill", when: Text("Day \(trialDays - 1)"), what: "We'll remind you before it ends")
            } else {
                row(icon: "bell.fill", when: Text("Tomorrow"), what: "We'll remind you before it ends")
            }
            row(icon: "creditcard.fill", when: Text("Day \(trialDays)"),
                what: "Subscription starts, cancel anytime before")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .fill(Theme.accentSoft)
        )
        .accessibilityElement(children: .combine)
    }

    private func row(icon: String, when: Text, what: LocalizedStringKey) -> some View {
        GridRow {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accentDeep)
                .frame(width: 20)
            when
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accentDeep)
                .frame(minWidth: 56, alignment: .leading)
            Text(what)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        PaywallTrialTimeline(trialDays: 3)
            .padding(20)
    }
}
