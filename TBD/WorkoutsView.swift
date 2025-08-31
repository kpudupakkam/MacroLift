import SwiftUI
import UIKit

// MARK: - Model

enum MuscleGroup: String, CaseIterable, Identifiable, Codable {
    case chest, back, shoulders, legs, arms, core
    var id: String { rawValue }

    var title: String {
        switch self {
        case .chest: "Chest"
        case .back: "Back"
        case .shoulders: "Shoulders"
        case .legs: "Legs"
        case .arms: "Arms"
        case .core: "Core"
        }
    }
    var icon: String {
        switch self {
        case .chest: "heart.fill"
        case .back: "rectangle.portrait.and.arrow.right"
        case .shoulders: "figure.strengthtraining.traditional"
        case .legs: "figure.run"
        case .arms: "dumbbell.fill"
        case .core: "figure.core.training"
        }
    }
    var tint: Color {
        switch self {
        case .chest: .red
        case .back: .blue
        case .shoulders: .orange
        case .legs: .purple
        case .arms: .green
        case .core: .teal
        }
    }
}

struct WorkoutSet: Identifiable, Codable, Equatable {
    let id: UUID
    var weight: Double
    var reps: Int
    var isCompleted: Bool

    init(id: UUID = UUID(), weight: Double, reps: Int, isCompleted: Bool = false) {
        self.id = id
        self.weight = weight
        self.reps = reps
        self.isCompleted = isCompleted
    }

    var volume: Double { weight * Double(reps) }
}

struct WorkoutEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var date: Date            // Interpreted as START TIME for calendar view
    var exercise: String
    var muscle: MuscleGroup
    var setsDetail: [WorkoutSet]

    init(id: UUID = UUID(), date: Date, exercise: String, muscle: MuscleGroup, weight: Double, reps: Int, sets: Int, notes: String? = nil) {
        self.id = id
        self.date = date
        self.exercise = exercise
        self.muscle = muscle
        self.setsDetail = (0..<max(sets, 0)).map { _ in WorkoutSet(weight: weight, reps: reps) }
    }

    var plannedSets: Int { setsDetail.count }
    var detailLine: String {
        if let first = setsDetail.first {
            return "\(plannedSets) sets: \(Int(first.weight)) lbs × \(first.reps) reps"
        } else { return "0 sets" }
    }

    var completedSets: Int { setsDetail.filter { $0.isCompleted }.count }
    var completedReps: Int { setsDetail.filter { $0.isCompleted }.reduce(0) { $0 + $1.reps } }
    var completedVolume: Double { setsDetail.filter { $0.isCompleted }.reduce(0) { $0 + $1.volume } }
}

// MARK: - ViewModel

final class WorkoutViewModel: ObservableObject {
    @Published var entries: [WorkoutEntry] = []

    func add(_ e: WorkoutEntry) { entries.insert(e, at: 0) }
    func addMany(_ arr: [WorkoutEntry]) { entries.insert(contentsOf: arr, at: 0) }
    func remove(_ e: WorkoutEntry) { entries.removeAll { $0.id == e.id } }

    func toggleSet(entryID: UUID, setID: UUID) {
        guard let eIdx = entries.firstIndex(where: { $0.id == entryID }),
              let sIdx = entries[eIdx].setsDetail.firstIndex(where: { $0.id == setID }) else { return }
        entries[eIdx].setsDetail[sIdx].isCompleted.toggle()
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    func updateSet(entryID: UUID, setID: UUID, weight: Double, reps: Int) {
        guard let eIdx = entries.firstIndex(where: { $0.id == entryID }),
              let sIdx = entries[eIdx].setsDetail.firstIndex(where: { $0.id == setID }) else { return }
        entries[eIdx].setsDetail[sIdx].weight = weight
        entries[eIdx].setsDetail[sIdx].reps = reps
    }
}

// MARK: - Suggested “Today” samples (placeholders)

private struct SuggestedWorkout: Identifiable {
    let id = UUID()
    let exercise: String
    let muscle: MuscleGroup
    let weight: Int
    let reps: Int
    let sets: Int
    var detailLine: String { "\(sets) sets: \(weight) lbs × \(reps) reps" }
}
private let todaySuggestions: [SuggestedWorkout] = [
    .init(exercise: "Back Squat",      muscle: .legs,      weight: 225, reps: 10, sets: 3),
    .init(exercise: "Barbell Row",     muscle: .back,      weight: 135, reps: 10, sets: 3),
    .init(exercise: "Bench Press",     muscle: .chest,     weight: 185, reps: 10, sets: 3),
    .init(exercise: "Cable Crunch",    muscle: .core,      weight: 70,  reps: 15, sets: 3),
    .init(exercise: "Dumbbell Curl",   muscle: .arms,      weight: 35,  reps: 10, sets: 3),
    .init(exercise: "Overhead Press",  muscle: .shoulders, weight: 95,  reps: 10, sets: 3)
]

// MARK: - Planner item

struct PlannedItem: Identifiable, Equatable {
    let id = UUID()
    var exercise: String
    var muscle: MuscleGroup
    var weight: String
    var reps: String
    var sets: String
    var notes: String
}

// MARK: - Main Screen

struct WorkoutView: View {
    @StateObject private var viewModel = WorkoutViewModel()

