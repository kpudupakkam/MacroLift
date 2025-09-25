// WeekPlannerSheet.swift
// Adds a weekly planning sheet with recurrence options.

import SwiftUI

enum Recurrence: String, CaseIterable, Identifiable {
    case weekly = "Weekly"
    case biweekly = "Bi-weekly"

    var id: String { rawValue }
    var intervalWeeks: Int { self == .weekly ? 1 : 2 }
}

struct DayEntry: Identifiable, Hashable {
    // Offset from the start of week (0..6)
    var id: Int
    var date: Date
    var note: String
    var isRest: Bool
}

struct WeekPlan: Identifiable, Hashable {
    var id: Date { weekStart }
    var weekStart: Date
    var entries: [DayEntry]
    var recurrence: Recurrence
}

struct WeekPlannerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let weekStart: Date
    var onSave: (WeekPlan) -> Void

    @State private var entries: [DayEntry]
    @State private var recurrence: Recurrence

    private let calendar = Calendar.current

    init(weekStart: Date, initialPlan: WeekPlan? = nil, onSave: @escaping (WeekPlan) -> Void) {
        self.weekStart = Calendar.current.startOfDay(for: weekStart)
        self.onSave = onSave

        if let plan = initialPlan, Calendar.current.isDate(plan.weekStart, inSameDayAs: weekStart) {
            _entries = State(initialValue: plan.entries)
            _recurrence = State(initialValue: plan.recurrence)
        } else {
            let baseEntries: [DayEntry] = (0..<7).compactMap { i in
                if let date = Calendar.current.date(byAdding: .day, value: i, to: Calendar.current.startOfDay(for: weekStart)) {
                    return DayEntry(id: i, date: date, note: "", isRest: false)
                }
                return nil
            }
            _entries = State(initialValue: baseEntries)
            _recurrence = State(initialValue: .weekly)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Recurrence") {
                    Picker("Repeat", selection: $recurrence) {
                        ForEach(Recurrence.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(header: Text("This Week")) {
                    ForEach($entries) { $entry in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(formattedDay(entry.date))
                                .frame(width: 110, alignment: .leading)

                            Toggle("Rest", isOn: $entry.isRest)
                                .labelsHidden()

                            if entry.isRest {
                                Text("Rest Day")
                                    .foregroundStyle(.secondary)
                            } else {
                                TextField("Workout (e.g., Upper body)", text: $entry.note)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                    }
                }

                if let next = nextOccurrenceDate(from: weekStart, recurrence: recurrence) {
                    Section {
                        Text("This plan will repeat every \(recurrence.intervalWeeks) week(s). Next starts on \(DateFormatter.shortMedium.string(from: next)).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Plan Week")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let plan = WeekPlan(weekStart: weekStart, entries: entries, recurrence: recurrence)
                        onSave(plan)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }

    private func formattedDay(_ date: Date) -> String {
        DateFormatter.shortWeekdayAndDay.string(from: date)
    }

    private func nextOccurrenceDate(from start: Date, recurrence: Recurrence) -> Date? {
        Calendar.current.date(byAdding: .weekOfYear, value: recurrence.intervalWeeks, to: start)
    }
}

private extension DateFormatter {
    static let shortWeekdayAndDay: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "EEE MMM d"
        return df
    }()

    static let shortMedium: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df
    }()
}

#Preview {
    WeekPlannerSheet(weekStart: Calendar.current.startOfDay(for: Date())) { _ in }
}
