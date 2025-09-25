import SwiftUI

struct ContentView: View {
    // Computed label for the current week's date range, e.g., "Sep 12 – 19 2025"
    private var weekRangeLabel: String {
        let calendar = Calendar.current
        // Use the current anchor day to determine which week is shown
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: anchorDay)
        let weekStart = calendar.date(from: comps).map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: anchorDay)
        let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart

        let df1 = DateFormatter(); df1.dateFormat = "MMM d"
        let dfD = DateFormatter(); dfD.dateFormat = "d"
        let dfY = DateFormatter(); dfY.dateFormat = "yyyy"
        let sameMonth = calendar.component(.month, from: weekStart) == calendar.component(.month, from: weekEnd)
        let base = sameMonth
            ? "\(df1.string(from: weekStart)) – \(dfD.string(from: weekEnd))"
            : "\(df1.string(from: weekStart)) – \(df1.string(from: weekEnd))"
        return base + " " + dfY.string(from: weekEnd)
    }

    @State private var anchorDay: Date = Calendar.current.startOfDay(for: Date())
    @State var age: Int = 10
    @State var weight: Int = 180
    @State var heightInches: Double = 67
    @State private var showingPlanner = false
    @State private var savedPlans: [WeekPlan] = []

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 12) {
                // Calendar navigation capsule: chevrons + week range label
                HStack(spacing: 8) {
                    Button(action: { shiftWeek(-1) }) {
                        Image(systemName: "chevron.left")
                            .font(.headline)
                    }
                    Text(weekRangeLabel)
                        .font(.subheadline.weight(.semibold))
                    Button(action: { shiftWeek(1) }) {
                        Image(systemName: "chevron.right")
                            .font(.headline)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.teal))
                .foregroundColor(.white)

                // Today capsule
                Button(action: {
                    anchorDay = Calendar.current.startOfDay(for: Date())
                }) {
                    Text("Today")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.teal))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                Button {
                    showingPlanner = true
                } label: {
                    Image(systemName: "calendar.badge.plus")
                        .font(.headline)
                        .padding(8)
                        .background(Circle().fill(Color.teal))
                        .foregroundColor(.white)
                        .accessibilityLabel("Plan week")
                }
                .buttonStyle(.plain)
            }
            HStack {
                Text("Age")
                Spacer()
                WheelNumberPickerRow(
                    title: "Age",
                    value: $age,
                    range: 1...18,
                    unit: "yrs"
                )
            }
            HStack {
                Text("Height")
                Spacer()
                HeightPickerRow(
                    title: "Height",
                    heightInches: $heightInches
                )
            }
            HStack {
                Text("Weight")
                Spacer()
                WheelNumberPickerRow(
                    title: "Weight",
                    value: $weight,
                    range: 50...300,
                    unit: "lbs"
                )
            }
        }
        .padding()
        .onAppear { autoPresentPlannerIfNeeded() }
        .onChange(of: anchorDay) { _ in
            autoPresentPlannerIfNeeded()
        }
        .sheet(isPresented: $showingPlanner) {
            WeekPlannerSheet(weekStart: weekStartDateForAnchor(), initialPlan: planForCurrentWeek()) { plan in
                // Save or replace the plan for this week
                if let idx = savedPlans.firstIndex(where: { Calendar.current.isDate($0.weekStart, inSameDayAs: plan.weekStart) }) {
                    savedPlans[idx] = plan
                } else {
                    savedPlans.append(plan)
                }
            }
        }
    }

    private func planForCurrentWeek() -> WeekPlan? {
        let start = weekStartDateForAnchor()
        return savedPlans.first { Calendar.current.isDate($0.weekStart, inSameDayAs: start) }
    }

    private func autoPresentPlannerIfNeeded() {
        // Automatically present the planner when the current week has no saved plan
        let hasPlan = planForCurrentWeek() != nil
        if !hasPlan && !showingPlanner {
            DispatchQueue.main.async {
                showingPlanner = true
            }
        }
    }

    private func weekStartDateForAnchor() -> Date {
        let calendar = Calendar.current
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: anchorDay)
        let start = calendar.date(from: comps).map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: anchorDay)
        return start
    }

    private func shiftWeek(_ delta: Int) {
        if let new = Calendar.current.date(byAdding: .weekOfYear, value: delta, to: anchorDay) {
            anchorDay = Calendar.current.startOfDay(for: new)
        }
    }
}

