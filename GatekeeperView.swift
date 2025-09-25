import SwiftUI

// ======================= GATEKEEPER (Splash + Auth) ============
struct GatekeeperView: View {
    @AppStorage("auth.loggedIn") private var loggedIn = false
    @State private var showSplash = true

    var body: some View {
        Group {
            if showSplash {
                SplashView()
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
                        }
                    }
            } else if !loggedIn {
                AuthView()
            } else {
                RootTabView()
            }
        }
    }
}
