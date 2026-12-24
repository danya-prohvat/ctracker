import SwiftUI
import SwiftData

#if DEBUG
/// DEBUG launch arguments of the weight feature (simulator screenshots —
/// `simctl` cannot tap):
/// `-weightScreen 1` pushes the progress screen from the Today card;
/// `-weightLog 1` opens today's log sheet from the Today card;
/// `-weightScreenLog 1` opens the log sheet (with the date picker) on the progress screen;
/// `-weightRange 30|90|all` preselects the chart range;
/// `-weightScroll 1` scrolls the progress screen down to the history list;
/// `-weightSelect 1` shows the chart with a weigh-in picked, as after a tap;
/// `-weightState legacy|notarget|reached|single|gain|regain|none` rewrites the
/// store into one of the card's states before the first frame (destructive —
/// simulator data only);
/// `-weightSeedImported 1` adds Apple Health readings (`ImportedWeighIn`, in
/// the device's `HealthDeviceData` file) on up to six recent days that have
/// no weigh-in — HealthKit cannot be driven on the simulator, and this shows
/// the two kinds as one list. With `-seedSample 1` they land on the days the
/// sample data skips.
enum WeightDebug {
    private static let defaults = UserDefaults.standard

    static var opensScreen: Bool { defaults.bool(forKey: "weightScreen") }
    static var opensLog: Bool { defaults.bool(forKey: "weightLog") }
    static var opensScreenLog: Bool { defaults.bool(forKey: "weightScreenLog") }
    static var scrollsToHistory: Bool { defaults.bool(forKey: "weightScroll") }
    static var selectsPoint: Bool { defaults.bool(forKey: "weightSelect") }

    static var range: WeightRange? {
        switch defaults.string(forKey: "weightRange") {
        case "30": return .month
        case "90": return .quarter
        case "all": return .all
        default: return nil
        }
    }

    private static var didApplyState = false

    @MainActor
    static func applyState(in context: ModelContext) {
        guard !didApplyState, let state = defaults.string(forKey: "weightState") else { return }
        didApplyState = true
        let settings = UserSettings.current(in: context)
        // Newest first, both kinds.
        let entries = Array(WeightStore.entries(since: DayKey.beginning, in: context).reversed())
        let current = entries.first?.weightKg ?? settings.profileWeightKg ?? 80
        switch state {
        case "legacy":
            WeightStore.deleteAll(in: context)
        case "single":
            entries.dropFirst().forEach { WeightStore.delete($0, in: context) }
        case "none":
            WeightStore.deleteAll(in: context)
            settings.clearBodyProfile()
        case "notarget":
            settings.profileTargetWeightKg = nil
            settings.profileGoal = .maintain
        case "reached":
            settings.profileTargetWeightKg = current + 1
            settings.profileGoal = .lose
        case "gain":
            settings.profileTargetWeightKg = current + 6
            settings.profileGoal = .gain
        case "regain":
            // A gain goal below the first weigh-in: no bar "from start to goal".
            settings.profileTargetWeightKg = current + 2
            settings.profileGoal = .gain
        default:
            break
        }
        try? context.save()
    }

    /// `-weightSeedImported 1`; called from `RootView` right after the
    /// sample data is seeded. Idempotent: a day that has a weigh-in is skipped.
    @MainActor
    static func seedImportedIfRequested(in context: ModelContext) {
        guard defaults.bool(forKey: "weightSeedImported") else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var added = 0
        for offset in 1..<30 where added < 6 {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayKey = DayKey.string(from: day)
            guard WeightStore.weighIn(on: dayKey, in: context) == nil else { continue }
            // A little above the weigh-in before it, so the rows stand out.
            let before = WeightStore.weighIn(before: dayKey, in: context)?.weightKg
            let kg = Format.round1((before ?? UserSettings.current(in: context).profileWeightKg ?? 80) + 0.2)
            let morning = calendar.date(bySettingHour: 7, minute: 10, second: 0, of: day) ?? day
            WeightStore.logImported(kg: kg, dayKey: dayKey, date: morning,
                                    sampleID: "debug-\(dayKey)")
            added += 1
        }
    }
}

private struct WeightCardDebugHooks: ViewModifier {
    @Environment(\.modelContext) private var context
    @Binding var logRequest: WeightLogRequest?
    @State private var showsScreen = false
    @State private var didRun = false

    func body(content: Content) -> some View {
        Group {
            // The extra destination exists only in a launch that asks for it,
            // so ordinary debug runs navigate exactly like release.
            if WeightDebug.opensScreen {
                content.navigationDestination(isPresented: $showsScreen) { WeightProgressView() }
            } else {
                content
            }
        }
        .onAppear {
            WeightDebug.applyState(in: context)
            guard !didRun else { return }
            didRun = true
            if WeightDebug.opensScreen { showsScreen = true }
            if WeightDebug.opensLog { logRequest = WeightLogRequest() }
        }
    }
}

private struct WeightScreenDebugHooks: ViewModifier {
    let proxy: ScrollViewProxy
    @Binding var range: WeightRange?
    @Binding var logRequest: WeightLogRequest?
    @State private var didRun = false

    func body(content: Content) -> some View {
        content.task {
            guard !didRun else { return }
            didRun = true
            if let preset = WeightDebug.range { range = preset }
            if WeightDebug.opensScreenLog { logRequest = WeightLogRequest(allowsDatePick: true) }
            if WeightDebug.scrollsToHistory {
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo(WeightProgressView.historyAnchor, anchor: .top)
            }
        }
    }
}
#endif

extension View {
    /// DEBUG launch-argument hooks of the Today weight card; nothing in release.
    @ViewBuilder
    func weightCardDebugHooks(logRequest: Binding<WeightLogRequest?>) -> some View {
        #if DEBUG
        modifier(WeightCardDebugHooks(logRequest: logRequest))
        #else
        self
        #endif
    }

    /// The same for the progress screen.
    @ViewBuilder
    func weightScreenDebugHooks(proxy: ScrollViewProxy, range: Binding<WeightRange?>,
                                logRequest: Binding<WeightLogRequest?>) -> some View {
        #if DEBUG
        modifier(WeightScreenDebugHooks(proxy: proxy, range: range, logRequest: logRequest))
        #else
        self
        #endif
    }
}