    @State private var showAccount = false
    @State private var showPlanner = false
    @State private var showWeekCalendar = false

    @State private var selectedDay = Calendar.current.startOfDay(for: Date())
    @State private var editingSet: EditingSet?

    private let caloriesFromVolumeFactor: Double = 0.002
    private let caloriesGoal: Int? = nil

    private var cal: Calendar { .current }
    private var isToday: Bool { cal.isDateInToday(selectedDay) }

    private var dayEntries: [WorkoutEntry] {
        viewModel.entries
            .filter { cal.isDate($0.date, inSameDayAs: selectedDay) }
            .sorted { $0.exercise < $1.exercise }
    }
    private var plannedSetsTotal: Int { dayEntries.reduce(0) { $0 + $1.plannedSets } }
    private var completedSetsTotal: Int { dayEntries.reduce(0) { $0 + $1.completedSets } }
    private var completedRepsTotal: Int { dayEntries.reduce(0) { $0 + $1.completedReps } }
    private var caloriesBurned: Int {
        let vol = dayEntries.reduce(0.0) { $0 + $1.completedVolume }
        return Int((vol * caloriesFromVolumeFactor).rounded())
    }
    private var completionPct: Double {
        guard plannedSetsTotal > 0 else { return 0 }
        return min(1.0, Double(completedSetsTotal) / Double(plannedSetsTotal))
    }

