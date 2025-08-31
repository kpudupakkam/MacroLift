import SwiftUI

struct GradientArrow: View {
    let systemName: String
    var body: some View {
        AppTheme.gradient
            .mask(
                Image(systemName: systemName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            )
            .frame(width: 12, height: 12)
    }
}

struct GradientCheckmark: View {
    var body: some View {
        AppTheme.gradient
            .mask(
                Image(systemName: "checkmark")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            )
            .frame(width: 14, height: 14)
    }
}

struct WheelNumberPickerRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let unit: String

    @State private var editing = false
    @State private var tempValue: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Button(action: {
                    tempValue = value
                    editing = true
                }) {
                    HStack(spacing: 4) {
                        Text("\(value) \(unit)")
                            .font(.headline)
                            .foregroundColor(.primary)
                        if !editing {
                            GradientArrow(systemName: "chevron.down")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemGray5))
                    )
                }
                .buttonStyle(.plain)
            }
            .frame(height: 48)
            .contentShape(Rectangle())

            if editing {
                ZStack(alignment: .topTrailing) {
                    Picker("", selection: $tempValue) {
                        ForEach(range, id: \.self) { v in
                            Text("\(v) \(unit)").font(.headline)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                    .clipped()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color(.systemGray3), lineWidth: 1)
                    )
                    Button(action: {
                        value = tempValue
                        withAnimation { editing = false }
                    }) {
                        GradientCheckmark()
                            .padding(12)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .padding(.top, 2)
                    .padding(.trailing, 12)
                    .accessibilityLabel("Confirm selection")
                }
            }
        }
        .animation(.default, value: editing)
    }
}

struct HeightPickerRow: View {
    let title: String
    @Binding var heightInches: Double

    let feetRange: ClosedRange<Int> = 3...8
    let inchRange: ClosedRange<Int> = 0...11

    @State private var editing = false
    @State private var tempFeet: Int = 5
    @State private var tempInches: Int = 10

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Button(action: {
                    let p = heightFeetAndInches(from: heightInches)
                    tempFeet = p.feet
                    tempInches = p.inches
                    editing = true
                }) {
                    let p = heightFeetAndInches(from: heightInches)
                    HStack(spacing: 4) {
                        Text("\(p.feet) ft \(p.inches) in")
                            .font(.headline)
                            .foregroundColor(.primary)
                        if !editing {
                            GradientArrow(systemName: "chevron.down")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(.systemGray5))
                    )
                }
                .buttonStyle(.plain)
            }
            .frame(height: 48)
            .contentShape(Rectangle())

            if editing {
                ZStack(alignment: .topTrailing) {
                    VStack {
                        Spacer(minLength: 0)
                        HStack(spacing: 0) {
                            Picker("", selection: $tempFeet) {
                                ForEach(feetRange, id: \.self) { f in
                                    Text("\(f) ft").font(.headline)
                                }
                            }
                            .pickerStyle(.wheel)
                            .frame(width: 80, height: 120)
                            .clipped()
                            Picker("", selection: $tempInches) {
                                ForEach(inchRange, id: \.self) { i in
                                    Text("\(i) in").font(.headline)
                                }
                            }
                            .pickerStyle(.wheel)
                            .frame(width: 80, height: 120)
                            .clipped()
                        }
                        .frame(maxWidth: .infinity)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 120)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color(.systemGray3), lineWidth: 1)
                    )

                    Button(action: {
                        heightInches = Double(tempFeet * 12 + tempInches)
                        withAnimation { editing = false }
                    }) {
                        GradientCheckmark()
                            .padding(12)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .padding(.top, 2)
                    .padding(.trailing, 12)
                    .accessibilityLabel("Confirm selection")
                }
            }
        }
        .animation(.default, value: editing)
    }
}
