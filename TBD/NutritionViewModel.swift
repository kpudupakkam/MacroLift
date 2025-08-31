import Foundation
import SwiftUI

final class NutritionViewModel: ObservableObject {
    @Published var items: [FoodItem] = [] { didSet { save() } }
    @Published var favorites: [FavoriteFood] = [] { didSet { saveFavorites() } }

    // Daily goals (shared with UI via @AppStorage)
    @AppStorage("goalProtein")  var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    var goalCarbs:    Double = 200
    @AppStorage("goalFat")      var goalFat:      Double = 60
    @AppStorage("goalCalories") var goalCalories: Double = 2200

    private let saveURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("nutrition.json")
    }()
    private let favoritesURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("favorites.json")
    }()

    init() { load(); loadFavorites() }

    private var calendar: Calendar { Calendar.current }
    private var todayItems: [FoodItem] { items.filter { calendar.isDateInToday($0.date) } }

    // Today totals
    var totalProtein:  Double { todayItems.reduce(0) { $0 + $1.protein  } }
    var totalCarbs:    Double { todayItems.reduce(0) { $0 + $1.carbs    } }
    var totalFat:      Double { todayItems.reduce(0) { $0 + $1.fat      } }
    var totalCalories: Double { todayItems.reduce(0) { $0 + $1.calories } }

    var calorieProgress: Double {
        guard goalCalories > 0 else { return 0 }
        return min(max(totalCalories / goalCalories, 0), 1)
    }

    var last7Days: [DayTotal] {
        let cal = Calendar.current
        var totals: [Date: Double] = [:]
        for item in items {
            let d = cal.startOfDay(for: item.date)
            totals[d, default: 0] += item.calories
        }
        let today = cal.startOfDay(for: Date())
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }.reversed()
        return days.map { DayTotal(date: $0, calories: totals[$0, default: 0]) }
    }

    // Mutations
    func add(_ item: FoodItem) { items.append(item) }
    func remove(_ item: FoodItem) { items.removeAll { $0.id == item.id } }

    // Favorites
    func favorite(from item: FoodItem) {
        let exists = favorites.contains {
            $0.name == item.name &&
            Int($0.protein) == Int(item.protein) &&
            Int($0.carbs) == Int(item.carbs) &&
            Int($0.fat) == Int(item.fat)
        }
        if !exists {
            favorites.append(FavoriteFood(name: item.name, protein: item.protein, carbs: item.carbs, fat: item.fat))
        }
    }
    func removeFavorite(_ fav: FavoriteFood) { favorites.removeAll { $0.id == fav.id } }

    // ✅ Default meal when adding from a favorite (so it shows in today's log)
    func addFromFavorite(_ fav: FavoriteFood) {
        add(FoodItem(name: fav.name,
                     protein: fav.protein,
                     carbs: fav.carbs,
                     fat: fav.fat,
                     date: Date(),
                     meal: .breakfast))
    }

    // Persistence
    private func save() {
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: saveURL, options: .atomic)
        } catch { print("Save error:", error) }
    }
    private func load() {
        do {
            let data = try Data(contentsOf: saveURL)
            items = try JSONDecoder().decode([FoodItem].self, from: data)
        } catch { items = [] }
    }
    private func saveFavorites() {
        do {
            let data = try JSONEncoder().encode(favorites)
            try data.write(to: favoritesURL, options: .atomic)
        } catch { print("Save favorites error:", error) }
    }
    private func loadFavorites() {
        do {
            let data = try Data(contentsOf: favoritesURL)
            favorites = try JSONDecoder().decode([FavoriteFood].self, from: data)
        } catch { favorites = [] }
    }
}
