import SwiftUI

/// Raised by a card inside `DayView` while a sheet or paywall it presents is
/// up, so a day change waits until it is closed (see `TodayView`): the reset
/// rebuilds `DayView` and would tear the sheet down with it.
struct CardModalOpenKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
