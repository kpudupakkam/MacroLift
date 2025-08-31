import SwiftUI

// ======================= EDIT FOOD SHEET =======================
struct EditFoodView: View {
    @Environment(\.dismiss) private var dismiss
    @State var item: FoodItem
    var onSave: (FoodItem) -> Void

    @State private var name = ""
    @State private var p = ""
    @State private var c = ""
    @State private var f = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Food")) {
                    TextField("Name", text: $name)
                }
                Section(header: Text("Macros (g)")) {
                    TextField("Protein", text: $p).keyboardType(.decimalPad)
                    TextField("Carbs",   text: $c).keyboardType(.decimalPad)
                    TextField("Fat",     text: $f).keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Edit Food")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let pV = Double(p), let cV = Double(c), let fV = Double(f), !name.isEmpty else { return }
                        var updated = item
                        updated.name = name
                        updated.protein = pV
                        updated.carbs = cV
                        updated.fat = fV
                        onSave(updated)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            name = item.name
            p = String(Int(item.protein))
            c = String(Int(item.carbs))
            f = String(Int(item.fat))
        }
    }
}
