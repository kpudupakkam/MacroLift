import SwiftUI

struct RingView: View {
    var progress: Double
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.3), lineWidth: 8)
            Circle()
                .trim(from: 0.0, to: progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))%")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
        }
        .frame(width: 48, height: 48)
    }
}

// ... your other shared structs (but NOT FoodItem, DayTotal, FavoriteFood) ...
