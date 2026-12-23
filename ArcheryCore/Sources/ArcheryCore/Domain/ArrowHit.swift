import Foundation

/// Специальные судейские и технические отметки выстрела по правилам World Archery
public enum ArrowSpecialFlag: String, Codable, CaseIterable, Sendable, Identifiable {
    case lineCutter = "line_cutter"
    case bouncer = "bouncer"
    case passThrough = "pass_through"
    case equipmentMakeUp = "equipment_makeup"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .lineCutter: return L10n.tr("Спорный габарит", "Line Cutter")
        case .bouncer: return L10n.tr("Отскок от щита", "Bouncer")
        case .passThrough: return L10n.tr("Сквозной прострел", "Pass-Through")
        case .equipmentMakeUp: return L10n.tr("Дострел (тех. часть)", "Make-up Arrow")
        }
    }

    public var iconName: String {
        switch self {
        case .lineCutter: return "magnifyingglass.circle.fill"
        case .bouncer: return "arrow.uturn.left.circle.fill"
        case .passThrough: return "arrow.right.to.line.circle.fill"
        case .equipmentMakeUp: return "wrench.and.screwdriver.fill"
        }
    }
}

/// Отдельный выстрел / попадание стрелы
public struct ArrowHit: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    /// Значение очка
    public var score: ScoreValue
    /// Нормализованная координата X относительно центра [-1.0 ... 1.0] (опционально для тренировок)
    public var normalizedX: Double?
    /// Нормализованная координата Y относительно центра [-1.0 ... 1.0] (опционально для тренировок)
    public var normalizedY: Double?
    /// Точное физическое расстояние от центра мишени в миллиметрах (для перестрелок и анализа)
    public var distanceToCenterMm: Double?
    /// Индекс спота на многоточечной мишени (0: верхний, 1: средний, 2: нижний)
    public var spotIndex: Int?
    /// Индивидуальный номер древка стрелы (#1..#12 по правилам WA Art. 14.1)
    public var arrowNumber: Int?
    /// Флаг попадания во внутреннюю десятку (Inner-10 / X) в зале для тренерской диагностики и Vegas 300
    public var isInnerTen: Bool
    /// Флаг касания габаритной линии (Line cutter)
    public var isLineCutter: Bool
    /// Специальная отметка выстрела (отскок, сквозной прострел, габарит)
    public var specialFlag: ArrowSpecialFlag?
    /// Время выстрела
    public var timestamp: Date

    public init(
        id: UUID = UUID(),
        score: ScoreValue,
        normalizedX: Double? = nil,
        normalizedY: Double? = nil,
        distanceToCenterMm: Double? = nil,
        spotIndex: Int? = nil,
        arrowNumber: Int? = nil,
        isInnerTen: Bool = false,
        isLineCutter: Bool = false,
        specialFlag: ArrowSpecialFlag? = nil,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.score = score
        self.normalizedX = normalizedX
        self.normalizedY = normalizedY
        self.distanceToCenterMm = distanceToCenterMm
        self.spotIndex = spotIndex
        self.arrowNumber = arrowNumber
        self.isInnerTen = isInnerTen || score == .x
        self.isLineCutter = isLineCutter || specialFlag == .lineCutter
        self.specialFlag = specialFlag ?? (isLineCutter ? .lineCutter : nil)
        self.timestamp = timestamp
    }

    enum CodingKeys: String, CodingKey {
        case id, score, normalizedX, normalizedY, distanceToCenterMm
        case spotIndex, arrowNumber, isInnerTen, isLineCutter, specialFlag, timestamp
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        score = try c.decode(ScoreValue.self, forKey: .score)
        normalizedX = try c.decodeIfPresent(Double.self, forKey: .normalizedX)
        normalizedY = try c.decodeIfPresent(Double.self, forKey: .normalizedY)
        distanceToCenterMm = try c.decodeIfPresent(Double.self, forKey: .distanceToCenterMm)
        spotIndex = try c.decodeIfPresent(Int.self, forKey: .spotIndex)
        arrowNumber = try c.decodeIfPresent(Int.self, forKey: .arrowNumber)
        let decodedLineCutter = try c.decodeIfPresent(Bool.self, forKey: .isLineCutter) ?? false
        let decodedFlag = try c.decodeIfPresent(ArrowSpecialFlag.self, forKey: .specialFlag)
        isLineCutter = decodedLineCutter || decodedFlag == .lineCutter
        specialFlag = decodedFlag ?? (decodedLineCutter ? .lineCutter : nil)
        isInnerTen = try c.decodeIfPresent(Bool.self, forKey: .isInnerTen) ?? (score == .x)
        timestamp = try c.decodeIfPresent(Date.self, forKey: .timestamp) ?? Date()
    }

    /// Быстрый инициализатор только со значением очка (для соревновательного режима)
    public static func valueOnly(_ score: ScoreValue) -> ArrowHit {
        return ArrowHit(score: score)
    }
}