    private var weekStart: Date { startOfWeek(for: selectedDay) }
    private var weekDays: [Date] { (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) } }
    private func entries(on day: Date) -> [WorkoutEntry] {
        viewModel.entries.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.sorted { $0.exercise < $1.exercise }
    }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 12) {
                        TodaySummaryCard(
                            isToday: isToday,
                            sets: completedSetsTotal,
                            reps: completedRepsTotal,
                            calories: caloriesBurned,
                            plannedSets: plannedSetsTotal,
                            percentComplete: completionPct,
                            caloriesGoal: caloriesGoal
                        )
                        .padding(.horizontal, 10)

                        WeekCard(
                            weekStart: weekStart,
                            days: weekDays,
                            selectedDay: selectedDay,
                            dayEntriesProvider: { day in entries(on: day) },
                            onSelectDay: { selectedDay = $0 },
                            onPrevWeek: { shiftWeek(-1) },
                            onNextWeek: { shiftWeek(1) },
                            onToggleSet: { entryID, setID in
                                viewModel.toggleSet(entryID: entryID, setID: setID)
                            },
                            onEditSet: { entryID, set in
                                editingSet = EditingSet(entryID: entryID, set: set)
                            }
                        )
                        .padding(.horizontal, 10)
                    }
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Workouts")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showWeekCalendar = true
                    } label: {
                        Image(systemName: "calendar")
                            .font(.title2)
                            .padding(.trailing, 2)
                    }
                    .accessibilityLabel("Open weekly calendar")
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showPlanner = true
                    } label: {
                        Image(systemName: "plus.circle")
                            .font(.title2)
                    }
                    .accessibilityLabel("Plan workouts")
                    AccountButton { showAccount = true }
                }
            }
            .sheet(isPresented: $showAccount) { AccountSheetView() }
            .sheet(isPresented: $showPlanner) {
                WorkoutPlannerSheet(
                    initialDate: selectedDay,
                    preload: entriesForDay(selectedDay),
                    onSave: { date, items in
                        let base = Calendar.current.startOfDay(for: date)
                        // Assign sequential times starting 8 AM for calendar view usefulness
                        for (idx, item) in items.enumerated() {
                            let start = Calendar.current.date(bySettingHour: 8 + idx, minute: 30, second: 0, of: base) ?? base
                            let newEntry = WorkoutEntry(
                                date: start,
                                exercise: item.exercise,
                                muscle: item.muscle,
                                weight: Double(item.weight) ?? 0,
                                reps: Int(item.reps) ?? 0,
                                sets: Int(item.sets) ?? 0,
                                notes: item.notes.isEmpty ? nil : item.notes
                            )
                            viewModel.add(newEntry)
                        }
                        selectedDay = base
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    }
                )
            }
            .sheet(item: $editingSet) { payload in
                EditSetSheet(
                    set: payload.set,
                    onSave: { newWeight, newReps in
                        viewModel.updateSet(entryID: payload.entryID, setID: payload.set.id, weight: newWeight, reps: newReps)
                    }
                )
            }
            .fullScreenCover(isPresented: $showWeekCalendar) {
                WeekScheduleView(
                    isPresented: $showWeekCalendar,
                    allEntries: viewModel.entries,
                    onAdd: { showPlanner = true }
                )
            }
        }
    }

    private func startOfWeek(for date: Date) -> Date {
        var cal = Calendar.current
        cal.firstWeekday = 1
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps) ?? Calendar.current.startOfDay(for: date)
    }
    private func shiftWeek(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .weekOfYear, value: delta, to: weekStart) {
            selectedDay = d
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    private func entriesForDay(_ date: Date) -> [PlannedItem] {
        let start = Calendar.current.startOfDay(for: date)
        return viewModel.entries
            .filter { Calendar.current.isDate($0.date, inSameDayAs: start) }
            .map { e in
                PlannedItem(exercise: e.exercise,
                            muscle: e.muscle,
                            weight: e.setsDetail.first.map { String(Int($0.weight)) } ?? "0",
                            reps: e.setsDetail.first.map { String($0.reps) } ?? "0",
                            sets: String(e.setsDetail.count),
                            notes: "")
            }
    }
}

// MARK: - Editing payload

private struct EditingSet: Identifiable {
    let entryID: UUID
    var set: WorkoutSet
    var id: UUID { `set`.id }
}

// MARK: - Progress Rings + Summary Card

private struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 8
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.25), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))%").font(.footnote).bold().foregroundColor(.white)
        }
    }
}

private struct MiniStatRing: View {
    var title: String
    var valueText: String
    var progress: Double
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.25), lineWidth: 5).frame(width: 28, height: 28)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 28, height: 28)
            }
            Text(title).font(.caption2).foregroundColor(.white.opacity(0.9))
            Text(valueText).font(.subheadline).bold().foregroundColor(.white)
        }.frame(minWidth: 72)
    }
}

