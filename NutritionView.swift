import SwiftUI
import UIKit



struct NutritionView: View {
    @ObservedObject var viewModel: NutritionViewModel

    // MARK: - Top‑Level State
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
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: Date())

    // Collapsible meals (start folded)
    @State private var expandedMeals: Set<MealType> = []

    // ORIGINAL single total (kept for compatibility / binding into HydrationBar)
    @State private var hydrationML: Double = 0

    // NEW: Per‑day cache so switching dates never copies another day's total (prevents “value changing”).
    @State private var hydrationCache: [Date: Double] = [:]

    @AppStorage("goalHydrationOz") private var goalHydrationOz: Double = 100
    private var hydrationGoalML: Double { goalHydrationOz * 29.5735 }

    // Macro / Calorie Goals
    @AppStorage("goalProtein")  private var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    private var goalCarbs:    Double = 200
    @AppStorage("goalFat")      private var goalFat:      Double = 60
    @AppStorage("goalCalories") private var goalCalories: Double = 2200

    // Favorites
    @State private var favoriteNames: Set<String> = []
    private let favoritesKey = "favoriteFoodNames_v1"

    private let mealsInOrder: [MealType] = [.breakfast, .lunch, .dinner, .munchies]
    private var calendar: Calendar { .current }
    private var isToday: Bool { calendar.isDateInToday(selectedDay) }

    // Items for selected day
    private var dayItems: [FoodItem] {
        viewModel.items.filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }
    }
    private func items(for meal: MealType) -> [FoodItem] {
        dayItems.filter { $0.meal == meal }.sorted { $0.date > $1.date }
    }

    // Aggregates (day)
    private var totalProtein: Double  { dayItems.reduce(0) { $0 + $1.protein } }
    private var totalCarbs: Double    { dayItems.reduce(0) { $0 + $1.carbs } }
    private var totalFat: Double      { dayItems.reduce(0) { $0 + $1.fat } }
    private var totalCalories: Double { dayItems.reduce(0) { $0 + $1.calories } }

    // Progress ratios (day)
    private var progressCalories: Double { goalCalories == 0 ? 0 : min(totalCalories / goalCalories, 1.0) }
    private var progressProtein:  Double { goalProtein  == 0 ? 0 : min(totalProtein  / goalProtein,  1.0) }
    private var progressCarbs:    Double { goalCarbs    == 0 ? 0 : min(totalCarbs    / goalCarbs,    1.0) }
    private var progressFat:      Double { goalFat      == 0 ? 0 : min(totalFat      / goalFat,      1.0) }

    // Frequent foods (last 14 days)
    private var frequentFoods: [FoodFrequency] {
        let cutoff = calendar.date(byAdding: .day, value: -14, to: selectedDay) ?? selectedDay
        let upper  = calendar.date(byAdding: .day, value: 1, to: selectedDay)!
        let recent = viewModel.items.filter { $0.date >= cutoff && $0.date < upper }
        let grouped = Dictionary(grouping: recent, by: { $0.name.lowercased() })
        return Array(
            grouped.map { (_, items) -> FoodFrequency in
                let base = items[0]
                return FoodFrequency(
                    name: base.name,
                    count: items.count,
                    avgProtein: items.map { $0.protein }.reduce(0,+)/Double(items.count),
                    avgCarbs:   items.map { $0.carbs }.reduce(0,+)/Double(items.count),
                    avgFat:     items.map { $0.fat }.reduce(0,+)/Double(items.count)
                )
            }
            .sorted {
                if favoriteNames.contains($0.name) != favoriteNames.contains($1.name) {
                    return favoriteNames.contains($0.name)
                }
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.name < $1.name
            }
            .prefix(12)
        )
    }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        TodaySummaryCard(
                            selectedDate: selectedDay,
                            isToday: isToday,
                            progressCalories: progressCalories,
                            totalCalories: Int(totalCalories),
                            goalCalories: Int(goalCalories),
                            progressProtein: progressProtein,
                            totalProtein: Int(totalProtein),
                            goalProtein: Int(goalProtein),
                            progressCarbs: progressCarbs,
                            totalCarbs: Int(totalCarbs),
                            goalCarbs: Int(goalCarbs),
                            progressFat: progressFat,
                            totalFat: Int(totalFat),
                            goalFat: Int(goalFat)
                        )
                        .padding(.top, 10)

                        DateNavigationHeader(
                            selectedDay: selectedDay,
                            onPrev: { shiftDay(-1) },
                            onNext: { shiftDay(1) },
                            onToday: { selectedDay = Calendar.current.startOfDay(for: Date()) }
                        )
                        .padding(.horizontal, 4)

                        // HYDRATION: still uses same HydrationBar view, but underlying persistence now
                        // guarded so navigating dates never brings the previous day's value along.
                        HydrationBar(
                            ml: $hydrationML,
                            goal: hydrationGoalML,
                            selectedDay: selectedDay,
                            onTotalChange: {
                                // Update legacy total AND cache for the selected day
                                saveHydration()
                                hydrationCache[calendar.startOfDay(for: selectedDay)] = hydrationML
                            }
                        )
                        .onChange(of: hydrationML) { _ in
                            // Keep cache sync’d
                            hydrationCache[calendar.startOfDay(for: selectedDay)] = hydrationML
                        }

                        if !frequentFoods.isEmpty {
                            FrequentFoodsChips(
                                foods: frequentFoods,
                                favorites: favoriteNames,
                                onTap: {
                                    addFrequentFood($0)
                                    expandMeal(selectedMeal)
                                },
                                onToggleFavorite: { toggleFavorite($0.name) }
                            )
                        }

                        AddFoodSimpleCard(
                            selectedMeal: $selectedMeal,
                            foodName: $foodName,
                            protein: $protein,
                            carbs: $carbs,
                            fat: $fat,
                            scanTapped: { isShowingScanner = true },
                            addTapped: {
                                addFromMainForm()
                                expandMeal(selectedMeal)
                            }
                        )

                        ForEach(mealsInOrder, id: \.self) { meal in
                            MealGroupCard(
                                meal: meal,
                                items: items(for: meal),
                                isExpanded: Binding(
                                    get: { expandedMeals.contains(meal) },
                                    set: { newValue in
                                        if newValue { expandedMeals.insert(meal) } else { expandedMeals.remove(meal) }
                                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                                    }
                                ),
                                helperTextWhenEmpty: isToday ? "Log your food for today!" : "No items for this day",
                                onAddFood: {
                                    quickAddMealTemp = meal
                                    showQuickAdd = true
                                },
                                onCopyYesterday: {
                                    copyYesterdayMeal(to: meal)
                                    expandMeal(meal)
                                },
                                onEdit: { editingItem = $0 },
                                onDelete: { viewModel.remove($0) }
                            )
                        }

                        WeeklyCaloriesMiniChart(
                            snapshots: orderedWeekSnapshots(for: selectedDay),
                            goalCalories: goalCalories,
                            goalProtein: goalProtein,
                            goalCarbs: goalCarbs,
                            goalFat: goalFat,
                            selectedDay: selectedDay
                        )
                        .padding(.top, 6)
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 70)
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
                                           date: dateForSelectedDayNow(),
                                           meal: quickAddMealTemp))
                    expandMeal(quickAddMealTemp)
                }
            }
            .onAppear {
                loadFavorites()
                // Prime hydration from persistence on first appearance
                loadHydration()
            }
            .onChange(of: selectedDay) { _ in
                // When switching days, immediately show cached value (no flicker) then load from disk.
                let dayStart = calendar.startOfDay(for: selectedDay)
                if let cached = hydrationCache[dayStart] {
                    hydrationML = cached
                }
                loadHydration()
            }
            .onChange(of: goalHydrationOz) { _ in
                if hydrationML > hydrationGoalML {
                    withAnimation { hydrationML = hydrationGoalML }
                }
            }
        }
    }

    // Expand helper
    private func expandMeal(_ meal: MealType) {
        if !expandedMeals.contains(meal) {
            expandedMeals.insert(meal)
        }
    }

    // Week snapshots
    private func orderedWeekSnapshots(for referenceDay: Date) -> [DailySnapshotLite] {
        let weekdayIndex = calendar.component(.weekday, from: referenceDay)
        let daysFromSunday = weekdayIndex - 1
        guard let sunday = calendar.date(byAdding: .day, value: -daysFromSunday, to: referenceDay) else { return [] }
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: sunday) else { return nil }
            let items = viewModel.items.filter { calendar.isDate($0.date, inSameDayAs: day) }
            let cals = items.reduce(0) { $0 + $1.calories }
            return DailySnapshotLite(day: calendar.startOfDay(for: day), calories: cals)
        }
    }

    // Date helpers
    private func shiftDay(_ delta: Int) {
        if let newDate = calendar.date(byAdding: .day, value: delta, to: selectedDay) {
            // BEFORE we change, store current day's final hydration into cache (already done on changes but this is safe)
            hydrationCache[calendar.startOfDay(for: selectedDay)] = hydrationML
            selectedDay = calendar.startOfDay(for: newDate)
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }
    private func dateForSelectedDayNow() -> Date {
        let now = Date()
        let comps = calendar.dateComponents([.hour, .minute, .second], from: now)
        return calendar.date(bySettingHour: comps.hour ?? 12,
                             minute: comps.minute ?? 0,
                             second: comps.second ?? 0,
                             of: selectedDay) ?? selectedDay
    }

    // Food add / frequent / copy
    private func addFromMainForm() {
        guard !foodName.trimmingCharacters(in: .whitespaces).isEmpty,
              let p = Double(protein),
              let c = Double(carbs),
              let f = Double(fat) else { return }
        viewModel.add(FoodItem(name: foodName,
                               protein: p,
                               carbs: c,
                               fat: f,
                               date: dateForSelectedDayNow(),
                               meal: selectedMeal))
        foodName = ""; protein = ""; carbs = ""; fat = ""
    }

    private func addFrequentFood(_ freq: FoodFrequency) {
        viewModel.add(FoodItem(name: freq.name,
                               protein: freq.avgProtein.rounded(),
                               carbs: freq.avgCarbs.rounded(),
                               fat: freq.avgFat.rounded(),
                               date: dateForSelectedDayNow(),
                               meal: selectedMeal))
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func copyYesterdayMeal(to meal: MealType) {
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: selectedDay) else { return }
        let yItems = viewModel.items.filter {
            calendar.isDate($0.date, inSameDayAs: yesterday) && $0.meal == meal
        }
        guard !yItems.isEmpty else { return }
        for it in yItems {
            viewModel.add(FoodItem(name: it.name,
                                   protein: it.protein,
                                   carbs: it.carbs,
                                   fat: it.fat,
                                   date: dateForSelectedDayNow(),
                                   meal: meal))
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    // Favorites
    private func loadFavorites() {
        if let data = UserDefaults.standard.array(forKey: favoritesKey) as? [String] {
            favoriteNames = Set(data)
        }
    }
    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteNames), forKey: favoritesKey)
    }
    private func toggleFavorite(_ name: String) {
        if favoriteNames.contains(name) { favoriteNames.remove(name) } else { favoriteNames.insert(name) }
        saveFavorites()
    }

    // Hydration legacy total key
    private func hydrationKey(for day: Date) -> String {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyyMMdd"
        return "hydration_ml_" + fmt.string(from: calendar.startOfDay(for: day))
    }

    // HYDRATION: entry key + decoding for per-day entries so navigation preserves totals (SOURCE OF TRUTH)
    private func hydrationEntriesKey(for day: Date) -> String {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyyMMdd"
        return "hydration_entries_" + fmt.string(from: calendar.startOfDay(for: day))
    }

    // Lightweight decoder (mirror of HydrationBar.HydrationEntry) for reading totals directly.
    private struct PersistedHydrationEntry: Codable {
        let id: UUID
        let amountML: Double
        let timestamp: Date
    }

    private func hydrationEntriesTotal(for day: Date) -> Double? {
        let key = hydrationEntriesKey(for: day)
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([PersistedHydrationEntry].self, from: data)
        else { return nil }
        return decoded.reduce(0) { $0 + $1.amountML }
    }

    // UPDATED: loadHydration now prioritizes entries, then cache, then legacy key.
    private func loadHydration() {
        let dayStart = calendar.startOfDay(for: selectedDay)

        // 1. If we already have a cached value for this day, show it immediately (prevents visual jump)
        if let cached = hydrationCache[dayStart] {
            hydrationML = cached
        }

        // 2. Try authoritative entries
        if let entryTotal = hydrationEntriesTotal(for: dayStart) {
            hydrationML = entryTotal
            hydrationCache[dayStart] = entryTotal
            return
        }

        // 3. Fallback to legacy total key (pre‑entries older versions)
        let legacy = UserDefaults.standard.double(forKey: hydrationKey(for: dayStart))
        hydrationML = legacy
        hydrationCache[dayStart] = legacy
    }

    // Keep legacy total writing (so old widgets / other features still work)
    private func saveHydration() {
        let dayStart = calendar.startOfDay(for: selectedDay)
        UserDefaults.standard.set(hydrationML, forKey: hydrationKey(for: dayStart))
        hydrationCache[dayStart] = hydrationML
    }
}

