import Foundation

/// Серия выстрелов (обычно 3 стрелы для зала/финалов или 6 стрел для открытого воздуха)
public struct End: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    /// Номер серии (1-indexed)
    public var endNumber: Int
    /// Максимально допустимое количество стрел в серии
    public var targetArrowCount: Int
    /// Попадания стрел в этой серии
    public var hits: [ArrowHit]
    /// Подтверждена ли серия спортсменом / судьей
    public var isConfirmed: Bool
    /// Отметка о наличии спорного решения / вызова судьи
    public var hasDispute: Bool
    /// Время завершения серии
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        endNumber: Int,
        targetArrowCount: Int = 3,
        hits: [ArrowHit] = [],
        isConfirmed: Bool = false,
        hasDispute: Bool = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.endNumber = endNumber
        self.targetArrowCount = targetArrowCount
        self.hits = hits
        self.isConfirmed = isConfirmed
        self.hasDispute = hasDispute
        self.completedAt = completedAt
    }

    /// Сумма очков за серию
    public var totalScore: Int {
        return hits.reduce(0) { $0 + $1.score.points }
    }

    /// Количество десяток (включая X)
    public var tenAndXCount: Int {
        return hits.filter { $0.score.isTenOrX }.count
    }

    /// Количество X
    public var xCount: Int {
        return hits.filter { $0.score.isX }.count
    }

    /// Завершена ли серия (набрано ли целевое количество стрел)
    public var isComplete: Bool {
        return hits.count >= targetArrowCount
    }

    /// Стрелы, отсортированные по убыванию очков (по стандарту World Archery: X, 10, 9, 8...)
    public var sortedHits: [ArrowHit] {
        return hits.sorted { $0.score > $1.score }
    }
}
