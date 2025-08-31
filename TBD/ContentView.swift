import SwiftUI

struct ContentView: View {
    @State var age: Int = 10
    @State var weight: Int = 180
    @State var heightInches: Double = 67

    var body: some View {
        VStack(spacing: 24) {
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
    }
}
