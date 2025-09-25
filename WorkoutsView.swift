import SwiftUI
import UIKit
import Combine
import UniformTypeIdentifiers

// =====================================
// MARK: - Config
// =====================================

private let defaultQuickAddStartHour = 9
private let workoutsPersistenceFilename = "workouts_v1.json"
private let workoutsAutosaveDebounce: TimeInterval = 0.35

// =====================================
// MARK: - Model
// =====================================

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
    var date: Date
    var exercise: String
    var muscle: MuscleGroup
    var setsDetail: [WorkoutSet]

    init(id: UUID = UUID(), date: Date, exercise: String, muscle: MuscleGroup, weight: Double, reps: Int, sets: Int) {
        self.id = id
        self.date = date
        self.exercise = exercise
        self.muscle = muscle
        self.setsDetail = (0..<max(sets, 0)).map { _ in WorkoutSet(weight: weight, reps: reps) }
    }

    var plannedSets: Int { setsDetail.count }
    var completedSets: Int { setsDetail.filter { $0.isCompleted }.count }
    var completedReps: Int { setsDetail.filter { $0.isCompleted }.reduce(0) { $0 + $1.reps } }
    var completedVolume: Double { setsDetail.filter { $0.isCompleted }.reduce(0) { $0 + $1.volume } }

    // Compact, one-line grammar for board cards, monospaced digits: “3 sets: 185 × 10”
    var compactDetailLine: String {
        guard let first = setsDetail.first else { return "0 sets" }
        let w = Int(first.weight.rounded())
        return "\(plannedSets) sets: \(w) × \(first.reps)"
    }

    var isCompleted: Bool { plannedSets > 0 && completedSets == plannedSets }
}

// =====================================
// MARK: - Editing Payloads
// =====================================

private struct EditingSet: Identifiable {
    let entryID: UUID
    var workoutSet: WorkoutSet
    var id: UUID { workoutSet.id }
}

private struct EditingWorkoutEntry: Identifiable {
    let entry: WorkoutEntry
    var id: UUID { entry.id }
}

// =====================================
// MARK: - Persistence
// =====================================

private struct PersistedWorkoutsEnvelope: Codable {
    let version: Int
    let savedAt: Date
    let entries: [WorkoutEntry]
}

@MainActor
final class WorkoutViewModel: ObservableObject {
    @Published private(set) var entries: [WorkoutEntry] = []
    private var cancellables = Set<AnyCancellable>()
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent(workoutsPersistenceFilename)
    }

    init() {
        loadFromDisk()
        $entries
            .dropFirst()
            .removeDuplicates()
            .debounce(for: .seconds(workoutsAutosaveDebounce), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.persistToDisk() }
            .store(in: &cancellables)
    }

    func add(_ e: WorkoutEntry) { entries.insert(e, at: 0) }
    func append(_ e: WorkoutEntry) { entries.append(e) }
    func remove(_ e: WorkoutEntry) { entries.removeAll { $0.id == e.id } }

    func toggleSet(entryID: UUID, setID: UUID) {
        guard let eIdx = entries.firstIndex(where: { $0.id == entryID }),
              let sIdx = entries[eIdx].setsDetail.firstIndex(where: { $0.id == setID }) else { return }
        entries[eIdx].setsDetail[sIdx].isCompleted.toggle()
        persistToDiskAsync()
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    func toggleEntryCompletion(entryID: UUID) {
        guard let idx = entries.firstIndex(where: { $0.id == entryID }) else { return }
        let all = entries[idx].setsDetail.allSatisfy { $0.isCompleted }
        for i in entries[idx].setsDetail.indices {
            entries[idx].setsDetail[i].isCompleted = !all
        }
        persistToDiskAsync()
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    func updateSet(entryID: UUID, setID: UUID, weight: Double, reps: Int) {
        guard let eIdx = entries.firstIndex(where: { $0.id == entryID }),
              let sIdx = entries[eIdx].setsDetail.firstIndex(where: { $0.id == setID }) else { return }
        entries[eIdx].setsDetail[sIdx].weight = weight
        entries[eIdx].setsDetail[sIdx].reps = reps
        persistToDiskAsync()
    }

    func updateEntry(entryID: UUID, exercise: String, muscle: MuscleGroup, weight: Double, reps: Int, sets: Int) {
        guard let idx = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries[idx].exercise = exercise
        entries[idx].muscle = muscle
        var newSets: [WorkoutSet] = []
        for _ in 0..<max(sets,0) { newSets.append(WorkoutSet(weight: weight, reps: reps)) }
        entries[idx].setsDetail = newSets
        persistToDiskAsync()
    }

    func updateEntrySets(entryID: UUID, exercise: String, muscle: MuscleGroup, sets: [WorkoutSet]) {
        guard let idx = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries[idx].exercise = exercise
        entries[idx].muscle = muscle
        entries[idx].setsDetail = sets
        persistToDiskAsync()
    }

    // Drag-and-drop reschedule: move an entry to a new day; slot into the next available hour for that day
    func moveEntry(_ id: UUID, to day: Date) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        let cal = Calendar.current
        let base = cal.startOfDay(for: day)
        let existing = entries.filter { cal.isDate($0.date, inSameDayAs: day) }
        let hour = defaultQuickAddStartHour + existing.count
        let newDate = cal.date(bySettingHour: hour, minute: 0, second: 0, of: base) ?? base
        entries[idx].date = newDate
        persistToDiskAsync()
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    private func persistToDisk() {
        let envelope = PersistedWorkoutsEnvelope(version: 2, savedAt: Date(), entries: entries)
        do {
            let data = try JSONEncoder().encode(envelope)
            try data.write(to: fileURL, options: [.atomic])
        } catch { print("Save error:", error) }
    }
    private func persistToDiskAsync() {
        let snapshot = entries; let url = fileURL
        DispatchQueue.global(qos: .utility).async {
            let envelope = PersistedWorkoutsEnvelope(version: 2, savedAt: Date(), entries: snapshot)
            do {
                let data = try JSONEncoder().encode(envelope)
                try data.write(to: url, options: [.atomic])
            } catch { print("Async save error:", error) }
        }
    }
    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let envelope = try JSONDecoder().decode(PersistedWorkoutsEnvelope.self, from: data)
            entries = envelope.entries
        } catch { print("Load error:", error) }
    }

    func entry(by id: UUID) -> WorkoutEntry? { entries.first { $0.id == id } }
}

