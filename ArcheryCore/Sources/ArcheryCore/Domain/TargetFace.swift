import Foundation

/// Регламент подсчета очков упражнения
public enum ScoringRuleset: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Официальный стандарт World Archery Target / Indoor (в зале без X в сумме, компаунд Inner-10)
    case waStandard = "wa_standard"
    /// Vegas 300 / NFAA Indoor (большая десятка 40мм = 10 для всех дивизионов, внутренний круг 20мм = X для тай-брейка)
    case vegas300 = "vegas_300"
    /// World Archery Field (желто-черная полевая мишень: 6 за X, 5 за желтый, 4..1 за черные зоны)
    case waField = "wa_field"
    /// World Archery 3D (зоны 11, 10, 8, 5, Miss)
    case wa3D = "wa_3d"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .waStandard: return L10n.tr("World Archery (FITA)", "World Archery (FITA)")
        case .vegas300: return L10n.tr("Vegas 300 (с учетом X)", "Vegas 300 (X-count)")
        case .waField: return L10n.tr("WA Field (Полевая 6..1)", "WA Field (6..1)")
        case .wa3D: return L10n.tr("WA 3D (11-10-8-5)", "WA 3D (11-10-8-5)")
        }
    }

    /// Сколько очков приносит конкретное значение ScoreValue в выбранном регламенте
    public func points(for score: ScoreValue) -> Int {
        switch self {
        case .waStandard, .vegas300:
            return score.points
        case .waField:
            switch score {
            case .x, .six: return 6
            case .five: return 5
            case .four: return 4
            case .three: return 3
            case .two: return 2
            case .one: return 1
            case .ten: return 6
            case .nine: return 5
            case .eight: return 4
            case .seven: return 3
            case .miss: return 0
            }
        case .wa3D:
            switch score {
            case .x: return 11
            case .ten: return 10
            case .eight, .nine: return 8
            case .five, .six, .seven: return 5
            default: return 0
            }
        }
    }
}

/// Типы мишеней World Archery с точными физическими размерами зон в миллиметрах
public enum TargetFace: String, Codable, CaseIterable, Sendable {
    /// 122 см 10-зонная мишень (Улица 90м/70м/60м, Barebow 50м)
    case wa122 = "wa122"
    /// 80 см 6-зонная мишень (Улица 50м/30м блочный лук и WA 1440)
    case wa80_6ring = "wa80_6ring"
    /// 80 см 5-зонная мишень с одним синим кольцом (Улица 50м)
    case wa80_5ring = "wa80_5ring"
    /// 80 см 10-зонная полная мишень (WA 1440 50м/30м)
    case wa80_10ring = "wa80_10ring"
    /// 60 см 10-зонная полная мишень (Зал 25м / Юноши)
    case wa60 = "wa60"
    /// 60 см вертикальный тройник (Зал 25м — WA Book 3 Art. 13.2.1)
    case wa60_triple_vertical = "wa60_triple_vertical"
    /// 40 см тройник вертикальный (Зал 18м)
    case wa40_triple_vertical = "wa40_triple_vertical"
    /// 40 см тройник треугольный (Vegas format / Зал 18м)
    case wa40_triple_triangular = "wa40_triple_triangular"
    /// 40 см одиночная 10-зонная мишень (Зал 18м)
    case wa40_single = "wa40_single"
    /// Полевая желто-черная мишень WA Field 60/80 см (зоны 6-5-4-3-2-1)
    case waField = "wa_field_face"

    public var displayName: String {
        if L10n.isEnglish {
            switch self {
            case .wa122: return "WA 122 cm (Outdoor)"
            case .wa80_6ring: return "WA 80 cm (6-ring)"
            case .wa80_5ring: return "WA 80 cm (5-ring)"
            case .wa80_10ring: return "WA 80 cm (10-ring)"
            case .wa60: return "WA 60 cm (10-ring)"
            case .wa60_triple_vertical: return "WA 60 cm (25m Triple Vertical)"
            case .wa40_triple_vertical: return "WA 40 cm (Triple Vertical)"
            case .wa40_triple_triangular: return "WA 40 cm (Vegas Triangle)"
            case .wa40_single: return "WA 40 cm (Single Spot)"
            case .waField: return "WA Field (Yellow/Black 6..1)"
            }
        } else {
            switch self {
            case .wa122: return "WA 122 см (Улица)"
            case .wa80_6ring: return "WA 80 см (6 зон)"
            case .wa80_5ring: return "WA 80 см (5 зон)"
            case .wa80_10ring: return "WA 80 см (10 зон)"
            case .wa60: return "WA 60 см (10 зон / 25м)"
            case .wa60_triple_vertical: return "WA 60 см (Тройник 25м)"
            case .wa40_triple_vertical: return "WA 40 см (Тройник вертикальный)"
            case .wa40_triple_triangular: return "WA 40 см (Тройник треугольный)"
            case .wa40_single: return "WA 40 см (Одиночная)"
            case .waField: return "WA Field (Полевая 6..1)"
            }
        }
    }

    public var diameterMm: Double {
        diameterMillimeters
    }

    /// Диаметр мишени в миллиметрах
    public var diameterMillimeters: Double {
        switch self {
        case .wa122: return 1220.0
        case .wa80_6ring, .wa80_5ring, .wa80_10ring: return 800.0
        case .wa60, .wa60_triple_vertical, .waField: return 600.0
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa40_single: return 400.0
        }
    }

