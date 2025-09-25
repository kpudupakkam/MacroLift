import Foundation

// =============== MEAL TYPE =================
enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast, lunch, dinner, munchies
    var id: String { rawValue }
    var title: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch:     return "Lunch"
        case .dinner:    return "Dinner"
        case .munchies:  return "Munchies"
        }
    }
}

// =============== MODELS ====================
struct FoodItem: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var protein: Double
    var carbs: Double
    var fat: Double
    var date: Date
    var meal: MealType   // NEW

    init(
        id: UUID = UUID(),
        name: String,
        protein: Double,
        carbs: Double,
        fat: Double,
        date: Date = Date(),
        meal: MealType = .breakfast // default keeps older calls compiling
    ) {
        self.id = id
        self.name = name
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.date = date
        self.meal = meal
    }

    var calories: Double { protein*4 + carbs*4 + fat*9 }
}

struct DayTotal: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    let calories: Double
}

struct FavoriteFood: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var protein: Double
    var carbs: Double
    var fat: Double

    init(id: UUID = UUID(), name: String, protein: Double, carbs: Double, fat: Double) {
        self.id = id; self.name = name; self.protein = protein; self.carbs = carbs; self.fat = fat
    }
}
