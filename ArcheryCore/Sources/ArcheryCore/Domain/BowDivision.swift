import Foundation

/// Дивизионы луков согласно правилам World Archery (WA).
public enum BowDivision: String, Codable, CaseIterable, Sendable, Identifiable {
    public var id: String { rawValue }
    /// Классический лук (Олимпийский)
    case recurve = "recurve"
    /// Блочный лук
    case compound = "compound"
    /// Бесприцельный / Голый лук
    case barebow = "barebow"
    /// Традиционный / Длинный лук
    case longbow = "longbow"

    public var displayName: String {
        localizedName
    }

    public var shortDisplayName: String {
        if L10n.isEnglish {
            switch self {
            case .recurve: return "Recurve"
            case .compound: return "Compound"
            case .barebow: return "Barebow"
            case .longbow: return "Longbow"
            }
        } else {
            switch self {
            case .recurve: return "Классика"
            case .compound: return "Блочный"
            case .barebow: return "Barebow"
            case .longbow: return "Longbow"
            }
        }
    }

    public var localizedName: String {
        if L10n.isEnglish {
            switch self {
            case .recurve: return "Recurve"
            case .compound: return "Compound"
            case .barebow: return "Barebow"
            case .longbow: return "Longbow"
            }
        } else {
            switch self {
            case .recurve: return "Классический лук"
            case .compound: return "Блочный лук"
            case .barebow: return "Голый лук (Barebow)"
            case .longbow: return "Длинный лук (Longbow)"
            }
        }
    }

    /// Определяет, используются ли в финалах сеты (Set System) или сумма очков (Cumulative Score).
    public var usesSetSystemInFinals: Bool {
        switch self {
        case .recurve, .barebow, .longbow:
            return true
        case .compound:
            return false
        }
    }
}

/// Пол участников
public enum Gender: String, Codable, CaseIterable, Sendable {
    case men = "men"
    case women = "women"
    case `open` = "open"

    public var localizedName: String {
        switch self {
        case .men: return "Мужчины"
        case .women: return "Женщины"
        case .open: return "Общий зачет"
        }
    }
}

/// Возрастной класс
public enum AgeClass: String, Codable, CaseIterable, Sendable {
    case senior = "senior"
    case u21 = "u21"
    case u18 = "u18"
    case u15 = "u15"
    case masters50Plus = "50plus"

    public var localizedName: String {
        switch self {
        case .senior: return "Взрослые (Senior)"
        case .u21: return "Юниоры (U21)"
        case .u18: return "Юноши/Девушки (U18)"
        case .u15: return "Младшие юноши (U15)"
        case .masters50Plus: return "Ветераны (50+)"
        }
    }
}