// =====================================
// MARK: - Suggested Samples
// =====================================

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
    .init(exercise: "Back Squat", muscle: .legs, weight: 225, reps: 10, sets: 3),
    .init(exercise: "Barbell Row", muscle: .back, weight: 135, reps: 10, sets: 3),
    .init(exercise: "Bench Press", muscle: .chest, weight: 185, reps: 10, sets: 3),
    .init(exercise: "Cable Crunch", muscle: .core, weight: 70, reps: 15, sets: 3),
    .init(exercise: "Dumbbell Curl", muscle: .arms, weight: 35, reps: 10, sets: 3),
    .init(exercise: "Overhead Press", muscle: .shoulders, weight: 95, reps: 10, sets: 3)
]

// =====================================
// MARK: - Planner item
// =====================================

struct PlannedItem: Identifiable, Equatable {
    let id = UUID()
    var exercise: String
    var muscle: MuscleGroup
    var weight: String
    var reps: String
    var sets: String
    var notes: String
}

// =====================================
// MARK: - Main Screen
// =====================================

struct WorkoutView: View {
    @StateObject private var viewModel = WorkoutViewModel()
    @State private var showAccount = false
    @State private var showPlanner = false
    @State private var showWeekCalendar = false
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())
    @State private var editingSet: EditingSet?
    @State private var editingWorkoutEntry: EditingWorkoutEntry?

    private let caloriesFromVolumeFactor: Double = 0.002
    private let caloriesGoal: Int? = nil

    private var dayEntries: [WorkoutEntry] {
        viewModel.entries.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDay) }
    }
    private var plannedSetsTotal: Int { dayEntries.reduce(0) { $0 + $1.plannedSets } }
    private var completedSetsTotal: Int { dayEntries.reduce(0) { $0 + $1.completedSets } }
    private var completedRepsTotal: Int { dayEntries.reduce(0) { $0 + $1.completedReps } }
    private var completedVolume: Double { dayEntries.reduce(0) { $0 + $1.completedVolume } }
    private var caloriesBurned: Int { Int((completedVolume * caloriesFromVolumeFactor).rounded()) }
    private var completionPct: Double {
        guard plannedSetsTotal > 0 else { return 0 }
        return min(1, Double(completedSetsTotal) / Double(plannedSetsTotal))
    }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        WorkoutTodaySummaryCard(
                            isToday: isToday,
                            calories: caloriesBurned,
                            caloriesGoal: caloriesGoal,
                            percentComplete: completionPct,
                            sets: completedSetsTotal,
                            reps: completedRepsTotal,
                            plannedSets: plannedSetsTotal
                        )
                        .padding(.horizontal, 10)
                        .padding(.top, 10)

                        CenteredDateHeader(
                            selectedDay: selectedDay,
                            onPrev: { shiftDay(-1) },
                            onNext: { shiftDay(1) },
                            onToday: { selectedDay = Calendar.current.startOfDay(for: Date()) }
                        )
                        .padding(.horizontal, 10)

                        TodayWorkoutsCard(
                            isToday: isToday,
                            entries: dayEntries,
                            onToggleWorkout: { viewModel.toggleEntryCompletion(entryID: $0) },
                            onEditWorkout: { entry in editingWorkoutEntry = EditingWorkoutEntry(entry: entry) },
                            onToggleSet: { entryID, setID in viewModel.toggleSet(entryID: entryID, setID: setID) },
                            onEditSet: { entryID, set in editingSet = EditingSet(entryID: entryID, workoutSet: set) }
                        )
                        .padding(.horizontal, 10)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("Workouts")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showWeekCalendar = true } label: {
                        Image(systemName: "calendar").font(.title2)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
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
                        for (idx, item) in items.enumerated() {
                            let start = Calendar.current.date(bySettingHour: 8 + idx, minute: 30, second: 0, of: base) ?? base
                            let newEntry = WorkoutEntry(
                                date: start,
                                exercise: item.exercise,
                                muscle: item.muscle,
                                weight: Double(item.weight) ?? 0,
                                reps: Int(item.reps) ?? 0,
                                sets: Int(item.sets) ?? 0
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
                    set: payload.workoutSet,
                    onSave: { newWeight, newReps in
                        viewModel.updateSet(entryID: payload.entryID,
                                            setID: payload.workoutSet.id,
                                            weight: newWeight,
                                            reps: newReps)
                    }
                )
            }
            .sheet(item: $editingWorkoutEntry) { payload in
                if let liveEntry = viewModel.entry(by: payload.entry.id) {
                    EditWorkoutSetsSheet(
                        entry: liveEntry,
                        onSave: { exercise, muscle, updatedSets in
                            viewModel.updateEntrySets(entryID: liveEntry.id,
                                                       exercise: exercise,
                                                       muscle: muscle,
                                                       sets: updatedSets)
                        }
                    )
                } else {
                    Text("Entry not found").padding()
                }
            }
            .fullScreenCover(isPresented: $showWeekCalendar) {
                WeekBoardCalendarView(isPresented: $showWeekCalendar)
                    .environmentObject(viewModel)
            }
        }
    }

    private func shiftDay(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: delta, to: selectedDay) {
            selectedDay = Calendar.current.startOfDay(for: d)
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    private func entriesForDay(_ date: Date) -> [PlannedItem] {
        let dayStart = Calendar.current.startOfDay(for: date)
        return viewModel.entries
            .filter { Calendar.current.isDate($0.date, inSameDayAs: dayStart) }
            .map {
                PlannedItem(exercise: $0.exercise,
                            muscle: $0.muscle,
                            weight: $0.setsDetail.first.map { String(Int($0.weight)) } ?? "0",
                            reps: $0.setsDetail.first.map { String($0.reps) } ?? "0",
                            sets: String($0.setsDetail.count),
                            notes: "")
            }
    }
}

