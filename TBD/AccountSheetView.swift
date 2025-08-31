import SwiftUI

struct AccountSheetView: View {
    @Environment(\.dismiss) private var dismiss

    // Use @AppStorage to persist macro goals and sync with NutritionView
    @AppStorage("goalProtein")  private var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    private var goalCarbs:    Double = 200
    @AppStorage("goalFat")      private var goalFat:      Double = 60
    @AppStorage("goalCalories") private var goalCalories: Double = 2200

    @AppStorage("auth.loggedIn") private var loggedIn = false
    @AppStorage("auth.email") private var storedEmail = ""
    @AppStorage("auth.password") private var storedPassword = ""

    @AppStorage("user.height") private var heightInches: Double = 70
    @AppStorage("user.weight") private var weightPounds: Double = 180
    @AppStorage("user.age")    private var ageYears: Int = 25

    @AppStorage("prefs.useMetric") private var useMetric = false
    @AppStorage("prefs.notifications") private var notificationsEnabled = false
    @AppStorage("prefs.showFavoritesFirst") private var showFavoritesFirst = true

    // For editing in the UI
    @State private var proteinInt: Int = 150
    @State private var carbsInt: Int = 200
    @State private var fatInt: Int = 60
    @State private var caloriesInt: Int = 2200
    @State private var weightInt: Int = 180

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
                    // --- Macro Goals Section synced with AppStorage ---
                    Section(header: Text("DAILY MACRO GOALS")) {
                        MacroGoalRow(title: "Protein", value: $proteinInt, suffix: "g")
                        MacroGoalRow(title: "Carbs", value: $carbsInt, suffix: "g")
                        MacroGoalRow(title: "Fat", value: $fatInt, suffix: "g")
                        MacroGoalRow(title: "Calories", value: $caloriesInt, suffix: "kcal")
                    }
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
        // Update the AppStorage values when user changes the goal in the UI
        .onAppear {
            proteinInt = Int(goalProtein)
            carbsInt = Int(goalCarbs)
            fatInt = Int(goalFat)
            caloriesInt = Int(goalCalories)
        }
        .onChange(of: proteinInt)    { goalProtein = Double(proteinInt) }
        .onChange(of: carbsInt)      { goalCarbs   = Double(carbsInt) }
        .onChange(of: fatInt)        { goalFat     = Double(fatInt) }
        .onChange(of: caloriesInt)   { goalCalories = Double(caloriesInt) }
    }
}

// Row for each macro goal, inline editing
private struct MacroGoalRow: View {
    let title: String
    @Binding var value: Int
    let suffix: String
    @State private var isEditing = false
    @State private var editingValue = ""

    var body: some View {
        HStack {
            Text(title)
                .font(.body)
            Spacer()
            if isEditing {
                TextField("", text: $editingValue)
                    .keyboardType(.numberPad)
                    .frame(width: 60)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .onSubmit {
                        if let intVal = Int(editingValue) {
                            value = intVal
                        }
                        isEditing = false
                    }
            } else {
                Button(action: {
                    editingValue = "\(value)"
                    isEditing = true
                }) {
                    Text("\(value) \(suffix)")
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                }
            }
        }
        .padding(.vertical, 6)
        .onSubmit {
            if let intVal = Int(editingValue) {
                value = intVal
            }
            isEditing = false
        }
    }
}
