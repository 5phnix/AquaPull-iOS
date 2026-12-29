import SwiftUI

struct RoseSegmentRingView: View {
    let segments: [Double]
    let progress: Double
    let theme: AppTheme

    var body: some View {
        ZStack {
            ForEach(0..<segments.count, id: \.self) { idx in
                let start = Angle.degrees(Double(idx) / Double(segments.count) * 360 - 90 + 1.5)
                let end = Angle.degrees(Double(idx + 1) / Double(segments.count) * 360 - 90 - 1.5)
                let val = segments[idx]
                PetalArc(startAngle: start, endAngle: end, innerRadiusRatio: 0.35)
                    .fill(petalColor(val))
                    .overlay(
                        PetalArc(startAngle: start, endAngle: end, innerRadiusRatio: 0.35)
                            .stroke(theme.accentGold.opacity(0.75), lineWidth: 1)
                    )
            }

            Circle()
                .fill(theme.card)
                .frame(width: 62, height: 62)
                .overlay(Circle().stroke(theme.accentGold, lineWidth: 1.8))

            Text("\(Int(progress * 100))%")
                .font(.headline.bold())
                .foregroundColor(theme.text)
        }
        .frame(width: 200, height: 200)
    }

    private func petalColor(_ val: Double) -> Color {
        if val >= 0.95 { return theme.crimson }
        if val > 0.45 { return theme.crimson.opacity(0.65) }
        if val > 0 { return theme.crimson.opacity(0.30) }
        return theme.background
    }
}

private struct PetalArc: Shape {
    let startAngle: Angle
    let endAngle: Angle
    let innerRadiusRatio: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerR = min(rect.width, rect.height) / 2
        let innerR = outerR * innerRadiusRatio
        var path = Path()
        path.addArc(center: center, radius: outerR, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: innerR, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()
        return path
    }
}