// =====================================
// MARK: - Centered Date Header
// =====================================

private struct CenteredDateHeader: View {
    let selectedDay: Date
    let onPrev: () -> Void
    let onNext: () -> Void
    let onToday: () -> Void

    private static let df: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "EEEE, MMM d"; return f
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
                    .multilineTextAlignment(.center)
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

// =====================================
// MARK: - Today's Workouts Card
// =====================================

private struct TodayWorkoutsCard: View {
    let isToday: Bool
    let entries: [WorkoutEntry]
    let onToggleWorkout: (UUID) -> Void
    let onEditWorkout: (WorkoutEntry) -> Void
    let onToggleSet: (UUID, UUID) -> Void
    let onEditSet: (UUID, WorkoutSet) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Today's Workouts").font(.headline)
            if entries.isEmpty {
                if isToday {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No workouts yet – suggestions:")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        ForEach(todaySuggestions) { s in
                            HStack(spacing: 10) {
                                Image(systemName: s.muscle.icon)
                                    .foregroundColor(s.muscle.tint)
                                    .padding(8)
                                    .background(s.muscle.tint.opacity(0.14), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.exercise).font(.callout).fontWeight(.semibold)
                                    Text(s.detailLine).font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }
                } else {
                    Text("No workouts for this day.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        WorkoutRow(
                            entry: entry,
                            onToggleWorkout: { onToggleWorkout(entry.id) },
                            onEditWorkout: { onEditWorkout(entry) },
                            onToggleSet: { setID in onToggleSet(entry.id, setID) },
                            onTapSetForEdit: { set in onEditSet(entry.id, set) }
                        )
                        if entry.id != entries.last?.id {
                            Divider()
                                .background(Color.black.opacity(0.18))
                                .padding(.top, 10)
                                .padding(.bottom, 14)
                                .padding(.leading, 56)
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.black.opacity(0.06), lineWidth: 1))
    }

    private struct WorkoutRow: View {
        let entry: WorkoutEntry
        let onToggleWorkout: () -> Void
        let onEditWorkout: () -> Void
        let onToggleSet: (UUID) -> Void
        let onTapSetForEdit: (WorkoutSet) -> Void
        @State private var expanded = false

        var body: some View {
            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: entry.muscle.icon)
                        .foregroundColor(entry.muscle.tint)
                        .padding(8)
                        .background(entry.muscle.tint.opacity(0.15), in: Circle())

                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.exercise)
                            .font(.system(size: 16, weight: .semibold))
                            .lineLimit(2)
                        Text(entry.compactDetailLine)
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Text("\(entry.completedSets)/\(entry.plannedSets) sets")
                            .font(.caption2)
                            .foregroundColor(entry.isCompleted ? .green : .secondary)
                    }

