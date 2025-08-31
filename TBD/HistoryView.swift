import SwiftUI
import Charts

struct HistoryView: View {
    @ObservedObject var viewModel: NutritionViewModel
    @State private var showAccount = false

    var body: some View {
        NavigationView {
            ZStack {
                AppTheme.gradient.ignoresSafeArea()
                VStack(spacing: 16) {
                    if #available(iOS 16.0, *) {
                        Chart(viewModel.last7Days) { day in
                            BarMark(x: .value("Day", day.date, unit: .day),
                                    y: .value("Calories", day.calories))
                        }
                        .frame(height: 220)
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    } else {
                        List(viewModel.last7Days) { dt in
                            HStack {
                                Text(dt.date.formatted(date: .abbreviated, time: .omitted))
                                Spacer()
                                Text("\(Int(dt.calories)) kcal")
                            }
                        }
                    }

                    List(viewModel.last7Days) { dt in
                        HStack {
                            Text(dt.date.formatted(date: .abbreviated, time: .omitted))
                            Spacer()
                            Text("\(Int(dt.calories)) kcal").foregroundColor(.secondary)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
                .padding()
                .navigationTitle("History")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        AccountButton { showAccount = true }
                    }
                }
                .sheet(isPresented: $showAccount) { AccountSheetView() }
            }
        }
    }
}
