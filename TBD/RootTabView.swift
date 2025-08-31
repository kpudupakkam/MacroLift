import SwiftUI

struct RootTabView: View {
    @StateObject private var vm = NutritionViewModel()

    var body: some View {
        TabView {
            // ✅ pass the shared vm to NutritionView (matches your original API)
            NutritionView(viewModel: vm)
                .tabItem { Label("Nutrition", systemImage: "fork.knife.circle") }

            HistoryView(viewModel: vm)
                .tabItem { Label("History", systemImage: "chart.bar") }

            WorkoutsView()
                .tabItem { Label("Workouts", systemImage: "figure.run") }

            PVPView()
                .tabItem { Label("PVP", systemImage: "person.2") } // valid symbol
        }
        .environmentObject(vm) // fine to keep, harmless if unused
    }
}