                    Button { withAnimation { expanded.toggle() } } label: {
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(6)
                            .background(Color.white.opacity(0.35), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(action: onEditWorkout) {
                        Image(systemName: "pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .padding(8)
                            .background(Color.white.opacity(0.35), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    Button(action: onToggleWorkout) {
                        Image(systemName: entry.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(entry.isCompleted ? .green : .secondary)
                    }
                    .buttonStyle(.plain)
                }

                if expanded {
                    VStack(spacing: 8) {
                        ForEach(entry.setsDetail) { set in
                            SetRow(set: set,
                                   onToggle: { onToggleSet(set.id) },
                                   onTapForEdit: { onTapSetForEdit(set) })
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }

        private struct SetRow: View {
            let set: WorkoutSet
            let onToggle: () -> Void
            let onTapForEdit: () -> Void
            var body: some View {
                HStack(spacing: 12) {
                    Text("\(Int(set.weight)) lbs × \(set.reps)")
                        .font(.caption)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .onLongPressGesture(perform: onTapForEdit)
                    Spacer()
                    Button(action: onToggle) {
                        Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(set.isCompleted ? .green : .secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))
            }
        }
    }
}

// =====================================
// MARK: - Summary Card
// =====================================

private struct WorkoutTodaySummaryCard: View {
    let isToday: Bool
    let calories: Int
    let caloriesGoal: Int?
    let percentComplete: Double
    let sets: Int
    let reps: Int
    let plannedSets: Int

    private var setsProgress: Double { plannedSets == 0 ? 0 : min(1, Double(sets)/Double(plannedSets)) }
    private var repsProgress: Double { setsProgress * 0.9 }
    private var caloriesProgress: Double {
        if let goal = caloriesGoal, goal > 0 { return min(1, Double(calories)/Double(goal)) }
        return calories == 0 ? 0 : 0.4
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                LargeRing(progress: percentComplete)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isToday ? "Today" : "Selected Day")
                        .font(.headline).foregroundColor(.black)
                    if let goal = caloriesGoal {
                        Text("Calories: \(calories) / \(goal)")
                            .font(.subheadline).foregroundColor(.black.opacity(0.6))
                    } else {
                        Text("Calories: \(calories)")
                            .font(.subheadline).foregroundColor(.black.opacity(0.6))
                    }
                }
                Spacer()
            }
            HStack {
                StatCluster(title: "Sets", value: sets, progress: setsProgress, color: .red)
                Spacer()
                StatCluster(title: "Reps", value: reps, progress: repsProgress, color: .blue)
                Spacer()
                StatCluster(title: "kcal", value: calories, progress: caloriesProgress, color: .purple)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 4)
    }

    private struct StatCluster: View {
        let title: String; let value: Int; let progress: Double; let color: Color
        var body: some View {
            HStack(spacing: 6) {
                SmallRing(progress: progress, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.caption).foregroundColor(.black.opacity(0.7))
                    Text("\(value)").font(.title3).fontWeight(.bold).foregroundColor(.black)
                }
            }
        }
    }
    private struct LargeRing: View {
        let progress: Double; var lineWidth: CGFloat = 8
        var body: some View {
            ZStack {
                Circle().stroke(Color.white.opacity(0.25), lineWidth: lineWidth)
                Circle().trim(from: 0, to: progress)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(progress * 100))%").font(.footnote).bold().foregroundColor(.white)
            }
            .frame(width: 52, height: 52)
            .padding(4)
            .background(.ultraThinMaterial, in: Circle())
        }
    }
    private struct SmallRing: View {
        let progress: Double; let color: Color
        var body: some View {
            ZStack {
                Circle().stroke(color.opacity(0.25), lineWidth: 6)
                Circle().trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 34, height: 34)
        }
    }
}

// =====================================
// MARK: - Individual Set Edit Sheet
// =====================================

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
                        if let w = Double(weightStr), let r = Int(repsStr) { onSave(w, r); dismiss() }
                    }
                }
            }
        }
    }
}

// =====================================
// MARK: - Workout Sets Editor
// =====================================

