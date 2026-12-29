import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case abyss = "Deep Abyss"
    case glacier = "Glacier Glass"
    case biolume = "Biolume"

    var id: String { rawValue }

    var background: Color {
        switch self {
        case .abyss: return Color(red: 0.01, green: 0.04, blue: 0.07)
        case .glacier: return Color(red: 0.85, green: 0.93, blue: 0.97)
        case .biolume: return Color(red: 0.01, green: 0.05, blue: 0.06)
        }
    }

    var card: Color {
        switch self {
        case .abyss: return Color(red: 0.04, green: 0.13, blue: 0.21).opacity(0.75)
        case .glacier: return Color.white.opacity(0.82)
        case .biolume: return Color(red: 0.03, green: 0.14, blue: 0.16).opacity(0.78)
        }
    }

    var border: Color {
        switch self {
        case .abyss: return Color(red: 0.22, green: 0.74, blue: 0.97).opacity(0.25)
        case .glacier: return Color(red: 0.05, green: 0.45, blue: 0.56).opacity(0.22)
        case .biolume: return Color(red: 0.18, green: 0.83, blue: 0.75).opacity(0.28)
        }
    }

    var accentGold: Color {
        switch self {
        case .abyss: return Color(red: 0.22, green: 0.74, blue: 0.97)
        case .glacier: return Color(red: 0.01, green: 0.52, blue: 0.78)
        case .biolume: return Color(red: 0.18, green: 0.83, blue: 0.75)
        }
    }

    var crimson: Color { Color(red: 0.02, green: 0.52, blue: 0.78) }
    var crimsonGlow: Color { Color(red: 0.02, green: 0.71, blue: 0.83) }

    var text: Color {
        self == .glacier ? Color(red: 0.04, green: 0.13, blue: 0.21) : Color(red: 0.93, green: 0.97, blue: 1.0)
    }

    var muted: Color {
        self == .glacier ? Color(red: 0.29, green: 0.45, blue: 0.56) : Color(red: 0.54, green: 0.71, blue: 0.80)
    }
}
