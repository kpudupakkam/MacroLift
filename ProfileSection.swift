import SwiftUI

struct ProfileSection: View {
    @State var age: Int = 25
    @State var weight: Int = 165
    @State var heightInches: Double = 70

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Text("Age")
                Spacer()
                WheelNumberPickerRow(
                    title: "Age",
                    value: $age,
                    range: 1...100,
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
