import SwiftUI
import SwiftData

/// What a new meal is built from: the foods of one diary day, frozen as
/// values at the moment the form was asked for — the form never holds a
/// diary model, and the ids stay stable while it is open.
struct MealDraft: Identifiable, Hashable {
    let id = UUID()
    /// The day the foods come from (names the list in the sheet).
    let dayKey: String
    let items: [SavedMealItem]

    init(dayKey: String, items: [SavedMealItem]) {
        self.dayKey = dayKey
        self.items = items
    }

    init(dayKey: String, entries: [DiaryEntry]) {
        self.init(dayKey: dayKey, items: entries.map { SavedMealItem(entry: $0) })
    }
}

/// The save-as-meal form as a sheet (from under a day's diary): its own
/// navigation stack, closed by swipe-down — no Cancel button.
struct SaveMealSheet: View {
    let draft: MealDraft
    var onSaved: () -> Void = {}

    var body: some View {
        NavigationStack {
            SaveMealPage(draft: draft, onSaved: onSaved)
                .navigationTitle("New meal")
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDragIndicator(.visible)
    }
}

#if DEBUG
#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            SaveMealSheet(draft: MealsPreviewData.draft)
        }
        .modelContainer(MealsPreviewData.container)
}

#Preview("RTL ar") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            SaveMealSheet(draft: MealsPreviewData.draft)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
        .modelContainer(MealsPreviewData.container)
}
#endif
