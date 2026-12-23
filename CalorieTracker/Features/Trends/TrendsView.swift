import SwiftUI

/// "Trends" tab root (release 1.1) — placeholder; the real screen replaces
/// this file. Already wired into `RootView` and the tab bar.
struct TrendsView: View {
    var body: some View {
        NavigationStack {
            Color.clear
                .background(AppBackground())
                .largeTitleScreen("Trends")
        }
    }
}