// MARK: - Data Models
private struct FoodFrequency: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let count: Int
    let avgProtein: Double
    let avgCarbs: Double
    let avgFat: Double
}
private struct DailySnapshotLite: Identifiable {
    let id = UUID()
    let day: Date
    let calories: Double
}

// MARK: - Weekly Calories Mini Chart (unchanged except context)
private struct WeeklyCaloriesMiniChart: View {
    let snapshots: [DailySnapshotLite]
    let goalCalories: Double
    let goalProtein: Double
    let goalCarbs: Double
    let goalFat: Double
    let selectedDay: Date
    private var calendar: Calendar { .current }

    private let summaryWidth: CGFloat = 155
    private let spacingBetweenBars: CGFloat = 8
    private let barBaseHeight: CGFloat = 90
    private let barTopInset: CGFloat = 6
    private let rowHeight: CGFloat = 24
    private let rowSpacing: CGFloat = 8
    private let suggestionMinHeight: CGFloat = 38

    private let LOW_CUTOFF: Double = 0.70
    private let MID_CUTOFF: Double = 0.95

    private let vividGreen  = Color(red: 0.10, green: 0.75, blue: 0.35)
    private let vividYellow = Color(red: 1.00, green: 0.78, blue: 0.00)
    private let vividRed    = Color(red: 0.95, green: 0.15, blue: 0.20)

