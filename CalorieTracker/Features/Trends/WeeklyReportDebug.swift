import SwiftUI
import SwiftData

extension View {
    /// DEBUG `-weeklyDebugScroll <name>`: scrolls the enclosing scroll view to
    /// this view, so a state below the fold can be screenshotted (`simctl`
    /// cannot scroll). Does nothing in release builds.
    @ViewBuilder
    func weeklyDebugScrollAnchor(_ name: String) -> some View {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "weeklyDebugScroll") == name {
            background(WeeklyDebugScrollAnchor())
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG

/// Launch arguments for checking the weekly summary on a simulator
/// (`simctl` cannot tap, and the card is only on offer three days a week):
///
/// - `-weeklyReportForce 1` — show the card whatever the weekday and whether
///   the week was already seen (the three-logged-days rule still applies).
/// - `-weeklyReportOpen 1` — the same, and open the report sheet at once.
/// - `-weeklyDebugFocuses 1` — give the seeded user the Energy + Bones
///   focuses as if they had been picked before the history began, so the
///   week carries key nutrients: locked teasers for free, real rows for
///   premium. Rewrites the nutrient tracking log — screenshots only.
/// - `-weeklyDebugReminders 1` — cover Today with Settings → Reminders
///   (its "How it works" card mentions the weekly summary).
///
/// - `-weeklyDebugScroll card|macros|nutrients` — scroll Today (card) or the
///   report sheet to that block.
///
/// The notification side (`-weeklyDebugPrintNotification`,
/// `-weeklyDebugAuthorize`, `-weeklyDebugRemindersOff`) lives in
/// `WeeklySummaryScheduler`.
enum WeeklyReportDebug {
    static var opensReport: Bool { UserDefaults.standard.bool(forKey: "weeklyReportOpen") }
    static var showsReminders: Bool { UserDefaults.standard.bool(forKey: "weeklyDebugReminders") }
    static var forcesCard: Bool {
        opensReport || showsReminders || UserDefaults.standard.bool(forKey: "weeklyReportForce")
    }

    @MainActor
    static func applyFocusesIfRequested(settings: UserSettings, in context: ModelContext) {
        guard UserDefaults.standard.bool(forKey: "weeklyDebugFocuses") else { return }
        if settings.keyNutrientIDs.isEmpty {
            NutrientAccessPolicy.saveFocuses([.energy, .bones], settings: settings)
        }
        // One baseline with today's set: every seeded day counts the key
        // nutrients this tier tracks, as for a user who chose them long ago.
        let baseline = [NutrientTrackingChange(dayKey: DayKey.beginning,
                                               enabledNutrients: settings.enabledNutrients)]
        guard settings.nutrientTrackingLog != baseline else { return }
        settings.nutrientTrackingLog = baseline
        try? context.save()
    }
}

/// Walks up to the hosting `UIScrollView` and puts this view under the bar.
private struct WeeklyDebugScrollAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak view] in
            guard let view else { return }
            var parent = view.superview
            while let current = parent, !(current is UIScrollView) { parent = current.superview }
            guard let scroll = parent as? UIScrollView else { return }
            let insets = scroll.adjustedContentInset
            let wanted = view.convert(CGPoint.zero, to: scroll).y - insets.top - 12
            let last = scroll.contentSize.height + insets.bottom - scroll.bounds.height
            scroll.setContentOffset(CGPoint(x: 0, y: max(-insets.top, min(wanted, last))), animated: false)
        }
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}
#endif
