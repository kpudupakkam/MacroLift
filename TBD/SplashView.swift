import SwiftUI

// ======================= SPLASH (MacroLift animated logo) ========
struct SplashView: View {
    @State private var lift = false
    @State private var wobble = false
    @State private var breathe = false

    var body: some View {
        ZStack {
            AppTheme.gradient.ignoresSafeArea()
            VStack(spacing: 28) {
                MacroLiftAnimatedLogo(lift: lift, wobble: wobble, breathe: breathe)
                    .frame(width: 220, height: 220)

                Text("MacroLift")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)

                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { lift.toggle() }
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) { wobble.toggle() }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { breathe.toggle() }
        }
    }
}

struct MacroLiftAnimatedLogo: View {
    var lift: Bool
    var wobble: Bool
    var breathe: Bool

    var body: some View {
        Group {
            if UIImage(named: "MacroLiftLogo") != nil {
                Image("MacroLiftLogo")
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "figure.strengthtraining.traditional")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.white)
            }
        }
        .scaleEffect(breathe ? 1.03 : 0.97)
        .rotationEffect(.degrees(wobble ? 2.8 : -2.8))
        .offset(y: lift ? -14 : 10)
        .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
    }
}