private struct TodaySummaryCard: View {
    let isToday: Bool
    let sets: Int
    let reps: Int
    let calories: Int
    let plannedSets: Int
    let percentComplete: Double
    let caloriesGoal: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ProgressRing(progress: percentComplete, lineWidth: 7)
                    .frame(width: 36, height: 36)
                    .padding(8)
                    .background(.ultraThinMaterial, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(isToday ? "Today" : "Selected Day")
                        .font(.headline)
                        .foregroundColor(.white)
                    HStack(spacing: 4) {
                        Text("Calories:").font(.subheadline).foregroundColor(.white.opacity(0.9))
                        if let goal = caloriesGoal {
                            Text("\(calories) / \(goal)").font(.subheadline).bold().foregroundColor(.white)
                        } else {
                            Text("\(calories)").font(.subheadline).bold().foregroundColor(.white)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(calories)").font(.title3).fontWeight(.bold).foregroundColor(.black)
                    Text("kcal burned").font(.footnote).foregroundColor(.black.opacity(0.7))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.85)))
            }
            HStack(spacing: 18) {
                MiniStatRing(title: "Sets", valueText: "\(sets)",
                             progress: plannedSets == 0 ? 0 : min(1, Double(sets) / Double(max(plannedSets, 1))))
                MiniStatRing(title: "Reps", valueText: "\(reps)", progress: reps == 0 ? 0.05 : 0.35)
                MiniStatRing(title: "kcal", valueText: "\(calories)",
                             progress: caloriesGoal.map { min(1, Double(calories) / Double(max($0, 1))) } ?? (calories == 0 ? 0.05 : 0.35))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Week Card (compact week summary)

private struct WeekCard: View {
    let weekStart: Date
    let days: [Date]
    let selectedDay: Date
    let dayEntriesProvider: (Date) -> [WorkoutEntry]
    let onSelectDay: (Date) -> Void
    let onPrevWeek: () -> Void
    let onNextWeek: () -> Void
    let onToggleSet: (UUID, UUID) -> Void
    let onEditSet: (UUID, WorkoutSet) -> Void

    private static let headerDF: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "MMM d"; return f
    }()

    var body: some View {
        VStack(spacing: 8) {
            HeaderRow(
                start: weekStart,
                end: days.last ?? weekStart,
                onPrev: onPrevWeek,
                onNext: onNextWeek
            )

            Rectangle().fill(Color.black.opacity(0.22)).frame(height: 1)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(days, id: \.self) { day in
                        DayColumn(
                            day: day,
                            isSelected: Calendar.current.isDate(day, inSameDayAs: selectedDay),
                            entries: dayEntriesProvider(day),
                            onTapDay: { onSelectDay(day) },
                            onToggleSet: { entryID, setID in onToggleSet(entryID, setID) },
                            onEditSet: { entryID, set in onEditSet(entryID, set) }
                        )
                        .frame(width: 160)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { v in
                    if v.translation.width < -44 { onNextWeek() }
                    if v.translation.width >  44 { onPrevWeek() }
                }
        )
    }

    private struct HeaderRow: View {
        let start: Date
        let end: Date
        let onPrev: () -> Void
        let onNext: () -> Void

        var body: some View {
            HStack {
                Button(action: onPrev) {
                    Image(systemName: "chevron.left.circle.fill").font(.title2).foregroundColor(.blue)
                }.buttonStyle(.plain)

                Text("\(WeekCard.headerDF.string(from: start)) – \(WeekCard.headerDF.string(from: end))")
                    .font(.headline).fontWeight(.semibold)

                Button(action: onNext) {
                    Image(systemName: "chevron.right.circle.fill").font(.title2).foregroundColor(.blue)
                }.buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 6)
        }
    }

    private struct DayColumn: View {
        let day: Date
        let isSelected: Bool
        let entries: [WorkoutEntry]
        let onTapDay: () -> Void
        let onToggleSet: (UUID, UUID) -> Void
        let onEditSet: (UUID, WorkoutSet) -> Void

        private static let headDF: DateFormatter = {
            let f = DateFormatter(); f.dateFormat = "EEE d"; return f
        }()

        var body: some View {
            VStack(spacing: 8) {
                Text(Self.headDF.string(from: day))
                    .font(.subheadline).bold()
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(isSelected ? Color.blue.opacity(0.22) : Color.white.opacity(0.9)))
                    .overlay(Capsule().stroke(isSelected ? Color.blue.opacity(0.6) : Color.black.opacity(0.08), lineWidth: 1))
                    .onTapGesture { onTapDay() }

                if entries.isEmpty {
                    EmptyDayPlaceholder(isToday: Calendar.current.isDateInToday(day))
                } else {
                    VStack(spacing: 8) {
                        ForEach(entries) { e in
                            EntryCard(entry: e,
                                      onToggleSet: { onToggleSet(e.id, $0) },
                                      onEditSet: { onEditSet(e.id, $0) })
                        }
                    }
                }
            }
        }
    }

    private struct EmptyDayPlaceholder: View {
        let isToday: Bool
        var body: some View {
            if isToday {
                VStack(spacing: 8) {
                    ForEach(todaySuggestions) { s in
                        WorkoutRowLine(name: s.exercise, muscle: s.muscle, detail: s.detailLine)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.92)))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
                    }
                }
            } else {
                Text("No workouts").font(.footnote).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            }
        }
    }

    private struct EntryCard: View {
        let entry: WorkoutEntry
        let onToggleSet: (UUID) -> Void
        let onEditSet: (WorkoutSet) -> Void

        var body: some View {
            VStack(spacing: 8) {
                WorkoutRowLine(name: entry.exercise, muscle: entry.muscle, detail: entry.detailLine)
                SetsList(sets: entry.setsDetail, onToggleSet: onToggleSet, onEditSet: onEditSet)
                    .padding(.horizontal, 10).padding(.bottom, 8)
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
        }
    }

    private struct SetsList: View {
        let sets: [WorkoutSet]
        let onToggleSet: (UUID) -> Void
        let onEditSet: (WorkoutSet) -> Void

        var body: some View {
            VStack(spacing: 6) {
                ForEach(sets) { set in
                    SetRow(set: set,
                           onToggle: { onToggleSet(set.id) },
                           onEdit: { onEditSet(set) })
                }
            }
        }
    }

    private struct SetRow: View {
        let set: WorkoutSet
        let onToggle: () -> Void
        let onEdit: () -> Void

        var body: some View {
            HStack(spacing: 10) {
                Button(action: onToggle) {
                    Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(set.isCompleted ? .green : .secondary)
                }.buttonStyle(.plain)

                Text("\(Int(set.weight)) lbs × \(set.reps)")
                    .font(.caption)
                    .foregroundColor(.primary)
                Spacer()
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(6)
                        .background(.ultraThinMaterial, in: Circle())
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.06), lineWidth: 1))
        }
    }
}

