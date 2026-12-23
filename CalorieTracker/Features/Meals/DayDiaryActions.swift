import SwiftUI

/// Actions under a day's diary list (release 1.1): "Save as meal" and, on a
/// past day, "Copy to today" — placeholder; the real view replaces this file.
/// Already placed in `DayView`'s Logged section, shown only when the day has
/// entries. Owns its own top padding.
struct DayDiaryActions: View {
    let dayKey: String
    let isToday: Bool
    let entries: [DiaryEntry]

    var body: some View { EmptyView() }
}
