import SwiftUI

struct LaunchSplashView: View {
    let theme: AppTheme
    @State private var ripple1 = false
    @State private var ripple2 = false
    @State private var logoScale: CGFloat = 0.72
    @State private var logoOpacity: Double = 0.0

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            Circle()
                .stroke(theme.accentGold.opacity(ripple1 ? 0 : 0.65), lineWidth: 2.5)
                .frame(width: 110, height: 110)
                .scaleEffect(ripple1 ? 2.5 : 0.7)

            Circle()
                .stroke(theme.crimsonGlow.opacity(ripple2 ? 0 : 0.55), lineWidth: 2)
                .frame(width: 110, height: 110)
                .scaleEffect(ripple2 ? 2.3 : 0.7)

            VStack(spacing: 14) {
                Image("AppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88, height: 88)
                    .cornerRadius(22)
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.accentGold, lineWidth: 1.5))
                    .shadow(color: theme.accentGold.opacity(0.45), radius: 18)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)

                Text("AquaPull")
                    .font(.title2.bold())
                    .foregroundColor(theme.text)
                    .opacity(logoOpacity)

                Text("Initializing Hydro Streams...")
                    .font(.caption)
                    .foregroundColor(theme.muted)
                    .opacity(logoOpacity)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.72)) {
                logoScale = 1.0
                logoOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 1.5).repeatForever(autoreverses: false)) {
                ripple1 = true
            }
            withAnimation(.easeOut(duration: 1.5).delay(0.45).repeatForever(autoreverses: false)) {
                ripple2 = true
            }
        }
    }
}
