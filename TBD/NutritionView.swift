import SwiftUI
import UIKit

struct NutritionView: View {
    @ObservedObject var viewModel: NutritionViewModel

    @State private var isShowingScanner = false
    @State private var isShowingAccount = false
    @State private var scannedBarcode: String?

    @State private var foodName = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var selectedMeal: MealType = .breakfast

    @State private var editingItem: FoodItem?
    @State private var showQuickAdd = false
    @State private var quickAddMealTemp: MealType = .breakfast

    private let mealsInOrder: [MealType] = [.breakfast, .lunch, .dinner, .munchies]
    private var calendar: Calendar { .current }

    private var todayItems: [FoodItem] {
        viewModel.items.filter { calendar.isDateInToday($0.date) }
    }
    private func items(for meal: MealType) -> [FoodItem] {
        todayItems.filter { $0.meal == meal }.sorted { $0.date > $1.date }
    }

    private var totalProtein: Double  { viewModel.totalProtein }
    private var totalCarbs: Double    { viewModel.totalCarbs }
    private var totalFat: Double      { viewModel.totalFat }
    private var totalCalories: Double { viewModel.totalCalories }

    @AppStorage("goalProtein")  private var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    private var goalCarbs:    Double = 200
    @AppStorage("goalFat")      private var goalFat:      Double = 60
    @AppStorage("goalCalories") private var goalCalories: Double = 2200

    private var progressCalories: Double { goalCalories == 0 ? 0 : min(totalCalories / goalCalories, 1.0) }
    private var progressProtein:  Double { goalProtein  == 0 ? 0 : min(totalProtein  / goalProtein,  1.0) }
    private var progressCarbs:    Double { goalCarbs    == 0 ? 0 : min(totalCarbs    / goalCarbs,    1.0) }
    private var progressFat:      Double { goalFat      == 0 ? 0 : min(totalFat      / goalFat,      1.0) }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 12) {

                        TodaySummaryCard(
                            progressCalories: progressCalories,
                            totalCalories: Int(totalCalories),
                            goalCalories: Int(goalCalories),
                            progressProtein: progressProtein,
                            totalProtein: Int(totalProtein),
                            progressCarbs: progressCarbs,
                            totalCarbs: Int(totalCarbs),
                            progressFat: progressFat,
                            totalFat: Int(totalFat)
                        )
                        .frame(maxWidth: .infinity)

                        AddFoodSimpleCard(
                            selectedMeal: $selectedMeal,
                            foodName: $foodName,
                            protein: $protein,
                            carbs: $carbs,
                            fat: $fat,
                            scanTapped: { isShowingScanner = true },
                            addTapped: { addFromMainForm() }
                        )
                        .frame(maxWidth: .infinity)

                        ForEach(mealsInOrder, id: \.self) { meal in
                            MealGroupCard(
                                title: meal.title,
                                items: items(for: meal),
                                helperTextWhenEmpty: "Log your food for today!",
                                onAdd: {
                                    quickAddMealTemp = meal
                                    showQuickAdd = true
                                },
                                onEdit: { item in editingItem = item },
                                onDelete: { item in viewModel.remove(item) }
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 10) // MATCH workouts view horizontal padding
                    .padding(.top, 8)
                    .padding(.bottom, 18)
                }
            }
            .navigationTitle("Nutrition")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    AccountButton { isShowingAccount = true }
                }
            }
            .sheet(isPresented: $isShowingAccount) { AccountSheetView() }
            .sheet(isPresented: $isShowingScanner) {
                BarcodeScannerView { code in
                    scannedBarcode = code
                    foodName = code
                    isShowingScanner = false
                }
            }
            .sheet(item: $editingItem) { item in
                EditFoodView(item: item) { updated in
                    if let idx = viewModel.items.firstIndex(where: { $0.id == updated.id }) {
                        viewModel.items[idx] = updated
                    }
                }
            }
            .sheet(isPresented: $showQuickAdd) {
                QuickAddFoodSheet(meal: quickAddMealTemp) { name, p, c, f in
                    viewModel.add(FoodItem(name: name,
                                           protein: p,
                                           carbs: c,
                                           fat: f,
                                           date: Date(),
                                           meal: quickAddMealTemp))
                }
            }
        }
    }

    private func addFromMainForm() {
        guard !foodName.trimmingCharacters(in: .whitespaces).isEmpty,
              let p = Double(protein),
              let c = Double(carbs),
              let f = Double(fat) else { return }
        viewModel.add(FoodItem(name: foodName,
                               protein: p,
                               carbs: c,
                               fat: f,
                               date: Date(),
                               meal: selectedMeal))
        foodName = ""; protein = ""; carbs = ""; fat = ""
    }
}

