import SwiftUI

struct AppTheme {
    static let gradient = LinearGradient(
        gradient: Gradient(colors: [
            Color.cyan, // cyan-green
            Color.green // green
        ]),
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}
