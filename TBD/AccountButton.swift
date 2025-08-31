import SwiftUI

struct AccountButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "person.crop.circle.fill")
                .resizable()
                .frame(width: 32, height: 32)
                .foregroundColor(.blue)
                .background(Color.clear)
        }
        .accessibilityLabel("Account")
    }
}
