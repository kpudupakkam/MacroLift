import SwiftUI

struct AccountSheetView: View {
    @Environment(\.dismiss) private var dismiss

    // Macro goals persisted
    @AppStorage("goalProtein")  private var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    private var goalCarbs:    Double = 200
    @AppStorage("goalFat")      private var goalFat:      Double = 60
    @AppStorage("goalCalories") private var goalCalories: Double = 2200

    // Hydration (new) – store in OUNCES; NutritionView converts to ml
    @AppStorage("goalHydrationOz") private var goalHydrationOz: Double = 100  // default ~3L

    // Auth
    @AppStorage("auth.loggedIn") private var loggedIn = false
    @AppStorage("auth.email") private var storedEmail = ""
    @AppStorage("auth.password") private var storedPassword = ""

    // Body metrics
    @AppStorage("user.height") private var heightInches: Double = 70
    @AppStorage("user.weight") private var weightPounds: Double = 180
    @AppStorage("user.age")    private var ageYears: Int = 25

    // Preferences
    @AppStorage("prefs.useMetric") private var useMetric = false
    @AppStorage("prefs.notifications") private var notificationsEnabled = false
    @AppStorage("prefs.showFavoritesFirst") private var showFavoritesFirst = true

    // Working copies (Ints for wheel pickers)
    @State private var proteinInt: Int = 150
    @State private var carbsInt: Int = 200
    @State private var fatInt: Int = 60
    @State private var caloriesInt: Int = 2200
    @State private var weightInt: Int = 180
    @State private var hydrationGoalOzInt: Int = 100

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                Form {
                    AccountSectionView(
                        email: storedEmail,
                        onSignOut: {
                            storedEmail = ""
                            storedPassword = ""
                            loggedIn = false
                        }
                    )
                    BodyMetricsSectionView(
                        age: $ageYears,
                        heightInches: $heightInches,
                        weightInt: $weightInt
                    )
                    GoalsSectionView(
                        protein: $proteinInt,
                        carbs: $carbsInt,
                        fat: $fatInt,
                        calories: $caloriesInt
                    )
                    HydrationGoalSectionView(hydrationOz: $hydrationGoalOzInt)
                    PreferencesSectionView(
                        useMetric: $useMetric,
                        notifications: $notificationsEnabled,
                        showFavoritesFirst: $showFavoritesFirst
                    )
                }
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
            .navigationTitle("Account")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear {
            proteinInt = Int(goalProtein)
            carbsInt   = Int(goalCarbs)
            fatInt     = Int(goalFat)
            caloriesInt = Int(goalCalories)
            weightInt  = Int(weightPounds)
            hydrationGoalOzInt = Int(goalHydrationOz)
        }
        .onChange(of: proteinInt)        { goalProtein      = Double(proteinInt) }
        .onChange(of: carbsInt)          { goalCarbs        = Double(carbsInt) }
        .onChange(of: fatInt)            { goalFat          = Double(fatInt) }
        .onChange(of: caloriesInt)       { goalCalories     = Double(caloriesInt) }
        .onChange(of: weightInt)         { weightPounds     = Double(weightInt) }
        .onChange(of: hydrationGoalOzInt){ goalHydrationOz  = Double(hydrationGoalOzInt) }
    }
}

// NOTE: Removed previously commented-out MacroGoalRow block to fix the unterminated '/*' comment error.
// If you still need that legacy component, re-add it WITH a matching closing '*/' or without block comments.
