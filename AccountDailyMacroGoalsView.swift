import SwiftUI

struct AccountDailyMacroGoalsView: View {
    var protein: Double
    var carbs: Double
    var fat: Double
    var calories: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Section header
            Text("DAILY MACRO GOALS")
                .font(.caption2)
                .foregroundColor(Color(.systemGray))
                .textCase(.uppercase)
                .padding(.leading, 6)
                .padding(.top, 2)
            
            // Card
            VStack(spacing: 0) {
                macroRow(label: "Protein", value: "\(Int(protein)) g")
                Divider().background(Color(.systemGray4))
                macroRow(label: "Carbs", value: "\(Int(carbs)) g")
                Divider().background(Color(.systemGray4))
                macroRow(label: "Fat", value: "\(Int(fat)) g")
                Divider().background(Color(.systemGray4))
                macroRow(label: "Calories", value: String(format: "%,d kcal", Int(calories)))
            }
            .background(Color.white)
            .cornerRadius(20)
        }
        .padding([.horizontal, .bottom])
    }

    // MARK: - Macro Row
    @ViewBuilder
    private func macroRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.black)
                .font(.system(size: 18))
            Spacer()
            MacroValuePill(value: value)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
    }
}
