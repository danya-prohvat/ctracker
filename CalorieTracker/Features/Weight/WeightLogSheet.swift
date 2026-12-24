import SwiftUI
import SwiftData

/// Log, correct or delete the weight of one day: the number prefilled with
/// the last known weight, steppers of one tenth, Save. One weigh-in per day —
/// saving a day that has one replaces its value (`WeightStore`, the single
/// writer); a corrected Apple Health reading becomes a weigh-in typed in the
/// app. No Close button: swipe down closes (user decision 2026-09-27).
struct WeightLogSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) var locale
    @Query private var settingsList: [UserSettings]

    let request: WeightLogRequest

    // Internal (not private): the layout lives in WeightLogSheet+Content.swift.
    @State var day: Date
    @State var text = ""
    /// What the field was filled with for an existing weigh-in: saving it
    /// untouched rewrites nothing (a lbs round trip would drift the kilograms).
    @State private var loadedText: String?
    @State var existing: WeighIn?
    /// The newest weigh-in before the chosen day — the "since last" line.
    @State var previous: WeighIn?
    /// The newest weigh-in, else the profile weight: where the field and the
    /// steppers start when nothing precedes the chosen day.
    @State var knownKg: Double?
    @State var pendingDelete: WeighIn?
    @State private var detent: PresentationDetent
    @FocusState var fieldFocused: Bool

    init(request: WeightLogRequest) {
        self.request = request
        let start = DayKey.date(from: request.dayKey) ?? Calendar.current.startOfDay(for: Date())
        _day = State(initialValue: start)
        _detent = State(initialValue: Self.compactDetent(for: request))
    }

    private static func compactDetent(for request: WeightLogRequest) -> PresentationDetent {
        .height(request.allowsDatePick ? 390 : 340)
    }

    var settings: UserSettings? { settingsList.first }
    var unitSystem: UnitSystem { settings?.unitSystem ?? .metric }
    var dayKey: String { DayKey.string(from: day) }

    /// The typed number in the user's units, when it parses.
    var typedValue: Double? { Format.parse(text) }

    private var typedKg: Double? {
        guard let typedValue else { return nil }
        let kg = WeightFormat.kilograms(fromDisplay: typedValue, unitSystem: unitSystem)
        return WeightFormat.validKg.contains(kg) ? kg : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .contentColumn(440)
            }
            .scrollBounceBehavior(.basedOnSize)
            .dismissesKeyboardOnTap()
            .background(AppBackground())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                QuantityActionBar(
                    ctaTitle: "Save",
                    isEnabled: typedKg != nil,
                    onDelete: existing == nil ? nil : { pendingDelete = existing },
                    onCommit: save
                )
            }
            .navigationTitle("Weight")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Theme.accentLabel)
        }
        // The compact height shows the whole form; typing lifts the sheet so
        // the number stays above the keyboard.
        .presentationDetents([Self.compactDetent(for: request), .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onAppear { load(initial: true) }
        .onChange(of: day) { load(initial: false) }
        .onChange(of: fieldFocused) { _, focused in
            if focused { detent = .large }
        }
        .confirmDeleteWeighIn($pendingDelete, unitSystem: unitSystem, onConfirm: delete)
    }

    // MARK: - Data

    /// Loads the chosen day: its weigh-in (shown for correction) and the one
    /// before it. A day without a weigh-in keeps what is typed; the very
    /// first load prefills the last known weight.
    private func load(initial: Bool) {
        let key = dayKey
        existing = WeightStore.weighIn(on: key, in: context)
        previous = WeightStore.weighIn(before: key, in: context)
        knownKg = WeightStore.latest(in: context)?.weightKg
            ?? UserSettings.current(in: context).profileWeightKg
        if let existing {
            let filled = Format.editable(WeightFormat.display(existing.weightKg, unitSystem: unitSystem))
            text = filled
            loadedText = filled
            return
        }
        loadedText = nil
        guard initial else { return }
        if let known = previous?.weightKg ?? knownKg {
            text = Format.editable(WeightFormat.display(known, unitSystem: unitSystem))
        } else {
            // Nothing to start from: go straight to typing.
            fieldFocused = true
        }
    }

    private func save() {
        guard let kg = typedKg else { return }
        Haptics.success()
        if text != loadedText {
            WeightStore.log(kg: kg, dayKey: dayKey, date: logDate, in: context)
        }
        dismiss()
    }

    /// Today is stamped with the moment of logging; a back-filled day keeps
    /// the stamp of its typed weigh-in, or gets noon of that day. The time of
    /// an Apple Health reading is not reused: the typed entry that replaces
    /// the reading syncs, and that time was read from Health.
    private var logDate: Date {
        if dayKey == DayKey.today { return Date() }
        if let existing, !existing.isImported { return existing.loggedAt }
        return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }

    private func delete(_ entry: WeighIn) {
        existing = nil
        WeightStore.delete(entry, in: context)
        dismiss()
    }
}

#if DEBUG
#Preview("Today") {
    Color.clear
        .adaptiveSheet(isPresented: .constant(true)) {
            WeightLogSheet(request: WeightLogRequest())
        }
        .modelContainer(WeightPreviewData.container())
}

#Preview("Pick a day · US") {
    Color.clear
        .adaptiveSheet(isPresented: .constant(true)) {
            WeightLogSheet(request: WeightLogRequest(allowsDatePick: true))
        }
        .modelContainer(WeightPreviewData.container(unitSystem: .us))
}
#endif
