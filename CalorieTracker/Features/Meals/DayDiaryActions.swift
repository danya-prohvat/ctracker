import SwiftUI
import SwiftData

/// Actions under a day's diary list (release 1.1): "Save as meal" — the day's
/// foods into a named meal — and, on any day but today, "Copy to today": the
/// same foods logged again today after a confirmation that names the count
/// (a duplicated day by accident costs more than one extra tap). Two quiet
/// soft-green chips, deliberately smaller than anything in the list above.
/// Placed by `DayView` under the list, only when the day has entries; owns
/// its top padding.
///
/// Copying is free. Saving is gated on the free meal limit: at three meals
/// the chip shows a lock with "3 of 3 free meals used" under it and opens the
/// paywall instead of the sheet.
struct DayDiaryActions: View {
    let dayKey: String
    let isToday: Bool
    let entries: [DiaryEntry]

    @Environment(\.modelContext) private var context
    @Query private var meals: [SavedMeal]
    @Query private var settingsList: [UserSettings]

    @State private var draft: MealDraft?
    @State private var showingPaywall = false
    @State private var confirmingCopy = false
    /// Briefly true after a save: the chip says where the meal went.
    @State private var justSaved = false
    /// Stays true once the day was copied, for as long as this screen lives —
    /// the chip turns into a receipt and cannot be hit twice.
    @State private var didCopy = false
    #if DEBUG
    @State private var debugPastDay: MealsDebug.PastDay?
    #endif

    private var allowance: MealAllowance {
        MealAllowance(count: meals.count, settings: settingsList.first)
    }

    var body: some View {
        VStack(spacing: 8) {
            // Side by side; long localizations stack instead of shrinking.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { chips }
                VStack(spacing: 8) { chips }
            }
            if !allowance.canCreate {
                MealAllowanceNote(allowance: allowance)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .animation(.snappy(duration: 0.3), value: justSaved)
        .animation(.snappy(duration: 0.3), value: didCopy)
        .adaptiveSheet(item: $draft) { draft in
            SaveMealSheet(draft: draft, onSaved: showSaved)
        }
        .adaptiveSheet(isPresented: $showingPaywall, onDismiss: presentDraftIfAllowed) {
            PaywallView(placement: .mealsDay)
        }
        .alert("Copy to today?", isPresented: $confirmingCopy) {
            Button("Copy", action: copyToToday)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(entries.count) items will be added to today's diary.")
        }
        // A day change must not rebuild the day under an open sheet or alert.
        .preference(key: CardModalOpenKey.self,
                    value: draft != nil || showingPaywall || confirmingCopy)
        .modifier(debugRoutes)
    }

    @ViewBuilder
    private var chips: some View {
        if justSaved {
            DayActionChip(title: "Saved to My meals", systemImage: "checkmark", isReceipt: true) {}
        } else {
            DayActionChip(title: "Save as meal",
                          systemImage: allowance.canCreate ? "fork.knife" : "lock.fill",
                          action: startSave)
        }
        if !isToday {
            if didCopy {
                DayActionChip(title: "Copied to today", systemImage: "checkmark", isReceipt: true) {}
            } else {
                DayActionChip(title: "Copy to today", systemImage: "plus.square.on.square") {
                    confirmingCopy = true
                }
            }
        }
    }

    // MARK: - Actions

    private func startSave() {
        if allowance.canCreate { presentDraft() } else { showingPaywall = true }
    }

    private func presentDraft() {
        draft = MealDraft(dayKey: dayKey, entries: entries)
    }

    /// Paywall closed: a user who has just upgraded goes straight on.
    private func presentDraftIfAllowed() {
        if allowance.canCreate { presentDraft() }
    }

    private func showSaved() {
        justSaved = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            justSaved = false
        }
    }

    /// "Today" is read at the tap, so a screen left open past midnight still
    /// copies into the real current day.
    private func copyToToday() {
        guard !didCopy else { return }
        didCopy = true
        MealStore.repeatEntries(entries, on: DayKey.today, in: context)
    }

    private var debugRoutes: some ViewModifier {
        #if DEBUG
        MealsDebugDayRoutes(isToday: isToday, pastDay: $debugPastDay) { action in
            switch action {
            case .save: startSave()
            case .askCopy: confirmingCopy = true
            case .copy: copyToToday()
            case .receipts: justSaved = true; didCopy = true
            }
        }
        #else
        EmptyModifier()
        #endif
    }
}

/// A small soft-green capsule: secondary by size (footnote text, 36 pt) and
/// by fill. The press effect is the touch-down one — these sit in the Today
/// scroll, where `isPressed` comes too late for a quick tap (the same fix as
/// the Today empty-state buttons). A receipt ("Copied to today") is the same
/// shape in neutral gray and is not a button.
struct DayActionChip: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isReceipt = false
    let action: () -> Void

    var body: some View {
        Group {
            if isReceipt {
                label
            } else {
                Button(action: action) { label }
                    .buttonStyle(.plain)
                    .instantPressEffect()
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
    }

    private var label: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
            Text(title)
                .font(.footnote.weight(.semibold))
                .badgeFit()
        }
        .foregroundStyle(isReceipt ? Theme.textSecondary : Theme.accentDeep)
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(Capsule().fill(isReceipt ? Theme.stepperFill : Theme.accentSoft))
        .contentShape(Capsule())
    }
}

#if DEBUG
#Preview {
    MealsPreviewData.DayActionsHost(isToday: false)
        .modelContainer(MealsPreviewData.container)
}

#Preview("Dark, RTL ar") {
    MealsPreviewData.DayActionsHost(isToday: false)
        .modelContainer(MealsPreviewData.container)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}
#endif