private struct EditWorkoutSetsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: WorkoutEntry
    let onSave: (String, MuscleGroup, [WorkoutSet]) -> Void
    @State private var exercise: String
    @State private var muscle: MuscleGroup
    @State private var editableSets: [EditableSet]

    init(entry: WorkoutEntry, onSave: @escaping (String, MuscleGroup, [WorkoutSet]) -> Void) {
        self.entry = entry
        self.onSave = onSave
        _exercise = State(initialValue: entry.exercise)
        _muscle = State(initialValue: entry.muscle)
        _editableSets = State(initialValue: entry.setsDetail.enumerated().map { idx, set in
            EditableSet(originalID: set.id,
                        label: "Set \(idx+1)",
                        weight: String(format: "%.0f", set.weight),
                        reps: String(set.reps),
                        completed: set.isCompleted)
        })
    }
    private struct EditableSet: Identifiable, Equatable {
        let id = UUID()
        let originalID: UUID
        var label: String
        var weight: String
        var reps: String
        var completed: Bool
    }
    private var canSave: Bool {
        !exercise.trimmingCharacters(in: .whitespaces).isEmpty &&
        editableSets.allSatisfy { Double($0.weight) != nil && Int($0.reps) != nil }
    }
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Workout")) {
                    TextField("Exercise", text: $exercise)
                    Picker("Muscle", selection: $muscle) {
                        ForEach(MuscleGroup.allCases) { g in Text(g.title).tag(g) }
                    }
                }
                Section(header: Text("Sets")) {
                    ForEach($editableSets) { $set in
                        HStack {
                            Text(set.label).frame(width: 58, alignment: .leading)
                            TextField("Weight", text: $set.weight)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 70)
                            Text("lbs").foregroundColor(.secondary)
                            Text("×").foregroundColor(.secondary)
                            TextField("Reps", text: $set.reps)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 50)
                            Spacer()
                            Button { set.completed.toggle() } label: {
                                Image(systemName: set.completed ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(set.completed ? .green : .secondary)
                            }.buttonStyle(.plain)
                        }
                    }
                    .onDelete(perform: deleteSets)

                    Button {
                        addSet()
                    } label: { Label("Add Set", systemImage: "plus.circle.fill") }
                }
            }
            .navigationTitle("Edit Workout")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard canSave else { return }
                        let mapped = editableSets.map {
                            WorkoutSet(id: $0.originalID,
                                       weight: Double($0.weight) ?? 0,
                                       reps: Int($0.reps) ?? 0,
                                       isCompleted: $0.completed)
                        }
                        onSave(exercise, muscle, mapped)
                        dismiss()
                    }.disabled(!canSave)
                }
            }
        }
    }
    private func addSet() {
        let nextNumber = editableSets.count + 1
        let last = editableSets.last
        editableSets.append(
            EditableSet(originalID: UUID(),
                        label: "Set \(nextNumber)",
                        weight: last?.weight ?? "0",
                        reps: last?.reps ?? "0",
                        completed: false)
        )
    }
    private func deleteSets(at offsets: IndexSet) {
        editableSets.remove(atOffsets: offsets)
        for (idx, _) in editableSets.enumerated() {
            editableSets[idx].label = "Set \(idx+1)"
        }
    }
}

// =====================================
// MARK: - Week Board Calendar View (refactored + edits + UI tweaks)
// =====================================

private struct WeekBoardCalendarView: View {
    @EnvironmentObject var viewModel: WorkoutViewModel
    @Binding var isPresented: Bool

    @State private var anchorDate: Date = Date()
    @State private var showQuickAdd = false
    @State private var quickAddTargetDay: Date = Date()
    @State private var editingEntry: WorkoutEntry?

    // Layout
    private let dayLabelWidth: CGFloat = 72
    private let rowSpacing: CGFloat = 10
    private let cardWidth: CGFloat = 160
    private let cardHeight: CGFloat = 86
    private let horizontalCardSpacing: CGFloat = 10
    private let verticalPadding: CGFloat = 10
    private let horizontalPadding: CGFloat = 14

