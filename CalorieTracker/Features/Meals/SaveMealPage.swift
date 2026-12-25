import SwiftUI
import SwiftData

/// "Save as meal": a name and the day's foods, all ticked — untick what does
/// not belong and save. The totals card follows the ticks. Shown as a sheet
/// from under a day's diary (`SaveMealSheet`) and as a pushed page from "My
/// meals" in Add food; both check the free limit before opening, the check
/// here is the last line (a meal synced in meanwhile). The host gives it the
/// navigation bar; `dismiss` closes the sheet or pops the page.
struct SaveMealPage: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Query private var settingsList: [UserSettings]
    @Query private var meals: [SavedMeal]

    let draft: MealDraft
    var onSaved: () -> Void = {}

    @State private var name = ""
    @State private var selected: Set<UUID>
    @State private var showingPaywall = false
    @State private var todayKey = DayKey.today
    @FocusState private var nameFocused: Bool

    init(draft: MealDraft, onSaved: @escaping () -> Void = {}) {
        self.draft = draft
        self.onSaved = onSaved
        _selected = State(initialValue: Set(draft.items.map(\.id)))
    }

    private var unitSystem: UnitSystem { settingsList.first?.unitSystem ?? .metric }
    private var allowance: MealAllowance {
        MealAllowance(count: meals.count, settings: settingsList.first)
    }
    /// Ticked foods, in diary order.
    private var chosen: [SavedMealItem] { draft.items.filter { selected.contains($0.id) } }
    private var allSelected: Bool { selected.count == draft.items.count }
    private var hasName: Bool { !MealStore.cleanName(name).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MealNameCard(name: $name, focused: $nameFocused) { nameFocused = false }
                    .padding(.bottom, 16)
                MealSummaryCard(items: chosen)
                    .padding(.bottom, 22)
                captionRow
                    .padding(.bottom, 10)
                list
                MealAllowanceNote(allowance: allowance)
                    .padding(.top, 14)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .contentColumn()
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissesKeyboardOnTap()
        .background(AppBackground())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Live as soon as a food is ticked: without a name the tap
            // goes to the name field instead of leaving a dead button.
            ProductFormCTABar(title: "Save meal", enabled: !chosen.isEmpty, action: save)
        }
        .sensoryFeedback(.selection, trigger: selected)
        .onPossibleDayChange { todayKey = DayKey.today }
        .adaptiveSheet(isPresented: $showingPaywall) { PaywallView(placement: .mealsSave) }
        .task {
            #if DEBUG
            if ["saveNow", "newNow"].contains(MealsDebug.route), MealsDebug.claim("saveNow") {
                name = "Weekday lunch"
                save()
            }
            #endif
        }
    }

    /// The source day on the left ("Today", "Yesterday", "4 November"), the
    /// all / none switch on the right.
    private var captionRow: some View {
        HStack(spacing: 12) {
            sourceLabel
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .textCase(.uppercase)
            Spacer(minLength: 8)
            Button(allSelected ? "Deselect all" : "Select all") {
                selected = allSelected ? [] : Set(draft.items.map(\.id))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accentLabel)
        }
        .padding(.horizontal, 6)
    }

    private var sourceLabel: Text {
        if draft.dayKey == todayKey { return Text("Today") }
        return Text(verbatim: PreviousDaySection.title(for: draft.dayKey, todayKey: todayKey,
                                                       locale: locale))
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(draft.items.enumerated()), id: \.element.id) { index, item in
                let isOn = selected.contains(item.id)
                Button {
                    if isOn { selected.remove(item.id) } else { selected.insert(item.id) }
                } label: {
                    MealFoodRow(item: item, unitSystem: unitSystem, isSelected: isOn)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                if index < draft.items.count - 1 {
                    Rectangle()
                        .fill(Theme.separator)
                        .frame(height: 1)
                }
            }
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
        .animation(.snappy(duration: 0.2), value: selected)
    }

    private func save() {
        guard !chosen.isEmpty else { return }
        guard hasName else {
            nameFocused = true
            return
        }
        guard allowance.canCreate else {
            showingPaywall = true
            return
        }
        guard MealStore.create(name: name, items: chosen, in: context) != nil else { return }
        Haptics.success()
        onSaved()
        dismiss()
    }
}