    /// Радиус X-кольца (или 6-ки в WA Field) в мм
    public var xRingRadiusMillimeters: Double {
        switch self {
        case .wa122: return 30.5
        case .wa80_6ring, .wa80_5ring, .wa80_10ring: return 20.0
        case .wa60, .wa60_triple_vertical: return 15.0
        case .waField: return 30.0 // Внутренний круг 6 очков на 60см Field (радиус 30мм)
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa40_single: return 10.0
        }
    }

    /// Радиус 10-ки (или 5-ки в WA Field) в мм
    public var tenRingRadiusMillimeters: Double {
        switch self {
        case .wa122: return 61.0
        case .wa80_6ring, .wa80_5ring, .wa80_10ring: return 40.0
        case .wa60, .wa60_triple_vertical: return 30.0
        case .waField: return 60.0 // Желтое яблоко 5 очков на 60см Field (радиус 60мм)
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa40_single: return 20.0
        }
    }

    /// Ширина одного кольца в мм
    public var ringStepMillimeters: Double {
        switch self {
        case .wa122: return 61.0
        case .wa80_6ring, .wa80_5ring, .wa80_10ring: return 40.0
        case .wa60, .wa60_triple_vertical: return 30.0
        case .waField: return 60.0 // 5 зон (5, 4, 3, 2, 1) по 60мм = 300мм радиус
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa40_single: return 20.0
        }
    }

    /// Физический радиус (в мм), отображаемый на канвасе/лупе от центра
    public var canvasOuterRingRadiusMillimeters: Double {
        switch self {
        case .wa122: return 610.0
        case .wa80_10ring: return 400.0
        case .wa80_6ring: return 240.0 // 6 зон (10, 9, 8, 7, 6, 5) * 40мм = 240мм
        case .wa80_5ring: return 200.0 // 5 зон (10, 9, 8, 7, 6) * 40мм = 200мм
        case .wa60: return 300.0
        case .wa60_triple_vertical: return 150.0 // 5 зон (10, 9, 8, 7, 6) * 30мм = 150мм на спот
        case .waField: return 300.0
        case .wa40_single: return 200.0
        case .wa40_triple_vertical, .wa40_triple_triangular: return 100.0 // 5 зон * 20мм = 100мм на спот
        }
    }

    /// Минимальное отображаемое очко на мишени
    public var minimumRingScore: Int {
        switch self {
        case .wa80_6ring:
            return 5
        case .wa80_5ring, .wa60_triple_vertical, .wa40_triple_vertical, .wa40_triple_triangular:
            return 6
        case .wa122, .wa80_10ring, .wa60, .wa40_single, .waField:
            return 1
        }
    }

    /// Масштаб зума лупы для iOS TargetCanvasView
    public var iosLoupeZoomScale: CGFloat {
        switch self {
        case .wa40_triple_triangular:
            return 3.0
        case .wa40_triple_vertical, .wa60_triple_vertical:
            return 3.3
        case .wa122, .wa80_10ring, .wa60, .wa40_single, .waField:
            return 2.04
        case .wa80_6ring:
            return 1.45
        case .wa80_5ring:
            return 1.25
        }
    }

    /// Масштаб зума лупы для Apple Watch
    public var watchLoupeZoomScale: CGFloat {
        switch self {
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa60_triple_vertical:
            return 3.0
        case .wa80_6ring:
            return 3.6
        case .wa80_5ring:
            return 3.0
        case .wa122, .wa80_10ring, .wa60, .wa40_single, .waField:
            return 6.0
        }
    }

    /// Является ли мишень многоточечной (тройник)
    public var isMultiSpot: Bool {
        switch self {
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa60_triple_vertical:
            return true
        default:
            return false
        }
    }

    /// Доступные мишени для стрельбы в помещении (Indoor 18м и 25м по WA Book 3 Art. 13.2.1)
    public static var indoorFaces: [TargetFace] {
        [.wa40_triple_vertical, .wa40_triple_triangular, .wa40_single, .wa60_triple_vertical, .wa60]
    }

    /// Доступные мишени для стрельбы на открытом воздухе (Outdoor & Field)
    public static var outdoorFaces: [TargetFace] {
        [.wa122, .wa80_6ring, .wa80_5ring, .wa80_10ring, .wa60, .waField]
    }

    /// Рекомендованная по правилам WA мишень и дистанция для выбранного дивизиона и типа площадки
    public static func recommendedSetup(for division: BowDivision, isIndoor: Bool, currentDistance: Double? = nil) -> (distance: Double, face: TargetFace, arrowsPerEnd: Int) {
        if isIndoor {
            if let d = currentDistance, abs(d - 25.0) < 0.5 {
                return (25.0, .wa60_triple_vertical, 3)
            }
            return (18.0, .wa40_triple_vertical, 3)
        } else {
            switch division {
            case .compound:
                return (50.0, .wa80_6ring, 6)
            case .barebow:
                return (50.0, .wa122, 6)
            case .longbow:
                return (30.0, .wa122, 6)
            case .recurve:
                return (70.0, .wa122, 6)
            }
        }
    }
}

extension TargetFace: Identifiable {
    public var id: String { rawValue }
}