    private var calendar: Calendar { Calendar.current }
    private var weekStart: Date {
        calendar.dateInterval(of: .weekOfYear, for: anchorDate)?.start ?? calendar.startOfDay(for: anchorDate)
    }
    private var weekDays: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }
    private var weekRangeTitle: String {
        guard let first = weekDays.first, let last = weekDays.last else { return "" }
        let fmt = DateFormatter(); fmt.dateFormat = "MMM d"
        let y = calendar.component(.year, from: first)
        if calendar.component(.month, from: first) == calendar.component(.month, from: last) {
            let endDayFmt = DateFormatter(); endDayFmt.dateFormat = "d"
            return "\(fmt.string(from: first)) – \(endDayFmt.string(from: last)) \(y)"
        } else {
            return "\(fmt.string(from: first)) – \(fmt.string(from: last)) \(y)"
        }
    }

    private func entries(for day: Date) -> [WorkoutEntry] {
        viewModel.entries
            .filter { calendar.isDate($0.date, inSameDayAs: day) }
            .sorted { $0.date < $1.date }
    }

    private func shiftWeek(_ delta: Int) {
        if let new = calendar.date(byAdding: .weekOfYear, value: delta, to: anchorDate) {
            anchorDate = new
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: rowSpacing) {
                        ForEach(weekDays, id: \.self) { day in
                            let es = entries(for: day)
                            let counts = completionCounts(for: day, entries: es)
                            let completion = counts.planned == 0 ? 0 : min(1, Double(counts.done) / Double(counts.planned))
                            let isPast = calendar.startOfDay(for: day) < calendar.startOfDay(for: Date())
                            let isOverdue = isPast && counts.planned > counts.done
                            DayRowView(
                                day: day,
                                isToday: calendar.isDateInToday(day),
                                isWeekend: calendar.isDateInWeekend(day),
                                completion: completion,
                                isOverdue: isOverdue,
                                hasPR: dayHasPR(day, dayEntries: es),
                                entries: es,
                                cardWidth: cardWidth,
                                cardHeight: cardHeight,
                                horizontalCardSpacing: horizontalCardSpacing,
                                onQuickAdd: {
                                    quickAddTargetDay = day
                                    showQuickAdd = true
                                },
                                onMoveHere: { movedID in
                                    viewModel.moveEntry(movedID, to: day)
                                },
                                onEditEntry: { entry in
                                    editingEntry = entry
                                }
                            )
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                    .padding(.vertical, verticalPadding)
                    .padding(.bottom, 20)
                }
            }
            .navigationTitle("Week Board")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack(spacing: 0) {
                        Button { shiftWeek(-1) } label: { Image(systemName: "chevron.left") }
                        Button { shiftWeek(1) } label: { Image(systemName: "chevron.right") }
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(weekRangeTitle)
                        .font(.headline)
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 12) {
                        Button { anchorDate = Date() } label: {
                            Text("Today").font(.caption.weight(.semibold))
                        }
                        Button {
                            quickAddTargetDay = Date()
                            showQuickAdd = true
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                        Button { isPresented = false } label: {
                            Image(systemName: "xmark.circle.fill").font(.title2)
                        }
                    }
                }
            }
            .sheet(isPresented: $showQuickAdd) {
                QuickAddWorkoutSheet(
                    weekDays: weekDays,
                    selectedDay: quickAddTargetDay
                ) { day, exercise, muscle, weight, reps, sets in
                    let baseDay = calendar.startOfDay(for: day)
                    let existing = entries(for: baseDay).count
                    let start = calendar.date(bySettingHour: defaultQuickAddStartHour + existing,
                                              minute: 0, second: 0, of: baseDay) ?? baseDay
                    let entry = WorkoutEntry(date: start,
                                             exercise: exercise,
                                             muscle: muscle,
                                             weight: weight,
                                             reps: reps,
                                             sets: sets)
                    viewModel.append(entry)
                }
            }
            .sheet(item: $editingEntry) { payload in
                if let liveEntry = viewModel.entry(by: payload.id) {
                    EditWorkoutSetsSheet(
                        entry: liveEntry,
                        onSave: { exercise, muscle, updatedSets in
                            viewModel.updateEntrySets(entryID: liveEntry.id,
                                                       exercise: exercise,
                                                       muscle: muscle,
                                                       sets: updatedSets)
                        }
                    )
                } else {
                    Text("Entry not found").padding()
                }
            }
        }
    }

    // MARK: Small helpers

    private func completionCounts(for day: Date, entries: [WorkoutEntry]) -> (planned: Int, done: Int) {
        let planned = entries.reduce(0) { $0 + $1.plannedSets }
        let done = entries.reduce(0) { $0 + $1.completedSets }
        return (planned, done)
    }

    // PR star: if any completed set volume on this day exceeds historical max for that exercise (before this day)
    private func dayHasPR(_ day: Date, dayEntries: [WorkoutEntry]) -> Bool {
        guard !dayEntries.isEmpty else { return false }
        let startOfDay = calendar.startOfDay(for: day)

        // Build prior max map up to day-1 00:00 (exclusive of this day)
        var priorMax: [String: Double] = [:]
        for e in viewModel.entries where e.date < startOfDay {
            let maxVol = e.setsDetail.reduce(0) { max($0, $1.volume) }
            priorMax[e.exercise] = max(priorMax[e.exercise] ?? 0, maxVol)
        }
        // Compare today's completed sets to prior max
        for e in dayEntries {
            let maxToday = e.setsDetail.filter { $0.isCompleted }.reduce(0) { max($0, $1.volume) }
            if maxToday > (priorMax[e.exercise] ?? 0), maxToday > 0 {
                return true
            }
        }
        return false
    }

    // MARK: Day Row (extracted)

    private struct DayRowView: View {
        let day: Date
        let isToday: Bool
        let isWeekend: Bool
        let completion: Double
        let isOverdue: Bool
        let hasPR: Bool
        let entries: [WorkoutEntry]
        let cardWidth: CGFloat
        let cardHeight: CGFloat
        let horizontalCardSpacing: CGFloat
        let onQuickAdd: () -> Void
        let onMoveHere: (UUID) -> Void
        let onEditEntry: (WorkoutEntry) -> Void

        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                DayBadge(date: day,
                         isToday: isToday,
                         isWeekend: isWeekend,
                         completion: completion,
                         showOverdueDot: isOverdue,
                         showPRStar: hasPR)

                if entries.isEmpty {
                    EmptyLane(isWeekend: isWeekend, onQuickAdd: onQuickAdd)
                        .frame(height: cardHeight)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: horizontalCardSpacing) {
                            ForEach(entries) { entry in
                                BoardCard(entry: entry,
                                          width: cardWidth,
                                          height: cardHeight,
                                          onEdit: { onEditEntry(entry) })
                                    .onDrag { NSItemProvider(object: entry.id.uuidString as NSString) }
                            }
                            AddCard(onTap: onQuickAdd)
                                .frame(width: cardWidth * 0.55, height: cardHeight)
                        }
                    }
                    .frame(height: cardHeight)
                }
            }
            .onDrop(of: [UTType.text], isTargeted: .constant(false)) { providers in
                guard let provider = providers.first else { return false }
                provider.loadItem(forTypeIdentifier: UTType.text.identifier, options: nil) { item, _ in
                    var str: String?
                    if let data = item as? Data { str = String(data: data, encoding: .utf8) }
                    else if let s = item as? String { str = s }
                    if let s = str, let uuid = UUID(uuidString: s) {
                        DispatchQueue.main.async { onMoveHere(uuid) }
                    }
                }
                return true
            }
        }
    }

    // MARK: - Pieces used inside the Day Row

    private struct EmptyLane: View {
        let isWeekend: Bool
        let onQuickAdd: () -> Void
        var body: some View {
            HStack {
                Text(isWeekend ? "Rest day" : "No workouts")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.75))
                Spacer()
                Image(systemName: "plus.circle")
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.08)))
            .contentShape(Rectangle())
            .onTapGesture(perform: onQuickAdd)
            .contextMenu {
                Button("Plan Workout", action: onQuickAdd)
            }
        }
    }

    private struct AddCard: View {
        let onTap: () -> Void
        var body: some View {
            Button(action: onTap) {
                VStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                    Text("Add")
                        .font(.caption.bold())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundColor(.white.opacity(0.9))
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.white.opacity(0.3),
                                      style: StrokeStyle(lineWidth: 1, dash: [5,4]))
                )
            }
            .buttonStyle(.plain)
        }
    }

    private struct BoardCard: View {
        let entry: WorkoutEntry
        let width: CGFloat
        let height: CGFloat
        var onEdit: () -> Void

        var body: some View {
            let completedPct = entry.plannedSets == 0 ? 0 :
            Double(entry.completedSets) / Double(entry.plannedSets)
            return VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: entry.muscle.icon)
                        .font(.caption)
                        .foregroundColor(entry.muscle.tint)
                    Text(entry.exercise)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Spacer()
                    // Edit button on card
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.caption.weight(.bold))
                            .padding(6)
                            .background(Color.white.opacity(0.25), in: Circle())
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                }
                Text(entry.compactDetailLine)
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                // Progress bar (no percent label)
                ProgressView(value: completedPct)
                    .progressViewStyle(.linear)
                    .tint(entry.isCompleted ? .green : entry.muscle.tint)
            }
            .padding(10)
            .frame(width: width, height: height, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(entry.muscle.tint.opacity(0.30))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(entry.muscle.tint.opacity(0.85), lineWidth: 1)
            )
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(entry.muscle.tint)
                    .frame(width: 4)
            }
            .shadow(color: entry.muscle.tint.opacity(0.4), radius: 3, x: 0, y: 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(entry.exercise). \(entry.completedSets) of \(entry.plannedSets) sets completed.")
            .accessibilityHint("Drag to another day to reschedule. Tap pencil to edit.")
        }
    }

    // MARK: - Day Badge (completion ring, day label in red, overdue/PR indicators)

    private struct DayBadge: View {
        let date: Date
        let isToday: Bool
        let isWeekend: Bool
        let completion: Double // 0...1
        let showOverdueDot: Bool
        let showPRStar: Bool

        private static let shortWeekdayFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE"; return f }()
        private static let dayNumberFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "d"; return f }()

        var body: some View {
            VStack(spacing: 6) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.22), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: completion)
                        .stroke(isToday ? Color.red : Color.white,
                                style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(Self.dayNumberFormatter.string(from: date))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                .frame(width: 48, height: 48)
                .overlay(alignment: .topLeading) {
                    if showPRStar {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.yellow)
                            .padding(4)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if showOverdueDot {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 1))
                            .padding(4)
                    }
                }

                // Day abbreviation in a red rounded rectangle
                Text(Self.shortWeekdayFormatter.string(from: date).uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6).fill(isToday ? Color.red : Color.white.opacity(0.22))
                    )

                // Removed workout count chip by request (no additional label here)
                Spacer(minLength: 0).frame(height: 8)
            }
            .frame(width: 64)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
        }

        private var accessibilityText: String {
            let df = DateFormatter(); df.dateStyle = .full
            let dayText = df.string(from: date)
            let pct = Int((completion * 100).rounded())
            let overdueText = showOverdueDot ? ", Overdue sets" : ""
            let prText = showPRStar ? ", Personal record" : ""
            return "\(dayText). \(pct) percent complete\(overdueText)\(prText)."
        }
    }
}