// MARK: - Reusable rows

private struct WorkoutRowLine: View {
    let name: String
    let muscle: MuscleGroup
    let detail: String
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: muscle.icon)
                .foregroundColor(muscle.tint)
                .padding(8)
                .background(muscle.tint.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary).lineLimit(1)
                Text(detail).font(.subheadline).foregroundColor(.secondary).lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

// MARK: - Planner Sheet

private struct WorkoutPlannerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDate: Date
    @State private var items: [PlannedItem] = []

    @State private var exercise = ""
    @State private var muscle: MuscleGroup = .chest
    @State private var weight = ""
    @State private var reps = ""
    @State private var sets = ""
    @State private var notes = ""

    let onSave: (Date, [PlannedItem]) -> Void
    private let preloadItems: [PlannedItem]

    init(initialDate: Date, preload: [PlannedItem] = [], onSave: @escaping (Date, [PlannedItem]) -> Void) {
        _selectedDate = State(initialValue: Calendar.current.startOfDay(for: initialDate))
        self.preloadItems = preload
        self.onSave = onSave
    }

    private var weekStart: Date { startOfWeek(for: selectedDate) }
    private var weekDays: [Date] { (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) } }
    private func shiftWeek(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .weekOfYear, value: delta, to: weekStart) { selectedDate = d }
    }
    private func startOfWeek(for date: Date) -> Date {
        var cal = Calendar.current; cal.firstWeekday = 1
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps) ?? Calendar.current.startOfDay(for: date)
    }

    private var header: some View {
        let endOfWeek = weekDays.last ?? weekStart
        return HStack {
            Button { shiftWeek(-1) } label: {
                Image(systemName: "chevron.left.circle.fill").font(.title2)
            }.buttonStyle(.plain)
            Text("\(md(weekStart)) – \(md(endOfWeek))").font(.headline)
            Button { shiftWeek(1) } label: {
                Image(systemName: "chevron.right.circle.fill").font(.title2)
            }.buttonStyle(.plain)
            Spacer()
        }
        .padding(.horizontal)
    }

    private var dayChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(weekDays, id: \.self) { day in
                    let isSel = Calendar.current.isDate(day, inSameDayAs: selectedDate)
                    Text(edd(day))
                        .font(.subheadline).bold()
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(isSel ? Color.blue.opacity(0.22) : Color.white.opacity(0.95)))
                        .overlay(Capsule().stroke(isSel ? Color.blue.opacity(0.6) : Color.black.opacity(0.08), lineWidth: 1))
                        .onTapGesture { selectedDate = day }
                }
            }
            .padding(.horizontal)
        }
    }

    private var existingList: some View {
        Group {
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(items) { it in
                        HStack {
                            Image(systemName: it.muscle.icon).foregroundColor(it.muscle.tint)
                            VStack(alignment: .leading) {
                                Text(it.exercise).fontWeight(.semibold)
                                Text("\(it.sets) sets • \(it.weight) lbs × \(it.reps) reps")
                                    .foregroundColor(.secondary).font(.subheadline)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private var addForm: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                TextField("Exercise", text: $exercise)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                Menu {
                    ForEach(MuscleGroup.allCases) { g in
                        Button(g.title) { muscle = g }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: muscle.icon)
                        Text(muscle.title).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.95)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))

            HStack(spacing: 10) {
                NumberField(placeholder: "Weight", text: $weight)
                NumberField(placeholder: "Reps", text: $reps)
                NumberField(placeholder: "Sets", text: $sets)
            }

            TextField("Notes (optional)", text: $notes)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))

            Button(action: addStaged) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Add to \(edd(selectedDate))").fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(canStage ? Color.blue : Color.blue.opacity(0.45))
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: .black.opacity(canStage ? 0.12 : 0.0), radius: 10, x: 0, y: 4)
            }
            .disabled(!canStage)
        }
        .padding(.horizontal)
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                header
                dayChips
                existingList
                addForm
            }
            .navigationTitle("Plan Workouts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(selectedDate, items)
                        dismiss()
                    }.disabled(items.isEmpty)
                }
            }
            .onAppear { if !preloadItems.isEmpty { items = preloadItems } }
        }
    }

    private var canStage: Bool {
        !exercise.trimmingCharacters(in: .whitespaces).isEmpty &&
        Double(weight) != nil && Int(reps) != nil && Int(sets) != nil
    }

    private func addStaged() {
        guard canStage else { return }
        items.append(PlannedItem(exercise: exercise, muscle: muscle, weight: weight, reps: reps, sets: sets, notes: notes))
        exercise = ""; weight = ""; reps = ""; sets = ""; notes = ""
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    private func md(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "MMM d"; return f.string(from: d) }
    private func edd(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "EEE d"; return f.string(from: d) }
}

