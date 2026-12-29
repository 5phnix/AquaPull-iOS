import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case crimson = "Crimson"
    case slate = "Slate"
    case parchment = "Parchment"

    var id: String { rawValue }

    var background: Color {
        switch self {
        case .crimson: return Color(red: 0.03, green: 0.03, blue: 0.04)
        case .slate: return Color(red: 0.03, green: 0.04, blue: 0.07)
        case .parchment: return Color(red: 0.93, green: 0.89, blue: 0.82)
        }
    }

    var card: Color {
        switch self {
        case .crimson: return Color(red: 0.09, green: 0.07, blue: 0.08)
        case .slate: return Color(red: 0.09, green: 0.12, blue: 0.18)
        case .parchment: return Color(red: 1.0, green: 0.98, blue: 0.94)
        }
    }

    var border: Color {
        switch self {
        case .crimson: return Color(red: 0.23, green: 0.14, blue: 0.16)
        case .slate: return Color(red: 0.16, green: 0.21, blue: 0.30)
        case .parchment: return Color(red: 0.72, green: 0.62, blue: 0.49)
        }
    }

    var accentGold: Color {
        switch self {
        case .crimson: return Color(red: 0.79, green: 0.60, blue: 0.36)
        case .slate: return Color(red: 0.38, green: 0.65, blue: 0.98)
        case .parchment: return Color(red: 0.54, green: 0.35, blue: 0.17)
        }
    }

    var crimson: Color { Color(red: 0.78, green: 0.12, blue: 0.17) }
    var crimsonGlow: Color { Color(red: 0.94, green: 0.27, blue: 0.27) }

    var text: Color {
        self == .parchment ? Color(red: 0.12, green: 0.09, blue: 0.08) : Color(red: 0.96, green: 0.94, blue: 0.94)
    }

    var muted: Color {
        self == .parchment ? Color(red: 0.43, green: 0.35, blue: 0.31) : Color(red: 0.62, green: 0.55, blue: 0.57)
    }
}