    private enum DayStatus { case none, low, mid, complete }

    private var ordered: [DailySnapshotLite] {
        let byDay = Dictionary(grouping: snapshots, by: { calendar.startOfDay(for: $0.day) })
        let wkIdx = calendar.component(.weekday, from: selectedDay)
        let diff = wkIdx - 1
        guard let sunday = calendar.date(byAdding: .day, value: -diff, to: selectedDay) else { return snapshots }
        return (0..<7).compactMap { off -> DailySnapshotLite? in
            guard let d = calendar.date(byAdding: .day, value: off, to: sunday) else { return nil }
            return byDay[calendar.startOfDay(for: d)]?.first ?? DailySnapshotLite(day: calendar.startOfDay(for: d), calories: 0)
        }
    }

    private var maxCals: Double { max(goalCalories, ordered.map { $0.calories }.max() ?? goalCalories) }

    private var weekRangeString: String {
        guard let start = ordered.first?.day, let end = ordered.last?.day else { return "" }
        func monthAbbrev(_ date: Date) -> String {
            let m = calendar.component(.month, from: date)
            let symbols = ["Jan.","Feb.","Mar.","Apr.","May.","Jun.","Jul.","Aug.","Sept.","Oct.","Nov.","Dec."]
            return symbols[m-1]
        }
        func ordinal(_ d: Int) -> String {
            let nf = NumberFormatter(); nf.numberStyle = .ordinal
            return nf.string(from: NSNumber(value: d)) ?? "\(d)"
        }
        let sDay = calendar.component(.day, from: start)
        let eDay = calendar.component(.day, from: end)
        let sM = monthAbbrev(start)
        let eM = monthAbbrev(end)
        return sM == eM ? "\(sM) \(ordinal(sDay)) - \(ordinal(eDay))"
                        : "\(sM) \(ordinal(sDay)) - \(eM) \(ordinal(eDay))"
    }