// MARK: - Edit Set Sheet

private struct EditSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var weightStr: String
    @State private var repsStr: String
    let onSave: (Double, Int) -> Void

    init(set: WorkoutSet, onSave: @escaping (Double, Int) -> Void) {
        _weightStr = State(initialValue: String(Int(set.weight)))
        _repsStr = State(initialValue: String(set.reps))
        self.onSave = onSave
    }

    var body: some View {
        NavigationView {
            Form {
                TextField("Weight", text: $weightStr).keyboardType(.decimalPad)
                TextField("Reps", text: $repsStr).keyboardType(.numberPad)
            }
            .navigationTitle("Edit Set")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let w = Double(weightStr), let r = Int(repsStr) {
                            onSave(w, r); dismiss()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Number Field

private struct NumberField: View {
    let placeholder: String
    @Binding var text: String
    init(placeholder: String, text: Binding<String>) { self.placeholder = placeholder; self._text = text }

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(.decimalPad)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
            .onChange(of: text, initial: false) { _, new in
                let filtered = new.filter { "0123456789.".contains($0) }
                var dot = false, result = ""
                for ch in filtered {
                    if ch == "." {
                        if dot { continue }
                        dot = true
                    }
                    result.append(ch)
                }
                if result != text { text = result }
            }
    }
}

// MARK: - Full Week Calendar (Google Calendar style)

private struct CalendarEvent: Identifiable {
    let id: UUID
    let title: String
    let start: Date
    let end: Date
    let color: Color
    init(id: UUID = UUID(), title: String, start: Date, end: Date, color: Color) {
        self.id = id; self.title = title; self.start = start; self.end = end; self.color = color
    }
}

private struct WeekScheduleView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.dismiss) private var dismiss
    @Environment(\.timeZone) private var timeZone

    @Binding var isPresented: Bool
    var allEntries: [WorkoutEntry]
    var onAdd: () -> Void

    @State private var anchorDate: Date = Date()
    @State private var scrollToHour: Int? = nil

    private let startHour = 5
    private let endHour = 23
    private let hourHeight: CGFloat = 56
    private let columnSpacing: CGFloat = 2

    private var weekDates: [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: anchorDate)?.start ?? anchorDate
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func normalizedEntries() -> [WorkoutEntry] {
        // Ensure entries in current week have reasonable times (if all at midnight, distribute)
        var byDay: [Date: [WorkoutEntry]] = [:]
        for e in allEntries {
            let day = calendar.startOfDay(for: e.date)
            byDay[day, default: []].append(e)
        }
        var result: [WorkoutEntry] = []
        for (day, entries) in byDay {
            let midnightCount = entries.filter { calendar.component(.hour, from: $0.date) == 0 && calendar.component(.minute, from: $0.date) == 0 }.count
            if midnightCount == entries.count {
                // Distribute starting 8:30 AM increment 1h
                let sorted = entries.sorted { $0.exercise < $1.exercise }
                for (idx, e) in sorted.enumerated() {
                    if let newDate = calendar.date(bySettingHour: 8 + idx, minute: 30, second: 0, of: day) {
                        var copy = e
                        copy.date = newDate
                        result.append(copy)
                    } else {
                        result.append(e)
                    }
                }
            } else {
                result.append(contentsOf: entries)
            }
        }
        return result
    }

    private var events: [CalendarEvent] {
        let normalized = normalizedEntries()
        let weekSet = Set(weekDates.map { calendar.startOfDay(for: $0) })
        return normalized
            .filter { weekSet.contains(calendar.startOfDay(for: $0.date)) }
            .map { entry in
                let start = entry.date
                let end = calendar.date(byAdding: .minute, value: 60, to: start) ?? start.addingTimeInterval(3600)
                return CalendarEvent(title: entry.exercise, start: start, end: end, color: entry.muscle.tint)
            }
    }

    private func events(on day: Date) -> [CalendarEvent] {
        let startOfDay = calendar.startOfDay(for: day)
        return events.filter { calendar.isDate($0.start, inSameDayAs: startOfDay) }
    }

    private var weekRangeTitle: String {
        guard let first = weekDates.first, let last = weekDates.last else { return "" }
        let df1 = DateFormatter(); df1.dateFormat = "MMM d"
        let df2 = DateFormatter(); df2.dateFormat = "d"
        let year = calendar.component(.year, from: first)
        if calendar.component(.month, from: first) == calendar.component(.month, from: last) {
            return "\(df1.string(from: first)) – \(df2.string(from: last)) \(year)"
        } else {
            return "\(df1.string(from: first)) – \(df1.string(from: last)) \(year)"
        }
    }

    var body: some View {
        ZStack {
            AppTheme.gradient.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Divider().overlay(Color.white.opacity(0.25))

                timeline
            }
        }
        .onAppear {
            scrollToHour = calendar.component(.hour, from: Date())
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button("Today") { withAnimation { anchorDate = Date() } }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.15), in: Capsule())

            HStack(spacing: 0) {
                Button {
                    shiftWeek(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
                Button {
                    shiftWeek(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
            }
            .background(.ultraThinMaterial, in: Capsule())
            .font(.subheadline.weight(.semibold))

            Text(weekRangeTitle)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer()

            Button {
                onAdd()
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
            .padding(.trailing, 4)

            Button {
                isPresented = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.thinMaterial)
    }

    private var timeline: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    dayHeaderRow
                    ZStack(alignment: .topLeading) {
                        hourLines
                        dayColumnsLayer
                    }
                }
                .background(Color.black.opacity(0.15))
                .onChange(of: scrollToHour) { _, hour in
                    guard let hour else { return }
                    withAnimation {
                        proxy.scrollTo("hour-\(hour)", anchor: .top)
                    }
                }
            }
        }
    }

    private var dayHeaderRow: some View {
        HStack(spacing: columnSpacing) {
            Text("") // spacer for hour label column
                .frame(width: 50)
            ForEach(weekDates, id: \.self) { day in
                VStack {
                    let isToday = calendar.isDateInToday(day)
                    Text(weekdayFormatter.string(from: day).uppercased())
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.7))
                    Text(dayNumberFormatter.string(from: day))
                        .font(.system(size: 18, weight: .semibold))
                        .padding(6)
                        .background(
                            Circle()
                                .fill(isToday ? Color.white.opacity(0.25) : Color.clear)
                        )
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(Color.white.opacity(0.05))
    }

    private var hourLines: some View {
        VStack(spacing: 0) {
            ForEach(startHour...endHour, id: \.self) { hour in
                HStack(alignment: .top, spacing: 0) {
                    Text(hourLabel(hour))
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.6))
                        .frame(width: 50, alignment: .trailing)
                        .padding(.trailing, 4)
                        .padding(.top, -6)
                        .id("hour-\(hour)")
                    Rectangle()
                        .fill(Color.white.opacity(hour == startHour ? 0.35 : 0.12))
                        .frame(height: 1)
                        .overlay(
                            Rectangle()
                                .fill(Color.white.opacity(0.05))
                                .frame(height: hourHeight - 1)
                                .offset(y: 1),
                            alignment: .top
                        )
                }
                .frame(height: hourHeight)
            }
        }
    }

    private var dayColumnsLayer: some View {
        GeometryReader { geo in
            let totalWidth = geo.size.width
            let dayColumnWidth = (totalWidth - 50 - (columnSpacing * CGFloat(weekDates.count - 1))) / CGFloat(weekDates.count)
            HStack(spacing: columnSpacing) {
                Color.clear.frame(width: 50)
                ForEach(weekDates, id: \.self) { day in
                    ZStack {
                        // Vertical separator
                        Rectangle()
                            .fill(Color.white.opacity(0.06))
                            .frame(width: 1)
                            .offset(x: -dayColumnWidth/2)
                        // Events
                        ForEach(events(on: day)) { event in
                            EventBlock(event: event,
                                       startHour: startHour,
                                       endHour: endHour,
                                       hourHeight: hourHeight)
                        }
                    }
                    .frame(width: dayColumnWidth, alignment: .top)
                }
            }
        }
        .padding(.top, (hourHeight - 1) / 2) // align events
    }

    private func shiftWeek(_ delta: Int) {
        if let new = calendar.date(byAdding: .weekOfYear, value: delta, to: anchorDate) {
            anchorDate = new
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        let h = hour % 24
        if h == 0 { return "12 AM" }
        if h < 12 { return "\(h) AM" }
        if h == 12 { return "12 PM" }
        return "\(h - 12) PM"
    }

    private var weekdayFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }
    private var dayNumberFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }

    private struct EventBlock: View {
        let event: CalendarEvent
        let startHour: Int
        let endHour: Int
        let hourHeight: CGFloat

        var durationHours: CGFloat {
            max(0.5, CGFloat(event.end.timeIntervalSince(event.start)) / 3600)
        }
        var topOffset: CGFloat {
            let h = Calendar.current.component(.hour, from: event.start)
            let m = Calendar.current.component(.minute, from: event.start)
            let fractional = CGFloat(h - startHour) + CGFloat(m) / 60
            return fractional * hourHeight
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(.caption.bold())
                    .lineLimit(1)
                Text(timeFormatter.string(from: event.start))
                    .font(.caption2)
                    .opacity(0.8)
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(event.color.opacity(0.85))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.3), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: event.color.opacity(0.4), radius: 4, x: 0, y: 2)
            .frame(height: durationHours * hourHeight)
            .offset(y: topOffset)
            .padding(.horizontal, 2)
        }

        private var timeFormatter: DateFormatter {
            let f = DateFormatter()
            f.dateFormat = "h:mm a"
            return f
        }
    }
}

// MARK: - Shim views

struct WorkoutsView: View { var body: some View { WorkoutView() } }

struct PVPView: View {
    @State private var showAccount = false
    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                VStack(spacing: 16) {
                    Text("PVP").font(.largeTitle).foregroundColor(.white).padding(.bottom, 8)
                    Text("Match up with friends, compare macros, and climb the leaderboard.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal)
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 160)
                        .overlay(Text("Coming soon").foregroundColor(.white))
                }
                .padding()
            }
            .navigationTitle("PVP")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { AccountButton { showAccount = true } } }
            .sheet(isPresented: $showAccount) { AccountSheetView() }
        }
    }
}
