import SwiftUI

/// Shared user macro goals model.
/// Use .environmentObject(UserGoalsModel()) in your App entry point.
class UserGoalsModel: ObservableObject {
    @AppStorage("proteinGoal") var proteinGoal: Int = 150
    @AppStorage("carbsGoal") var carbsGoal: Int = 200
    @AppStorage("fatGoal") var fatGoal: Int = 60
    @AppStorage("calorieGoal") var calorieGoal: Int = 2500

    // Convenience for Double type
    var proteinGoalD: Double { Double(proteinGoal) }
    var carbsGoalD: Double { Double(carbsGoal) }
    var fatGoalD: Double { Double(fatGoal) }
    var calorieGoalD: Double { Double(calorieGoal) }
}
