import SwiftUI
import ArcheryCore

public struct TargetRingColors {
    // World Archery Official Target Colors
    public static let gold = Color(red: 1.0, green: 0.86, blue: 0.0)       // 10 & 9 Zone (Yellow)
    public static let goldInner = Color(red: 1.0, green: 0.92, blue: 0.2)  // X Ring
    public static let red = Color(red: 0.92, green: 0.16, blue: 0.21)       // 8 & 7 Zone
    public static let blue = Color(red: 0.0, green: 0.65, blue: 0.88)       // 6 & 5 Zone (Cyan)
    public static let black = Color(red: 0.12, green: 0.12, blue: 0.14)     // 4 & 3 Zone
    public static let white = Color(red: 0.98, green: 0.98, blue: 0.98)     // 2 & 1 Zone
    public static let line = Color(red: 0.2, green: 0.2, blue: 0.2, opacity: 0.7)
    public static let targetBackdrop = Color(red: 0.95, green: 0.95, blue: 0.93)
    
    public static func color(for score: ScoreValue) -> Color {
        switch score {
        case .x, .ten, .nine:
            return gold
        case .eight, .seven:
            return red
        case .six, .five:
            return blue
        case .four, .three:
            return black
        case .two, .one:
            return white
        case .miss:
            return Color.gray.opacity(0.4)
        }
    }
    
    public static func textColor(for score: ScoreValue) -> Color {
        switch score {
        case .x, .ten, .nine, .two, .one:
            return .black
        case .eight, .seven, .six, .five, .four, .three:
            return .white
        case .miss:
            return .white
        }
    }
}
