import SwiftUI

struct AccountSectionView: View {
    let email: String
    let onSignOut: () -> Void

    var body: some View {
        Section("Account") {
            HStack {
                Text("Email")
                Spacer()
                Text(email.isEmpty ? "Not set" : email)
                    .foregroundColor(.secondary)
            }
            Button(role: .destructive, action: onSignOut) {
                Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
            }
        }
    }
}

struct BodyMetricsSectionView: View {
    @Binding var age: Int
    @Binding var heightInches: Double
    @Binding var weightInt: Int

    var body: some View {
        Section("Body Metrics") {
            WheelNumberPickerRow(title: "Age", value: $age, range: 10...100, unit: "yrs")
            HeightPickerRow(title: "Height", heightInches: $heightInches)
            WheelNumberPickerRow(title: "Weight", value: $weightInt, range: 50...400, unit: "lbs")
        }
    }
}

struct GoalsSectionView: View {
    @Binding var protein: Int
    @Binding var carbs: Int
    @Binding var fat: Int
    @Binding var calories: Int

    var body: some View {
        Section("Daily Macro Goals") {
            WheelNumberPickerRow(title: "Protein",  value: $protein,  range: 0...500,   unit: "g")
            WheelNumberPickerRow(title: "Carbs",    value: $carbs,    range: 0...600,   unit: "g")
            WheelNumberPickerRow(title: "Fat",      value: $fat,      range: 0...200,   unit: "g")
            WheelNumberPickerRow(title: "Calories", value: $calories, range: 800...6000, unit: "kcal")
        }
    }
}

struct HydrationGoalSectionView: View {
    @Binding var hydrationOz: Int
    var body: some View {
        Section("Hydration Goal") {
            // Typical reasonable range; adjust if you want
            WheelNumberPickerRow(title: "Daily Water", value: $hydrationOz, range: 30...300, unit: "oz")
        }
    }
}

struct PreferencesSectionView: View {
    @Binding var useMetric: Bool
    @Binding var notifications: Bool
    @Binding var showFavoritesFirst: Bool

    var body: some View {
        Section("Preferences") {
            Toggle("Use Metric (kg/cm)", isOn: $useMetric)
            Toggle("Enable Notifications", isOn: $notifications)
            Toggle("Show Favorites First", isOn: $showFavoritesFirst)
        }
    }
}
