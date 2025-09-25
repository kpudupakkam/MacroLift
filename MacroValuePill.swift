import SwiftUI

struct MacroValuePill: View {
    let value: String

    var body: some View {
        Text(value)
            .font(.system(size: 20, weight: .semibold))
            .foregroundColor(Color(red: 0/255, green: 122/255, blue: 255/255)) // iOS blue
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Color(red: 243/255, green: 243/255, blue: 247/255)) // matches your screenshot
            .cornerRadius(12)
    }
}
