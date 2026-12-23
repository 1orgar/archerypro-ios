import Foundation

/// Очко за выстрел согласно правилам World Archery
public enum ScoreValue: String, Codable, CaseIterable, Comparable, Sendable {
    case x = "X"
    case ten = "10"
    case nine = "9"
    case eight = "8"
    case seven = "7"
    case six = "6"
    case five = "5"
    case four = "4"
    case three = "3"
    case two = "2"
    case one = "1"
    case miss = "M"

    /// Числовое значение очка
    public var points: Int {
        switch self {
        case .x, .ten: return 10
        case .nine: return 9
        case .eight: return 8
        case .seven: return 7
        case .six: return 6
        case .five: return 5
        case .four: return 4
        case .three: return 3
        case .two: return 2
        case .one: return 1
        case .miss: return 0
        }
    }

    public var numericValue: Int {
        points
    }

    /// Является ли попаданием в X (центр)
    public var isX: Bool {
        return self == .x
    }

    /// Является ли 10-кой (X или 10)
    public var isTenOrX: Bool {
        return self == .x || self == .ten
    }

    /// Отображаемый текст
    public var displayString: String {
        return rawValue
    }

    /// Цветовая зона мишени World Archery
    public enum TargetColor: String, Sendable {
        case gold = "gold"       // X, 10, 9
        case red = "red"         // 8, 7
        case blue = "blue"       // 6, 5
        case black = "black"     // 4, 3
        case white = "white"     // 2, 1
        case miss = "miss"       // M
    }

    public var colorZone: TargetColor {
        switch self {
        case .x, .ten, .nine: return .gold
        case .eight, .seven: return .red
        case .six, .five: return .blue
        case .four, .three: return .black
        case .two, .one: return .white
        case .miss: return .miss
        }
    }

    // Сравнение для сортировки серий по убыванию очков (X > 10 > 9 > ... > M)
    public static func < (lhs: ScoreValue, rhs: ScoreValue) -> Bool {
        let order: [ScoreValue] = [.miss, .one, .two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .x]
        guard let lhsIndex = order.firstIndex(of: lhs),
              let rhsIndex = order.firstIndex(of: rhs) else {
            return false
        }
        return lhsIndex < rhsIndex
    }
}
