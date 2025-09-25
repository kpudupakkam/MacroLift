import SwiftUI

// ======================= APP ENTRY =======================
@main
struct MacroLiftApp: App {
    var body: some Scene {
        WindowGroup { GatekeeperView() }  // Splash -> Auth -> App
    }
}