// =====================================
// MARK: - Quick Add Sheet
// =====================================

private struct QuickAddWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    let weekDays: [Date]
    @State var selectedDay: Date
    @State private var exercise = ""
    @State private var muscle: MuscleGroup = .chest
    @State private var weight = ""
    @State private var reps = ""
    @State private var sets = ""
    let onAdd: (Date, String, MuscleGroup, Double, Int, Int) -> Void

    private var canSave: Bool {
        !exercise.trimmingCharacters(in: .whitespaces).isEmpty &&
        Double(weight) != nil && Int(reps) != nil && Int(sets) != nil
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Day")) {
                    Picker("Select Day", selection: $selectedDay) {
                        ForEach(weekDays, id: \.self) { d in Text(dayFormatter.string(from: d)).tag(d) }
                    }
                }
                Section(header: Text("Workout")) {
                    TextField("Exercise", text: $exercise)
                    Picker("Muscle", selection: $muscle) {
                        ForEach(MuscleGroup.allCases) { g in Text(g.title).tag(g) }
                    }
                    TextField("Weight (lbs)", text: $weight).keyboardType(.decimalPad)
                    TextField("Reps", text: $reps).keyboardType(.numberPad)
                    TextField("Sets", text: $sets).keyboardType(.numberPad)
                }
            }
            .navigationTitle("Add Workout")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let w = Double(weight), let r = Int(reps), let s = Int(sets) else { return }
                        onAdd(selectedDay, exercise, muscle, w, r, s)
                        dismiss()
                    }.disabled(!canSave)
                }
            }
        }
    }
    private var dayFormatter: DateFormatter { let f = DateFormatter(); f.dateFormat = "EEE MMM d"; return f }
}

