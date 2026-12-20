import SwiftUI
import SwiftData

/// The focus picker as a modal (Goals & nutrients card, Today "Edit"): same
/// `FocusPickerContent` as onboarding, Save applies `NutrientAccessPolicy`
/// (key nutrients recomputed, the free key nutrient switched forward via the
/// tracking log). Closing by swipe changes nothing.
struct FocusPickerSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let settings: UserSettings

    @State private var focuses: [NutrientFocus]

    init(settings: UserSettings) {
        self.settings = settings
        let stored = settings.focuses
        _focuses = State(initialValue: stored.isEmpty
                         ? KeyNutrientMapper.preselected(for: settings.profileDiet)
                         : stored)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Pick up to 3 — we'll build your key nutrients around them.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    FocusPickerContent(focuses: $focuses)
                }
                .padding(20)
                .contentColumn()
            }
            .contentMargins(.bottom, 24, for: .scrollContent)
            .background(AppBackground())
            .navigationTitle("What matters to you?")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ProductFormCTABar(title: "Save", enabled: !focuses.isEmpty) { save() }
            }
            .tint(Theme.accentLabel)
        }
        .presentationDragIndicator(.visible)
    }

    private func save() {
        NutrientAccessPolicy.saveFocuses(focuses, settings: settings)
        try? context.save()
        dismiss()
    }
}

#Preview {
    FocusPickerSheet(settings: UserSettings())
        .modelContainer(PreviewData.container)
}