private struct TodaySummaryCard: View {
    let progressCalories: Double
    let totalCalories: Int
    let goalCalories: Int
    let progressProtein: Double
    let totalProtein: Int
    let progressCarbs: Double
    let totalCarbs: Int
    let progressFat: Double
    let totalFat: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                // Uses existing RingView from elsewhere in project
                RingView(progress: progressCalories)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today")
                        .font(.headline)
                        .foregroundColor(.black)
                    Text("Calories: \(totalCalories) / \(goalCalories)")
                        .font(.subheadline)
                        .foregroundColor(.black.opacity(0.6))
                }
                Spacer()
            }
            HStack {
                StatCluster(title: "Protein", grams: Double(totalProtein), progress: progressProtein, color: .red)
                Spacer()
                StatCluster(title: "Carbs", grams: Double(totalCarbs), progress: progressCarbs, color: .blue)
                Spacer()
                StatCluster(title: "Fat", grams: Double(totalFat), progress: progressFat, color: .purple)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
    }

    private struct StatCluster: View {
        let title: String
        let grams: Double
        let progress: Double
        let color: Color
        var body: some View {
            HStack(spacing: 6) {
                // Uses existing MiniRingView
                MiniRingView(progress: progress, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                    Text("\(Int(grams)) g")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.black)
                }
            }
        }
    }
}

private struct MealGroupCard: View {
    let title: String
    let items: [FoodItem]
    let helperTextWhenEmpty: String
    var onAdd: () -> Void
    var onEdit: (FoodItem) -> Void
    var onDelete: (FoodItem) -> Void

    @State private var openRowID: UUID? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                mealIconView(for: title)
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary.opacity(0.9))
                Spacer(minLength: 8)
                if items.isEmpty {
                    Text(helperTextWhenEmpty)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Button(action: onAdd) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Rectangle().fill(Color.black.opacity(0.22)).frame(height: 1)

            if items.isEmpty {
                HStack {
                    Text("No items yet")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            } else {
                ForEach(items, id: \.id) { item in
                    SwipeableFoodRow(
                        item: item,
                        isOpen: Binding(
                            get: { openRowID == item.id },
                            set: { newValue in openRowID = newValue ? item.id : nil }
                        ),
                        onEdit: { onEdit(item) },
                        onDelete: { onDelete(item) }
                    )
                    if item.id != items.last?.id {
                        Rectangle().fill(Color.black.opacity(0.10)).frame(height: 0.5)
                    }
                }

                let totalP = items.reduce(0) { $0 + Int($1.protein) }
                let totalC = items.reduce(0) { $0 + Int($1.carbs) }
                let totalF = items.reduce(0) { $0 + Int($1.fat) }
                let totalCal = items.reduce(0) { $0 + Int($1.calories) }

                Rectangle().fill(Color.black.opacity(0.1)).frame(height: 0.5)
                HStack {
                    Text("Total: \(totalP)g P • \(totalC)g C • \(totalF)g F")
                        .font(.footnote).foregroundColor(.secondary)
                    Spacer()
                    Text("\(totalCal) kcal")
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func mealIconView(for title: String) -> some View {
        switch title.lowercased() {
        case "breakfast":
            Image(systemName: "fork.knife.circle.fill").foregroundColor(.orange)
        case "lunch":
            Image(systemName: "apple.logo").foregroundColor(.green)
        case "dinner":
            Image(systemName: "bird.fill").foregroundColor(.purple)
        case "munchies":
            Image(systemName: "birthday.cake.fill").foregroundColor(.brown)
        default:
            Image(systemName: "fork.knife")
        }
    }
}

private struct SwipeableFoodRow: View {
    let item: FoodItem
    @Binding var isOpen: Bool
    var onEdit: () -> Void
    var onDelete: () -> Void

    @State private var offsetX: CGFloat = 0
    private let revealWidth: CGFloat = 64

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ZStack {
                    Rectangle().fill(Color.red)
                    Image(systemName: "trash.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: revealWidth)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                        isOpen = false
                        offsetX = 0
                    }
                    onDelete()
                }
            }
            .opacity((isOpen || offsetX != 0) ? 1 : 0)

            FoodRowInline(item: item, onEdit: onEdit, onDelete: onDelete)
                .offset(x: offsetX)
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { value in
                            var t = value.translation.width
                            if isOpen { t -= revealWidth }
                            offsetX = max(-revealWidth, min(0, t))
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                                if -offsetX > revealWidth * 0.5 {
                                    offsetX = -revealWidth
                                    isOpen = true
                                } else {
                                    offsetX = 0
                                    isOpen = false
                                }
                            }
                        }
                )
                .simultaneousGesture(TapGesture().onEnded {
                    if isOpen {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                            offsetX = 0
                            isOpen = false
                        }
                    }
                })
                .onChange(of: isOpen) { newValue in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                        offsetX = newValue ? -revealWidth : 0
                    }
                }
        }
        .clipped()
    }
}