// =====================================
// MARK: - Planner Sheet
// =====================================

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
    private func startOfWeek(for date: Date) -> Date {
        var cal = Calendar.current; cal.firstWeekday = 1
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps) ?? date
    }
    private func shiftWeek(_ delta: Int) {
        if let d = Calendar.current.date(byAdding: .weekOfYear, value: delta, to: weekStart) { selectedDate = d }
    }
    private var canStage: Bool {
        !exercise.trimmingCharacters(in: .whitespaces).isEmpty &&
        Double(weight) != nil && Int(reps) != nil && Int(sets) != nil
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                header
                dayChips
                if !items.isEmpty { existingList }
                form
            }
            .navigationTitle("Plan Workouts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(selectedDate, items); dismiss() }
                        .disabled(items.isEmpty)
                }
            }
            .onAppear { if !preloadItems.isEmpty { items = preloadItems } }
        }
    }

    private var header: some View {
        let end = weekDays.last ?? weekStart
        return HStack {
            Button { shiftWeek(-1) } label: { Image(systemName: "chevron.left.circle.fill").font(.title2) }
            Text("\(md(weekStart)) – \(md(end))").font(.headline)
            Button { shiftWeek(1) } label: { Image(systemName: "chevron.right.circle.fill").font(.title2) }
            Spacer()
        }
        .padding(.horizontal)
    }

    private var dayChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(weekDays, id: \.self) { d in
                    let sel = Calendar.current.isDate(d, inSameDayAs: selectedDate)
                    Text(edd(d))
                        .font(.subheadline.bold())
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(sel ? Color.blue.opacity(0.22) : Color.white.opacity(0.95)))
                        .overlay(Capsule().stroke(sel ? Color.blue.opacity(0.6) : Color.black.opacity(0.08), lineWidth: 1))
                        .onTapGesture { selectedDate = d }
                }
            }
            .padding(.horizontal)
        }
    }

    private var existingList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items) { it in
                HStack {
                    Image(systemName: it.muscle.icon).foregroundColor(it.muscle.tint)
                    VStack(alignment: .leading) {
                        Text(it.exercise).fontWeight(.semibold)
                        Text("\(it.sets) sets • \(it.weight) lbs × \(it.reps) reps")
                            .font(.subheadline).foregroundColor(.secondary)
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

    private var form: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                TextField("Exercise", text: $exercise)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                Menu {
                    ForEach(MuscleGroup.allCases) { g in Button(g.title) { muscle = g } }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: muscle.icon)
                        Text(muscle.title)
                        Image(systemName: "chevron.down").font(.caption)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.95)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.95)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.06), lineWidth: 1))

            HStack(spacing: 10) {
                NumberField(placeholder: "Weight", text: $weight)
                NumberField(placeholder: "Reps", text: $reps)
                NumberField(placeholder: "Sets", text: $sets)
            }

            TextField("Notes (optional)", text: $notes)
                .padding(.horizontal, 12).padding(.vertical, 10)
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
                .shadow(color: .black.opacity(canStage ? 0.12 : 0), radius: 10, x: 0, y: 4)
            }
            .disabled(!canStage)
            .padding(.horizontal)
        }
    }

    private func addStaged() {
        guard canStage,
              let _ = Double(weight),
              let _ = Int(reps),
              let _ = Int(sets) else { return }
        items.append(PlannedItem(exercise: exercise,
                                 muscle: muscle,
                                 weight: weight,
                                 reps: reps,
                                 sets: sets,
                                 notes: notes))
        exercise = ""; weight = ""; reps = ""; sets = ""; notes = ""
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    private func md(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "MMM d"; return f.string(from: d) }
    private func edd(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "EEE d"; return f.string(from: d) }
}

// =====================================
// MARK: - Number Field
// =====================================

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
            .onChange(of: text) { newVal in
                let filtered = newVal.filter { "0123456789.".contains($0) }
                var dotSeen = false
                var result = ""
                for ch in filtered {
                    if ch == "." {
                        if dotSeen { continue }
                        dotSeen = true
                    }
                    result.append(ch)
                }
                if result != text { text = result }
            }
    }
}

// =====================================
// MARK: - Shim Views
// =====================================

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
