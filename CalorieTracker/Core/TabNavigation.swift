import SwiftUI

private struct SelectTabKey: EnvironmentKey {
    static let defaultValue: (AppTab) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Switches the root tab from anywhere below `RootView`, e.g. the weekly
    /// summary card on Today opening Trends: `selectTab(.trends)`.
    var selectTab: (AppTab) -> Void {
        get { self[SelectTabKey.self] }
        set { self[SelectTabKey.self] = newValue }
    }
}
