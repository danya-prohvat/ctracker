import SwiftUI

/// Text column beside the calorie ring: "Calories", the big remaining / over
/// number and its caption. `budget` is the day's calorie budget — the goal
/// plus that day's activity bonus (`CalorieBudget`), never the bare goal; nil
/// (no goal set) shows what was eaten instead.
struct DayRemainingColumn: View {
    let consumed: Double
    let budget: Double?
    let isToday: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Calories")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            if let budget {
                let remaining = budget - consumed
                Text(Format.kcal(abs(remaining)))
                    .font(.stat(.title))
                    .foregroundStyle(remaining >= 0 ? Theme.textPrimary : Theme.destructive)
                    .contentTransition(.numericText())
                Group {
                    if remaining >= 0 {
                        if isToday {
                            Text("remaining today")
                        } else {
                            Text("remaining that day")
                        }
                    } else {
                        if isToday {
                            Text("over today")
                        } else {
                            Text("over that day")
                        }
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
            } else {
                Text(Format.kcal(consumed))
                    .font(.stat(.title))
                    .foregroundStyle(Theme.textPrimary)
                if isToday {
                    Text("eaten today")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Text("eaten that day")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(alignment: .leading, spacing: 24) {
            DayRemainingColumn(consumed: 1320, budget: 2320, isToday: true)
            DayRemainingColumn(consumed: 2480, budget: 2320, isToday: false)
            DayRemainingColumn(consumed: 640, budget: nil, isToday: true)
        }
    }
}
