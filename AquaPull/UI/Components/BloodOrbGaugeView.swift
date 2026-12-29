import SwiftUI

struct BloodOrbGaugeView: View {
    let progress: Double
    let theme: AppTheme

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.85))
            GeometryReader { geo in
                let h = geo.size.height * max(0.08, min(1.0, progress))
                VStack {
                    Spacer()
                    Rectangle()
                        .fill(LinearGradient(colors: [theme.crimsonGlow, Color(red: 0.36, green: 0.04, blue: 0.06)], startPoint: .top, endPoint: .bottom))
                        .frame(height: h)
                }
            }
            .clipShape(Circle())

            Circle()
                .stroke(theme.accentGold, lineWidth: 2)

            Text("\(Int(progress * 100))%")
                .font(.caption.bold())
                .foregroundColor(.white)
        }
        .frame(width: 64, height: 64)
        .shadow(color: theme.crimson.opacity(0.35), radius: 8)
    }
}
