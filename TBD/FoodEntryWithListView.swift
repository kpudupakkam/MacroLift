import SwiftUI

struct FoodEntryWithListView: View {
    @State private var name: String = ""
    @State private var calories: String = ""
    @State private var protein: String = ""
    @State private var carbs: String = ""
    @State private var fat: String = ""
    @State private var foodLog: [FoodItem] = []

    // Helper to get today's foods
    var todaysFoods: [FoodItem] {
        let calendar = Calendar.current
        return foodLog.filter { calendar.isDateInToday($0.date) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Entry Form
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add Food")
                        .font(.headline)
                    TextField("Name", text: $name)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    HStack {
                        TextField("Calories", text: $calories)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                        TextField("Protein (g)", text: $protein)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                        TextField("Carbs (g)", text: $carbs)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                        TextField("Fat (g)", text: $fat)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                    }
                    Button("Add Food") {
                        addFood()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canAddFood)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(16)
                .padding(.horizontal)

                // Food List For Today
                VStack(alignment: .leading, spacing: 8) {
                    Text("Today's Food Log")
                        .font(.title2)
                        .bold()
                    if todaysFoods.isEmpty {
                        Text("No foods logged yet today.")
                            .foregroundColor(.secondary)
                            .padding(.vertical)
                    } else {
                        ForEach(todaysFoods.reversed()) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.name)
                                        .font(.headline)
                                    Spacer()
                                    Text("\(Int(item.calories)) kcal")
                                        .font(.subheadline)
                                        .foregroundColor(.gray)
                                }
                                HStack(spacing: 16) {
                                    Text("P: \(Int(item.protein))g")
                                        .font(.caption)
                                        .foregroundColor(.blue)
                                    Text("C: \(Int(item.carbs))g")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text("F: \(Int(item.fat))g")
                                        .font(.caption)
                                        .foregroundColor(.purple)
                                }
                            }
                            .padding(.vertical, 6)
                            Divider()
                        }
                    }
                }
                .padding()
                .background(Color(.systemGroupedBackground))
                .cornerRadius(16)
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }

    private var canAddFood: Bool {
        !name.isEmpty &&
        Int(calories) != nil &&
        Int(protein) != nil &&
        Int(carbs) != nil &&
        Int(fat) != nil
    }

    private func addFood() {
        guard let proteinValue = Double(protein),
              let carbsValue = Double(carbs),
              let fatValue = Double(fat) else { return }
        let newFood = FoodItem(
            name: name,
            protein: proteinValue,
            carbs: carbsValue,
            fat: fatValue
        )
        foodLog.append(newFood)
        // Reset fields
        name = ""
        calories = ""
        protein = ""
        carbs = ""
        fat = ""
    }
}

struct FoodEntryWithListView_Previews: PreviewProvider {
    static var previews: some View {
        FoodEntryWithListView()
    }
}