    private var suggestion: String? {
        SuggestionEngine.generate(ordered: ordered,
                                  goalCalories: goalCalories,
                                  goalProtein: goalProtein,
                                  goalCarbs: goalCarbs,
                                  goalFat: goalFat,
                                  today: selectedDay)
    }

    private var summaryNeededHeight: CGFloat {
        rowHeight * 7 + rowSpacing * 6 + 4
    }
    private var leftAreaHeight: CGFloat {
        let barsBlockApprox = barTopInset + barBaseHeight + 20
        if suggestion != nil {
            return barsBlockApprox + suggestionMinHeight + 12
        }
        return barsBlockApprox
    }
    private var containerHeight: CGFloat { max(summaryNeededHeight, leftAreaHeight) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Weekly Calories (\(weekRangeString))")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.95))
                Spacer()
                Text("Goal \(Int(goalCalories))")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
            }

            GeometryReader { geo in
                let barAreaWidth = max(0, geo.size.width - summaryWidth - 12)
                let count = ordered.count
                let barWidth = count > 0
                    ? (barAreaWidth - spacingBetweenBars * CGFloat(count - 1)) / CGFloat(count)
                    : 0

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer().frame(height: barTopInset)
                        HStack(alignment: .bottom, spacing: spacingBetweenBars) {
                            ForEach(ordered) { snap in
                                VStack(spacing: 6) {
                                    ZStack(alignment: .bottom) {
                                        RoundedRectangle(cornerRadius: barWidth * 0.22)
                                            .fill(Color.white.opacity(0.15))
                                            .frame(width: barWidth, height: barBaseHeight)
                                        RoundedRectangle(cornerRadius: barWidth * 0.22)
                                            .fill(barGradient(for: snap))
                                            .frame(
                                                width: barWidth,
                                                height: barFillHeight(for: snap, fullHeight: barBaseHeight)
                                            )
                                            .animation(.easeInOut(duration: 0.45), value: snap.calories)
                                    }
                                    Text(twoLetterDay(snap.day))
                                        .font(.caption2.weight(calendar.isDate(snap.day, inSameDayAs: selectedDay) ? .bold : .regular))
                                        .foregroundColor(.white.opacity(calendar.isDate(snap.day, inSameDayAs: selectedDay) ? 1 : 0.70))
                                        .frame(width: barWidth)
                                }
                            }
                        }
                        .frame(width: barAreaWidth, alignment: .leading)
                        Spacer(minLength: 6)
                        if let suggestion = suggestion {
                            SuggestionBubble(text: suggestion)
                                .frame(maxWidth: barAreaWidth, alignment: .leading)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: barAreaWidth, height: containerHeight, alignment: .topLeading)

                    VStack(alignment: .trailing, spacing: rowSpacing) {
                        ForEach(ordered) { snap in
                            let status = status(for: snap)
                            HStack(spacing: 8) {
                                Text(twoLetterDay(snap.day))
                                    .font(.caption2.weight(calendar.isDate(snap.day, inSameDayAs: selectedDay) ? .semibold : .regular))
                                    .foregroundColor(.white.opacity(calendar.isDate(snap.day, inSameDayAs: selectedDay) ? 1 : 0.85))
                                    .frame(width: 24, alignment: .leading)

                                Text(calorieString(snap.calories))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundColor(.white.opacity(0.82))
                                    .frame(width: 54, alignment: .trailing)

                                Text(percentString(for: snap))
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(pillTextColor(for: status))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(pillBackground(for: status))
                                    .clipShape(Capsule())
                                    .frame(width: 56)
                            }
                            .frame(height: rowHeight)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(dayAccessibilityLabel(for: snap, status: status))
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: summaryWidth, height: containerHeight, alignment: .topTrailing)
                }
            }
            .frame(height: containerHeight)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    private struct SuggestionBubble: View {
        let text: String
        var body: some View {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "wand.and.stars")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(6)
                    .background(Circle().fill(Color.white.opacity(0.15)))
                Text(text)
                    .font(.caption2)
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
        }
    }

    private enum SuggestionEngine {
        static func generate(ordered: [DailySnapshotLite],
                             goalCalories: Double,
                             goalProtein: Double,
                             goalCarbs: Double,
                             goalFat: Double,
                             today: Date) -> String? {
            guard goalCalories > 0, !ordered.isEmpty else { return nil }
            let cal = Calendar.current
            let todayIdx = ordered.firstIndex(where: { cal.isDate($0.day, inSameDayAs: today) }) ?? (ordered.count - 1)
            let daysElapsed = todayIdx + 1
            let remainingDays = max(0, 7 - daysElapsed)

            let perDayGoal = goalCalories
            let consumedToDate = ordered.prefix(daysElapsed).reduce(0) { $0 + $1.calories }
            let expectedToDate = perDayGoal * Double(daysElapsed)
            let variance = consumedToDate - expectedToDate
            let pacePercent = variance / max(expectedToDate, 1)

            if let spike = ordered.prefix(daysElapsed).max(by: { $0.calories < $1.calories }),
               spike.calories > perDayGoal * 1.10 {
                let over = Int(spike.calories - perDayGoal)
                if remainingDays > 0 {
                    let perDayTrim = Int(Double(over) / Double(remainingDays))
                    return "Big over on \(weekday(spike.day)): ~\(over) kcal over. Trim next \(remainingDays) days ≈\(perDayTrim) kcal."
                } else {
                    return "Large over today (~\(Int(over)) kcal). Reset tomorrow."
                }
            }

            if abs(pacePercent) <= 0.04 {
                return "On pace. Stay consistent & prioritize protein."
            }

            if variance > 0 {
                if remainingDays == 0 { return "Over weekly target by \(Int(variance)) kcal. Lighten early next week." }
                let perDayReduction = Int(ceil(variance / Double(remainingDays)))
                return "Ahead \(Int(variance)) kcal. Reduce next \(remainingDays) days ≈\(perDayReduction) kcal."
            } else {
                if remainingDays == 0 { return "Under by \(Int(-variance)) kcal. Slight refeed tomorrow." }
                let deficit = -variance
                let perDayAdd = Int(ceil(deficit / Double(remainingDays)))
                return "Behind \(Int(deficit)) kcal. Add ≈\(perDayAdd) kcal next \(remainingDays) days."
            }
        }
        private static func weekday(_ date: Date) -> String {
            let f = DateFormatter(); f.dateFormat = "EEE"
            return f.string(from: date)
        }
    }

    private func barFillHeight(for snap: DailySnapshotLite, fullHeight: CGFloat) -> CGFloat {
        guard maxCals > 0 else { return 6 }
        return max(6, CGFloat(snap.calories / maxCals) * fullHeight)
    }
    private func twoLetterDay(_ d: Date) -> String {
        switch calendar.component(.weekday, from: d) {
        case 1: return "Su"; case 2: return "Mo"; case 3: return "Tu"; case 4: return "We"
        case 5: return "Th"; case 6: return "Fr"; default: return "Sa"
        }
    }
    private func calorieString(_ val: Double) -> String {
        let intVal = Int(val.rounded())
        let nf = NumberFormatter(); nf.numberStyle = .decimal
        return nf.string(from: NSNumber(value: intVal)) ?? "\(intVal)"
    }
    private func status(for snap: DailySnapshotLite) -> DayStatus {
        guard goalCalories > 0 else { return snap.calories > 0 ? .mid : .none }
        let ratio = snap.calories / goalCalories
        if ratio < LOW_CUTOFF { return .low }
        if ratio < MID_CUTOFF { return .mid }
        return .complete
    }
    private func percentString(for snap: DailySnapshotLite) -> String {
        guard goalCalories > 0 else { return "--" }
        let pct = (snap.calories / goalCalories) * 100
        return "\(Int(round(pct)))%"
    }
    private func barGradient(for snap: DailySnapshotLite) -> LinearGradient {
        switch status(for: snap) {
        case .none:
            return LinearGradient(colors: [.gray, .gray.opacity(0.5)], startPoint: .top, endPoint: .bottom)
        case .low:
            return LinearGradient(colors: [vividRed, vividRed.opacity(0.7)], startPoint: .top, endPoint: .bottom)
        case .mid:
            return LinearGradient(colors: [vividYellow, vividYellow.opacity(0.65)], startPoint: .top, endPoint: .bottom)
        case .complete:
            return LinearGradient(colors: [vividGreen, vividGreen.opacity(0.65)], startPoint: .top, endPoint: .bottom)
        }
    }
    private func pillBackground(for status: DayStatus) -> LinearGradient {
        switch status {
        case .none: return LinearGradient(colors: [.gray.opacity(0.45), .gray.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .low:  return LinearGradient(colors: [vividRed.opacity(0.65), vividRed.opacity(0.40)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .mid:  return LinearGradient(colors: [vividYellow.opacity(0.75), vividYellow.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .complete: return LinearGradient(colors: [vividGreen.opacity(0.75), vividGreen.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
    private func pillTextColor(for status: DayStatus) -> Color {
        switch status {
        case .none, .low, .complete: return .white
        case .mid: return .black
        }
    }
    private func dayAccessibilityLabel(for snap: DailySnapshotLite, status: DayStatus) -> String {
        let dayName = DateFormatter.localizedString(from: snap.day, dateStyle: .full, timeStyle: .none)
        let calories = Int(snap.calories)
        let statusText: String = {
            switch status {
            case .none: return "no goal"
            case .low: return "below target"
            case .mid: return "approaching target"
            case .complete: return "goal met"
            }
        }()
        if goalCalories > 0 {
            let pct = Int(round((snap.calories / goalCalories) * 100))
            return "\(dayName), \(calories) calories, \(pct) percent of goal, \(statusText)"
        } else {
            return "\(dayName), \(calories) calories"
        }
    }
}

// MARK: - Date Navigation Header
private struct DateNavigationHeader: View {
    let selectedDay: Date
    let onPrev: () -> Void
    let onNext: () -> Void
    let onToday: () -> Void

    private static let df: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPrev) {
                Image(systemName: "chevron.left.circle.fill")
                    .font(.title2)
                    .foregroundColor(.white)
            }
            Spacer()
            VStack(spacing: 4) {
                Text(Self.df.string(from: selectedDay))
                    .font(.headline).fontWeight(.semibold)
                Button("Today", action: onToday)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
            .foregroundColor(.white)
            Spacer()
            Button(action: onNext) {
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title2)
                    .foregroundColor(.white)
            }
        }
    }
}

// MARK: - Today Summary Card
private struct TodaySummaryCard: View {
    let selectedDate: Date
    let isToday: Bool
    let progressCalories: Double
    let totalCalories: Int
    let goalCalories: Int
    let progressProtein: Double
    let totalProtein: Int
    let goalProtein: Int
    let progressCarbs: Double
    let totalCarbs: Int
    let goalCarbs: Int
    let progressFat: Double
    let totalFat: Int
    let goalFat: Int

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        return f
    }()

    var displayTitle: String {
        if isToday { return "Today" }
        return Self.dateFormatter.string(from: selectedDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                RingView(progress: progressCalories)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayTitle)
                        .font(.headline)
                        .foregroundColor(.black)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    Text("\(totalCalories)/\(goalCalories) kcal")
                        .font(.subheadline)
                        .foregroundColor(.black.opacity(0.65))
                        .animation(.easeInOut(duration: 0.25), value: totalCalories)
                }
                Spacer()
            }
            HStack {
                StatCluster(title: "Protein", value: Double(totalProtein), goal: Double(goalProtein), progress: progressProtein, color: .red)
                Spacer()
                StatCluster(title: "Carbs", value: Double(totalCarbs), goal: Double(goalCarbs), progress: progressCarbs, color: .blue)
                Spacer()
                StatCluster(title: "Fat", value: Double(totalFat), goal: Double(goalFat), progress: progressFat, color: .purple)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: displayTitle)
    }

    private struct StatCluster: View {
        let title: String
        let value: Int
        let goal: Int
        let progress: Double
        let color: Color
        init(title: String, value: Double, goal: Double, progress: Double, color: Color) {
            self.title = title
            self.value = Int(value.rounded())
            self.goal = Int(goal.rounded())
            self.progress = progress
            self.color = color
        }
        var body: some View {
            HStack(spacing: 8) {
                MiniRingView(progress: progress, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.65))
                    Text("\(value)/\(goal) g")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.black)
                        .minimumScaleFactor(0.75)
                        .animation(.easeInOut(duration: 0.25), value: value)
                }
            }
        }
    }
}

