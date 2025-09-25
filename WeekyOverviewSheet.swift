import SwiftUI
import Charts

// MARK: - Weekly Overview Sheet (Nutrition + Workouts + Settings)
struct WeeklyOverviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var nutritionVM: NutritionViewModel
    @EnvironmentObject var workoutVM: WorkoutViewModel

    @AppStorage("goalProtein")  private var goalProtein:  Double = 150
    @AppStorage("goalCarbs")    private var goalCarbs:    Double = 200
    @AppStorage("goalFat")      private var goalFat:      Double = 60
    @AppStorage("goalCalories") private var goalCalories: Double = 2200
    @AppStorage("goalHydrationOz") private var hydrationGoalOz: Double = 100

    @State private var anchorDay: Date = Calendar.current.startOfDay(for: Date())
    @State private var selectedTab: Tab = .overview

    private var calendar: Calendar { .current }

    enum Tab: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case nutrition = "Nutrition"
        case workouts  = "Workouts"
        case account   = "Account"
        var id: String { rawValue }
    }

    // Week Helpers
    private var weekStart: Date {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: anchorDay)
        return calendar.date(from: comps).map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: anchorDay)
    }
    private var weekDays: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }
    private func isInCurrentWeek(_ date: Date) -> Bool {
        calendar.isDate(date, equalTo: weekStart, toGranularity: .weekOfYear) &&
        calendar.isDate(date, equalTo: weekStart, toGranularity: .yearForWeekOfYear)
    }

    // Nutrition Aggregation
    private var weekFoodItems: [FoodItem] {
        nutritionVM.items.filter { isInCurrentWeek($0.date) }
    }
    private var dayCalories: [Date: Double] {
        Dictionary(grouping: weekFoodItems, by: { calendar.startOfDay(for: $0.date) })
            .mapValues { $0.reduce(0) { $0 + $1.calories } }
    }
    private var totals: (protein: Double, carbs: Double, fat: Double, calories: Double) {
        weekFoodItems.reduce(into: (0,0,0,0)) { acc, item in
            acc.protein  += item.protein
            acc.carbs    += item.carbs
            acc.fat      += item.fat
            acc.calories += item.calories
        }
    }

    // Workouts Aggregation
    private var weekWorkouts: [WorkoutEntry] {
        workoutVM.entries.filter { isInCurrentWeek($0.date) }
    }
    // Precompute sorted to avoid ViewBuilder inference issues
    private var weekWorkoutsSorted: [WorkoutEntry] {
        weekWorkouts.sorted { $0.date < $1.date }
    }
    private var workoutStats: (sessions: Int, plannedSets: Int, completedSets: Int, volume: Double) {
        weekWorkouts.reduce(into: (0,0,0,0)) { acc, entry in
            acc.sessions += 1
            acc.plannedSets += entry.plannedSets
            acc.completedSets += entry.completedSets
            acc.volume += entry.completedVolume
        }
    }

    private var weekCaloriesGoal: Double { goalCalories * 7 }
    private var weekProteinGoal: Double  { goalProtein * 7 }
    private var weekCarbGoal: Double     { goalCarbs * 7 }
    private var weekFatGoal: Double      { goalFat * 7 }

    private var weekRangeLabel: String {
        guard let last = weekDays.last else { return "" }
        let df1 = DateFormatter(); df1.dateFormat = "MMM d"
        let dfD = DateFormatter(); dfD.dateFormat = "d"
        let sameMonth = calendar.component(.month, from: weekStart) == calendar.component(.month, from: last)
        return sameMonth
            ? "\(df1.string(from: weekStart)) – \(dfD.string(from: last))"
            : "\(df1.string(from: weekStart)) – \(df1.string(from: last))"
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                header
                tabPicker
                ScrollView {
                    VStack(spacing: 28) {
                        switch selectedTab {
                        case .overview: overviewSection
                        case .nutrition: nutritionSection
                        case .workouts: workoutsSection
                        case .account: AccountSheetInner() // reuse existing account settings FORM content
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            }
            .background(
                LinearGradient(colors: [Color(.systemBlue), Color(.systemBackground)],
                               startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            )
            .navigationBarHidden(true)
        }
        .onAppear { anchorDay = calendar.startOfDay(for: Date()) }
    }

    // MARK: Header
    private var header: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Weekly Overview")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            HStack(spacing: 12) {
                Button { shiftWeek(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .padding(8)
                        .background(Circle().fill(Color.white.opacity(0.18)))
                }
                Button { anchorDay = calendar.startOfDay(for: Date()) } label: {
                    Text("This Week")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.20)))
                }
                Button { shiftWeek(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.headline)
                        .padding(8)
                        .background(Circle().fill(Color.white.opacity(0.18)))
                }
                Spacer()
                Text(weekRangeLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color.black.opacity(0.25))
    }

    private func shiftWeek(_ delta: Int) {
        if let new = calendar.date(byAdding: .weekOfYear, value: delta, to: anchorDay) {
            anchorDay = calendar.startOfDay(for: new)
        }
    }

    // MARK: Tab Picker
    private var tabPicker: some View {
        HStack {
            ForEach(Tab.allCases) { t in
                Button { selectedTab = t } label: {
                    Text(t.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(selectedTab == t ? .black : .white)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selectedTab == t ? Color.white : Color.white.opacity(0.15))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: Overview Section
    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            macroSummaryCard
            workoutSummaryCard
            if #available(iOS 16.0, *) {
                weeklyCaloriesChart
            } else {
                caloriesListFallback
            }
        }
    }

    private var macroSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Nutrition Summary")
                .font(.headline)
            HStack {
                macroBlock(title: "Calories", value: totals.calories, goal: weekCaloriesGoal, unit: "kcal")
                Spacer()
                macroBlock(title: "Protein", value: totals.protein, goal: weekProteinGoal, unit: "g")
                Spacer()
                macroBlock(title: "Carbs", value: totals.carbs, goal: weekCarbGoal, unit: "g")
                Spacer()
                macroBlock(title: "Fat", value: totals.fat, goal: weekFatGoal, unit: "g")
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.ultraThinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private func macroBlock(title: String, value: Double, goal: Double, unit: String) -> some View {
        let pct = goal > 0 ? value / goal : 0
        return VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            Text("\(Int(value.rounded())) \(unit)")
                .font(.subheadline.bold())
            ProgressView(value: min(max(pct, 0), 1))
                .progressViewStyle(.linear)
                .tint(progressColor(for: pct))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressColor(for pct: Double) -> Color {
        switch pct {
        case ..<0.8: return .red
        case ..<1.05: return .green
        default: return .orange
        }
    }

    private var workoutSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Workouts Summary")
                .font(.headline)
            HStack(spacing: 20) {
                workoutStat(title: "Sessions", value: "\(workoutStats.sessions)")
                workoutStat(title: "Sets", value: "\(workoutStats.completedSets)/\(workoutStats.plannedSets)")
                workoutStat(title: "Volume", value: String(format: "%.0f", workoutStats.volume))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.ultraThinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private func workoutStat(title: String, value: String) -> some View {
        VStack {
            Text(value)
                .font(.headline)
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Nutrition Section
    private var nutritionSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            macroSummaryCard
            if #available(iOS 16.0, *) {
                weeklyCaloriesChart
            } else {
                caloriesListFallback
            }
            perDayMacroList
        }
    }

    private var perDayMacroList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Breakdown")
                .font(.headline)
            ForEach(weekDays, id: \.self) { day in
                let items = weekFoodItems.filter { calendar.isDate($0.date, inSameDayAs: day) }
                let t = items.reduce(into: (p:0.0,c:0.0,f:0.0,k:0.0)) { a, it in
                    a.p+=it.protein; a.c+=it.carbs; a.f+=it.fat; a.k+=it.calories
                }
                HStack {
                    Text(dayFormatter.string(from: day))
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(t.k)) kcal")
                        .foregroundColor(.secondary)
                    Text("P\(Int(t.p)) C\(Int(t.c)) F\(Int(t.f))")
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
            }
        }
    }

    // MARK: Workouts Section
    private var workoutsSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            workoutSummaryCard
            VStack(alignment: .leading, spacing: 8) {
                Text("Sessions")
                    .font(.headline)
                if weekWorkoutsSorted.isEmpty {
                    Text("No workouts this week.")
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(weekWorkoutsSorted, id: \.id) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(dayTimeFormatter.string(from: entry.date))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(entry.completedSets)/\(entry.plannedSets) sets")
                                    .font(.caption)
                                    .foregroundColor(entry.isCompleted ? .green : .secondary)
                            }
                            Text(entry.exercise)
                                .font(.callout)
                                .lineLimit(2)
                            // Use the compact one-line grammar from WorkoutEntry
                            Text(entry.compactDetailLine)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 6)
                        Divider().opacity(0.25)
                    }
                }
            }
        }
    }

    // MARK: Charts
    @available(iOS 16.0, *)
    private var weeklyCaloriesChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Calories (Week)")
                .font(.headline)
            Chart {
                ForEach(weekDays, id: \.self) { day in
                    BarMark(
                        x: .value("Day", day, unit: .day),
                        y: .value("Calories", dayCalories[day] ?? 0)
                    )
                    .foregroundStyle( (dayCalories[day] ?? 0) >= goalCalories ? .green : .blue )
                }
            }
            .frame(height: 180)
            .chartXAxis {
                AxisMarks(values: weekDays) { day in
                    AxisValueLabel {
                        if let d = day.as(Date.self) {
                            Text(shortDayFormatter.string(from: d))
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.ultraThinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private var caloriesListFallback: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Calories (Week)")
                .font(.headline)
            ForEach(weekDays, id: \.self) { day in
                HStack {
                    Text(shortDayFormatter.string(from: day))
                    Spacer()
                    Text("\(Int(dayCalories[day] ?? 0)) kcal")
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.ultraThinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    // MARK: Account Tab Content Wrapper
    private struct AccountSheetInner: View {
        var body: some View {
            // Reuse existing AccountSheetView content but without its NavigationView
            AccountSheetView() // It already wraps in NavigationView; acceptable inside this sheet tab.
                .frame(minHeight: 600)
        }
    }

    // MARK: Formatters
    private var shortDayFormatter: DateFormatter {
        let f = DateFormatter(); f.dateFormat = "EEE"; return f
    }
    private var dayFormatter: DateFormatter {
        let f = DateFormatter(); f.dateFormat = "EEE, MMM d"; return f
    }
    private var dayTimeFormatter: DateFormatter {
        let f = DateFormatter(); f.dateFormat = "EEE h:mm a"; return f
    }
}