private struct FoodRowInline: View {
    let item: FoodItem
    var onEdit: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .layoutPriority(1)
                    Text("• \(Int(item.calories)) kcal")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                }
                HStack(spacing: 8) {
                    MacroPill(value: Int(item.protein), letter: "P", color: .red)
                    MacroPill(value: Int(item.carbs),   letter: "C", color: .blue)
                    MacroPill(value: Int(item.fat),     letter: "F", color: .purple)
                }
            }
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(8)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct MacroPill: View {
    let value: Int
    let letter: String
    let color: Color
    var body: some View {
        HStack(spacing: 4) {
            Text("\(value)g")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(color)
            Text(letter)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.black)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12))
        .overlay(Capsule().stroke(color.opacity(0.25), lineWidth: 0.8))
        .clipShape(Capsule())
    }
}

private struct AddFoodSimpleCard: View {
    @Binding var selectedMeal: MealType
    @Binding var foodName: String
    @Binding var protein: String
    @Binding var carbs: String
    @Binding var fat: String

    var scanTapped: () -> Void
    var addTapped: () -> Void

    @FocusState private var focused: Field?
    enum Field { case name, protein, carbs, fat }

    private var canAdd: Bool {
        !foodName.trimmingCharacters(in: .whitespaces).isEmpty &&
        Double(protein) != nil &&
        Double(carbs) != nil &&
        Double(fat) != nil
    }

    var body: some View {
        VStack(spacing: 12) {
            Menu {
                ForEach([MealType.breakfast, .lunch, .dinner, .munchies], id: \.self) { meal in
                    Button(meal.title) { selectedMeal = meal }
                }
            } label: {
                HStack {
                    Text(selectedMeal.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
            }

            HStack(spacing: 8) {
                TextField("Food name (e.g., Chicken breast)", text: $foodName)
                    .focused($focused, equals: .name)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                Button(action: scanTapped) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.title3)
                        .padding(8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))

            HStack(spacing: 10) {
                NumberField(placeholder: "Protein (g)", text: $protein).focused($focused, equals: .protein)
                NumberField(placeholder: "Carbs (g)", text: $carbs).focused($focused, equals: .carbs)
                NumberField(placeholder: "Fat (g)", text: $fat).focused($focused, equals: .fat)
            }

            Button(action: addTapped) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Add Food")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(canAdd ? Color.blue : Color.blue.opacity(0.45))
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: .black.opacity(canAdd ? 0.12 : 0.0), radius: 10, x: 0, y: 4)
            }
            .disabled(!canAdd)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
    }
}

private struct NumberField: View {
    let placeholder: String
    @Binding var text: String
    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(.decimalPad)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
            .onChange(of: text) { new in
                let filtered = new.filter { "0123456789.".contains($0) }
                var dotUsed = false
                var result = ""
                for ch in filtered {
                    if ch == "." {
                        if dotUsed { continue }
                        dotUsed = true
                    }
                    result.append(ch)
                }
                if result != text { text = result }
            }
    }
}

private struct QuickAddFoodSheet: View, Identifiable {
    let id = UUID()
    @Environment(\.dismiss) private var dismiss
    let meal: MealType
    var onAdd: (String, Double, Double, Double) -> Void

    @State private var name = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""

    private var parsedProtein: Double? { Double(protein) }
    private var parsedCarbs: Double? { Double(carbs) }
    private var parsedFat: Double? { Double(fat) }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        parsedProtein != nil &&
        parsedCarbs != nil &&
        parsedFat != nil
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text(meal.title)) {
                    TextField("Food name", text: $name)
                    TextField("Protein (g)", text: $protein).keyboardType(.decimalPad)
                    TextField("Carbs (g)", text: $carbs).keyboardType(.decimalPad)
                    TextField("Fat (g)", text: $fat).keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Add to \(meal.title)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        guard let p = parsedProtein, let c = parsedCarbs, let f = parsedFat else { return }
        onAdd(name, p, c, f)
        dismiss()
    }
}