// MARK: - Frequent Foods Chips
private struct FrequentFoodsChips: View {
    let foods: [FoodFrequency]
    let favorites: Set<String>
    var onTap: (FoodFrequency) -> Void
    var onToggleFavorite: (FoodFrequency) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Quick Add")
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))
                .padding(.leading, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(foods) { freq in
                        HStack(spacing: 6) {
                            Text(freq.name)
                                .font(.caption)
                                .foregroundColor(.white)
                                .lineLimit(1)
                            if favorites.contains(freq.name) {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundColor(.yellow)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
                        .contextMenu {
                            Button(favorites.contains(freq.name) ? "Unfavorite" : "Favorite") {
                                onToggleFavorite(freq)
                            }
                            Button("Add") { onTap(freq) }
                        }
                        .onTapGesture { onTap(freq) }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 6)
    }
}

// MARK: - Hydration Bar (Persist Fix Applied & pace stabilized for past days)
private struct HydrationBar: View {
    @Binding var ml: Double
    let goal: Double
    let selectedDay: Date
    let onTotalChange: () -> Void   // notify parent to persist total immediately (legacy support)

    private let ounceOptions = [8, 12, 20, 24, 32]

    @State private var entries: [HydrationEntry] = []
    @State private var showGoalBadge = false

    private var pct: Double { goal == 0 ? 0 : min(ml / goal, 1) }
    private var pacePct: Double {
        // For past days, lock pace to 100% so UI remains stable.
        if !Calendar.current.isDateInToday(selectedDay) { return 1 }
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        return min(1, now.timeIntervalSince(start) / 86400)
    }
    private var aheadOfPace: Bool { pct >= pacePct }
    private var currentOz: Double { ml / 29.5735 }
    private var goalOz: Double { goal / 29.5735 }
    private var lastLogDate: Date? { entries.last?.timestamp }

    private var entriesKey: String {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyyMMdd"
        return "hydration_entries_" + fmt.string(from: Calendar.current.startOfDay(for: selectedDay))
    }

    // NEW: Legacy total key helper (used only for controlled migration, not cross‑day copying)
    private var legacyTotalKey: String {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyyMMdd"
        return "hydration_ml_" + fmt.string(from: Calendar.current.startOfDay(for: selectedDay))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            progressSection
            pillsRow
            footerRow
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .overlay(goalBadgeOverlay, alignment: .topTrailing)
        .onAppear { loadEntries() }
        .onChange(of: selectedDay) { _ in loadEntries() }
        .onChange(of: entries) { _ in persistEntries() }
        .onChange(of: ml) { _ in onTotalChange() }
        .onChange(of: ml) { newVal in
            if Calendar.current.isDateInToday(selectedDay),
               newVal >= goal, !showGoalBadge, goal > 0 {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) { showGoalBadge = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation { showGoalBadge = false }
                }
            }
        }
    }

    // MARK: UI Sections
    private var header: some View {
        HStack {
            Text("Hydration")
                .font(.headline).foregroundColor(.white)
            Spacer()
            Text("\(Int(round(currentOz)))/\(Int(round(goalOz))) oz")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white.opacity(0.85))
        }
    }
    private var progressSection: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.white.opacity(0.15))
                    .frame(height: 12)
                GeometryReader { geo in
                    let width = geo.size.width
                    if goal > 0 {
                        let paceX = width * pacePct
                        Path { p in
                            p.move(to: CGPoint(x: paceX, y: 0))
                            p.addLine(to: CGPoint(x: paceX, y: 12))
                        }
                        .stroke(Color.white.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4,3]))
                        .animation(.easeInOut(duration: 0.5), value: pacePct)
                    }
                    RoundedRectangle(cornerRadius: 10)
                        .fill(gradientForPct(pct))
                        .frame(width: width * CGFloat(pct), height: 12)
                        .animation(.spring(response: 0.55, dampingFraction: 0.85), value: pct)
                }
                .frame(height: 12)
            }
            HStack {
                Text("\(Int(pct * 100))%")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.18)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
                Spacer()
                Text("Pace \(Int(pacePct * 100))%")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(aheadOfPace ? Color.green.opacity(0.35) : Color.white.opacity(0.18))
                    )
                    .overlay(
                        Capsule().stroke(Color.white.opacity(aheadOfPace ? 0.55 : 0.25), lineWidth: 0.8)
                    )
                    .animation(.easeInOut(duration: 0.35), value: aheadOfPace)
            }
            .foregroundColor(.white)
        }
    }
    private var pillsRow: some View {
        HStack(spacing: 6) {
            ForEach(ounceOptions, id: \.self) { oz in
                Button { add(oz: oz) } label: {
                    Text("\(oz) oz")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.blue.opacity(0.30)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
    private var footerRow: some View {
        HStack(spacing: 10) {
            Text("Last: \(timeSinceLastLog())")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.6))
            Spacer()
            if ml > 0 {
                Button {
                    undoLast()
                } label: {
                    Text("Undo")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(entries.isEmpty ? Color.gray.opacity(0.25) : Color.red.opacity(0.28))
                        )
                        .overlay(
                            Capsule().stroke(Color.red.opacity(entries.isEmpty ? 0 : 0.55), lineWidth: entries.isEmpty ? 0 : 0.9)
                        )
                        .foregroundColor(.white.opacity(entries.isEmpty ? 0.5 : 1))
                }
                .disabled(entries.isEmpty)
            }
            Button {
                withAnimation {
                    ml = 0
                    entries = []
                    persistEntries()
                }
            } label: {
                Text("Reset")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.18)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
            }
        }
    }
    private var goalBadgeOverlay: some View {
        Group {
            if showGoalBadge {
                Text("Goal!")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        LinearGradient(colors: [.green, .mint],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: Capsule()
                    )
                    .shadow(color: .green.opacity(0.45), radius: 8, x: 0, y: 4)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.top, 4)
        .padding(.trailing, 8)
    }

    // MARK: Actions / persistence / helpers
    private func add(oz: Int) {
        let amount = Double(oz) * 29.5735
        entries.append(HydrationEntry(amountML: amount, timestamp: Date()))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) { ml += amount }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    private func undoLast() {
        guard let last = entries.popLast() else { return }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            ml = max(0, ml - last.amountML)
        }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }
    private func timeSinceLastLog() -> String {
        guard let last = lastLogDate else { return "—" }
        let mins = Int(Date().timeIntervalSince(last) / 60)
        if mins < 1 { return "just now" }
        if mins < 60 { return "\(mins)m ago" }
        let hrs = mins / 60
        let rem = mins % 60
        return rem == 0 ? "\(hrs)h ago" : "\(hrs)h \(rem)m ago"
    }

    // FIX REFINED: only migrate legacy total if legacy key present; DO NOT fabricate entries from leftover ml.
    private func loadEntries() {
        guard let data = UserDefaults.standard.data(forKey: entriesKey),
              let decoded = try? JSONDecoder().decode([HydrationEntry].self, from: data) else {
            // Migration path (legacy total)
            let legacyTotal = UserDefaults.standard.double(forKey: legacyTotalKey)
            if legacyTotal > 0 {
                let migrated = HydrationEntry(amountML: legacyTotal, timestamp: selectedDay)
                entries = [migrated]
                ml = legacyTotal
                persistEntries()
                UserDefaults.standard.removeObject(forKey: legacyTotalKey)
            } else {
                entries = []
                // Do NOT set ml here (prevents overwriting bound value for another day)
            }
            return
        }
        entries = decoded
        let sum = decoded.reduce(0) { $0 + $1.amountML }
        if abs(sum - ml) > 0.5 { ml = sum }
    }

    private func persistEntries() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: entriesKey)
        }
    }

    private func gradientForPct(_ p: Double) -> LinearGradient {
        if p < 0.34 {
            return LinearGradient(colors: [.blue.opacity(0.55), .blue.opacity(0.35)],
                                  startPoint: .top, endPoint: .bottom)
        } else if p < 0.67 {
            return LinearGradient(colors: [.blue, .cyan],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        } else if p < 1.0 {
            return LinearGradient(colors: [.cyan, .teal],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        } else {
            return LinearGradient(colors: [.green, .mint],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private struct HydrationEntry: Codable, Identifiable, Equatable {
        let id: UUID
        let amountML: Double
        let timestamp: Date
        init(id: UUID = UUID(), amountML: Double, timestamp: Date) {
            self.id = id
            self.amountML = amountML
            self.timestamp = timestamp
        }
        static func ==(lhs: HydrationEntry, rhs: HydrationEntry) -> Bool { lhs.id == rhs.id }
    }
}

// MARK: - MealGroupCard (collapsible)
private struct MealGroupCard: View {
    let meal: MealType
    let items: [FoodItem]
    @Binding var isExpanded: Bool
    let helperTextWhenEmpty: String
    var onAddFood: () -> Void
    var onCopyYesterday: () -> Void
    var onEdit: (FoodItem) -> Void
    var onDelete: (FoodItem) -> Void

    @State private var openRowID: UUID? = nil

    private var totals: (p:Int,c:Int,f:Int,cal:Int) {
        let p = items.reduce(0){$0 + Int($1.protein)}
        let c = items.reduce(0){$0 + Int($1.carbs)}
        let f = items.reduce(0){$0 + Int($1.fat)}
        let cal = items.reduce(0){$0 + Int($1.calories)}
        return (p,c,f,cal)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if isExpanded {
                Rectangle().fill(Color.black.opacity(0.22)).frame(height: 1)
                content
            }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
        .padding(.bottom, 4)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: isExpanded)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(meal.title)
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(.primary.opacity(0.9))
                .onTapGesture { toggle() }

            Spacer(minLength: 8)

            if !isExpanded {
                if items.isEmpty {
                    Text(helperTextWhenEmpty)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else {
                    Text("\(totals.p)P \(totals.c)C \(totals.f)F • \(totals.cal) kcal")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            } else if items.isEmpty {
                Text(helperTextWhenEmpty)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Menu {
                Button { onAddFood() } label: {
                    Label("Add Food", systemImage: "plus.circle")
                }
                Button { onCopyYesterday() } label: {
                    Label("Copy Yesterday's \(meal.title)", systemImage: "clock.arrow.circlepath")
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundColor(.blue)
            }
            .buttonStyle(.plain)

            Button(action: toggle) {
                Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                    .font(.title3)
                    .foregroundColor(.secondary)
                    .accessibilityLabel(isExpanded ? "Collapse \(meal.title)" : "Expand \(meal.title)")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
        .onTapGesture { toggle() }
    }

    private func toggle() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            isExpanded.toggle()
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private var content: some View {
        Group {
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
                    .contextMenu {
                        Button("Edit") { onEdit(item) }
                        Button("Duplicate") {
                            onEdit(FoodItem(name: item.name,
                                            protein: item.protein,
                                            carbs: item.carbs,
                                            fat: item.fat,
                                            date: Date(),
                                            meal: item.meal))
                        }
                        Button(role: .destructive) { onDelete(item) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    if item.id != items.last?.id {
                        Rectangle().fill(Color.black.opacity(0.10)).frame(height: 0.5)
                    }
                }

                Rectangle().fill(Color.black.opacity(0.1)).frame(height: 0.5)
                HStack {
                    Text("Total: \(totals.p)g P • \(totals.c)g C • \(totals.f)g F")
                        .font(.footnote).foregroundColor(.secondary)
                    Spacer()
                    Text("\(totals.cal) kcal")
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
    }
}

// MARK: - Swipeable Row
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
                Spacer()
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

            FoodRowInline(item: item, onEdit: onEdit)
                .background(Color.clear)
                .contentShape(Rectangle())
                .offset(x: offsetX)
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { value in
                            var t = value.translation.width
                            if isOpen { t -= -revealWidth }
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

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    Text("• \(Int(item.calories)) kcal")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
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

// MARK: - Add Food Card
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
                    Text("Add Food").fontWeight(.semibold)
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
            .onChange(of: text) { _ in
                let filtered = text.filter { "0123456789.".contains($0) }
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

// MARK: - Quick Add Sheet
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
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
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
