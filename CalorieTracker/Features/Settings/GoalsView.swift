import SwiftUI
import SwiftData

/// Combined "Goals & nutrients" subpage (prototype): daily kcal/macro goals
/// with steppers, extra options kept from the spec (goal calculator, net
/// carbs) and per-nutrient tracking with mini steppers and toggles.
struct GoalsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [UserSettings]

    @State private var calories: Double = 2000
    @State private var protein: Double = 150
    @State private var fat: Double = 67
    @State private var carbs: Double = 200

    @State private var didLoad = false
    @State private var showCalculator = false

    private var settings: UserSettings? { settingsList.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let settings {
                    GoalsFocusCard(settings: settings)
                        .padding(.top, 8)
                }
                GoalsSectionCaption("Daily goals")
                    .padding(.top, 8)
                PlanEditor(
                    calories: $calories, protein: $protein, fat: $fat, carbs: $carbs
                )
                GoalsExtrasCard(showCalculator: $showCalculator, netCarbs: netCarbsBinding)
                if let settings {
                    NutrientGoalsSection(settings: settings)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .contentColumn()
        }
        .dismissesKeyboardOnTap()
        .contentMargins(.bottom, 110, for: .scrollContent)
        .background(AppBackground())
        .hidesFloatingTabBar()
        .detailNavBar(
            title: Text("Goals & nutrients"),
            onBack: { dismiss() }
        )
        .onAppear(perform: loadOnce)
        .onChange(of: calories) { persistGoals() }
        .onChange(of: protein) { persistGoals() }
        .onChange(of: fat) { persistGoals() }
        .onChange(of: carbs) { persistGoals() }
        .adaptiveSheet(isPresented: $showCalculator) {
            GoalsCalculatorSheet(settings: settings, unitSystem: settings?.unitSystem ?? .metric) { plan in
                calories = plan.calories
                protein = plan.protein
                fat = plan.fat
                carbs = plan.carbs
            }
        }
    }

    // MARK: - Bindings & persistence

    private var netCarbsBinding: Binding<Bool> {
        Binding(
            get: { settings?.netCarbsEnabled ?? false },
            set: { newValue in
                settings?.netCarbsEnabled = newValue
                try? context.save()
            }
        )
    }

    private func loadOnce() {
        guard !didLoad else { return }
        if settingsList.isEmpty {
            _ = UserSettings.current(in: context)
            try? context.save()
        }
        calories = settings?.calorieGoal ?? 2000
        protein = settings?.proteinGoal ?? 150
        fat = settings?.fatGoal ?? 67
        carbs = settings?.carbGoal ?? 200
        didLoad = true
    }

    /// Soft validation: calories must stay positive, but a macro of 0 is a
    /// legitimate goal (e.g. zero-carb) and persists — the editor recomputes
    /// calories from macros, so dropping the 0 would break the kcal = P·4 +
    /// F·9 + C·4 identity on the next open. Ring/progress code treats a
    /// non-positive goal like a missing one (guards on `goal > 0`), so 0 never
    /// divides.
    private func persistGoals() {
        guard didLoad, let settings else { return }
        if calories > 0 { settings.calorieGoal = calories }
        if protein >= 0 { settings.proteinGoal = protein }
        if fat >= 0 { settings.fatGoal = fat }
        if carbs >= 0 { settings.carbGoal = carbs }
        try? context.save()
    }
}

#Preview {
    NavigationStack {
        GoalsView()
    }
    .modelContainer(PreviewData.container)
}
