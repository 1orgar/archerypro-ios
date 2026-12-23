import Foundation

/// Один этап (дистанция) официального упражнения World Archery / FITA
public struct RoundStage: Codable, Hashable, Sendable, Identifiable {
    public var id: String { "\(stageIndex)_\(Int(distanceMeters))m_\(targetFace.rawValue)" }
    public let stageIndex: Int
    public let titleRu: String
    public let titleEn: String
    public let distanceMeters: Double
    public let targetFace: TargetFace
    public let endsCount: Int
    public let arrowsPerEnd: Int

    public init(
        stageIndex: Int,
        titleRu: String,
        titleEn: String,
        distanceMeters: Double,
        targetFace: TargetFace,
        endsCount: Int,
        arrowsPerEnd: Int
    ) {
        self.stageIndex = stageIndex
        self.titleRu = titleRu
        self.titleEn = titleEn
        self.distanceMeters = distanceMeters
        self.targetFace = targetFace
        self.endsCount = endsCount
        self.arrowsPerEnd = arrowsPerEnd
    }

    public var localizedTitle: String {
        L10n.tr(titleRu, titleEn)
    }

    public var totalArrows: Int {
        endsCount * arrowsPerEnd
    }
}

/// Типы официальных упражнений и дистанций World Archery (FITA)
public enum RoundType: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Произвольная тренировочная сессия (без лимита серий)
    case customPractice = "customPractice"
    /// 60 стрел в зале на 18м (2 дистанции по 30 стрел / 20 серий по 3 стрелы)
    case wa18m_60arrows = "wa18m_60arrows"
    /// 30 стрел в зале на 18м (10 серий по 3 стрелы)
    case wa18m_30arrows = "wa18m_30arrows"
    /// 60 стрел в зале на 25м по мишени 60см (20 серий по 3 стрелы — WA Art. 13.2.1)
    case wa25m_60arrows = "wa25m_60arrows"
    /// Комбинированный зальный раунд WA Indoor Combined (25м + 18м, 120 стрел)
    case waIndoorCombined120 = "waIndoorCombined120"
    /// Турнирный формат Vegas 300 (30 стрел на 18м, треугольный тройник, учет X)
    case vegas300 = "vegas300"
    /// 72 стрелы на 70м (Классический лук — Олимпийский круг WA 720)
    case wa720_70m = "wa720_70m"
    /// 72 стрелы на 60м (Кадеты U18 / Ветераны 50+ — WA 720)
    case wa720_60m = "wa720_60m"
    /// 72 стрелы на 50м по мишени 80см 6 зон (Блочный лук — WA 720)
    case wa720_50m = "wa720_50m"
    /// 72 стрелы на 50м по мишени 122см (Голый лук Barebow — WA 720)
    case wa720_50m_barebow = "wa720_50m_barebow"
    /// Классический круг FITA / WA 1440 Мужчины (90м + 70м + 50м + 30м, 144 стрелы)
    case wa1440_men = "wa1440_men"
    /// Классический круг FITA / WA 1440 Женщины (70м + 60м + 50м + 30м, 144 стрелы)
    case wa1440_women = "wa1440_women"
    /// Круг WA 900 (60м + 50м + 40м по 30 стрел на 122см, 90 стрел)
    case wa900 = "wa900"
    /// Полевой круг WA Field (24 рубежа по 3 стрелы = 72 стрелы, очки 6..1)
    case waField24 = "waField24"
    /// Индивидуальный спарринг (Match Play: до 5 сетов/серий по 3 стрелы)
    case individualMatchPlay = "individualMatchPlay"
    /// Командный спарринг (Team Match Play: 4 сета по 6 стрел)
    case teamMatchPlay = "teamMatchPlay"
    /// Смешанный командный спарринг (Mixed Team Match Play: 4 сета по 4 стрелы)
    case mixedTeamMatchPlay = "mixedTeamMatchPlay"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .customPractice:
            return L10n.tr("Свободная тренировка", "Free Practice")
        case .wa18m_60arrows:
            return L10n.tr("WA 18м Зал (60 стрел / 30+30)", "WA 18m Indoor (60 arrows)")
        case .wa18m_30arrows:
            return L10n.tr("WA 18м Зал — Половина (30 стрел)", "WA 18m Indoor Half (30 arrows)")
        case .wa25m_60arrows:
            return L10n.tr("WA 25м Зал 60см (60 стрел)", "WA 25m Indoor 60cm (60 arrows)")
        case .waIndoorCombined120:
            return L10n.tr("WA Зал Комби 25м + 18м (120 стрел)", "WA Indoor Combined 25m + 18m")
        case .vegas300:
            return L10n.tr("Vegas 300 (18м, 30 стрел + X)", "Vegas 300 (18m, 30 arrows + X)")
        case .wa720_70m:
            return L10n.tr("WA 720 — 70м Классика (72 стрелы)", "WA 720 — 70m Recurve (72 arrows)")
        case .wa720_60m:
            return L10n.tr("WA 720 — 60м Юноши/50+ (72 стрелы)", "WA 720 — 60m U18/50+ (72 arrows)")
        case .wa720_50m:
            return L10n.tr("WA 720 — 50м Блочный 80см (72 стрелы)", "WA 720 — 50m Compound 80cm (72 arrows)")
        case .wa720_50m_barebow:
            return L10n.tr("WA 720 — 50м Баребоу 122см (72 стрелы)", "WA 720 — 50m Barebow 122cm (72 arrows)")
        case .wa1440_men:
            return L10n.tr("FITA / WA 1440 Мужчины (90/70/50/30м)", "FITA / WA 1440 Men (90/70/50/30m)")
        case .wa1440_women:
            return L10n.tr("FITA / WA 1440 Женщины (70/60/50/30м)", "FITA / WA 1440 Women (70/60/50/30m)")
        case .wa900:
            return L10n.tr("WA 900 (60/50/40м, 90 стрел)", "WA 900 (60/50/40m, 90 arrows)")
        case .waField24:
            return L10n.tr("WA Field — 24 мишени (72 стрелы)", "WA Field — 24 Targets (72 arrows)")
        case .individualMatchPlay:
            return L10n.tr("Спарринг 1×1 (5 серий × 3 стрелы)", "Individual Match Play (5 × 3)")
        case .teamMatchPlay:
            return L10n.tr("Командный матч (4 серии × 6)", "Team Match Play (4 × 6)")
        case .mixedTeamMatchPlay:
            return L10n.tr("Микст-матч (4 серии × 4)", "Mixed Team Match Play (4 × 4)")
        }
    }

    public var isIndoor: Bool {
        switch self {
        case .wa18m_60arrows, .wa18m_30arrows, .wa25m_60arrows, .waIndoorCombined120, .vegas300:
            return true
        default:
            return false
        }
    }

    public var defaultRuleset: ScoringRuleset {
        switch self {
        case .vegas300:
            return .vegas300
        case .waField24:
            return .waField
        default:
            return .waStandard
        }
    }

    /// Этапы упражнения (для многодистанционных FITA 1440 / WA 900 / Indoor Combined и полудистанций 30+30 / 36+36)
    public var stages: [RoundStage] {
        switch self {
        case .wa18m_60arrows:
            return [
                RoundStage(stageIndex: 0, titleRu: "Дистанция 1 (18м • 1–10 серии)", titleEn: "Half 1 (18m • Ends 1–10)", distanceMeters: 18, targetFace: .wa40_triple_vertical, endsCount: 10, arrowsPerEnd: 3),
                RoundStage(stageIndex: 1, titleRu: "Дистанция 2 (18м • 11–20 серии)", titleEn: "Half 2 (18m • Ends 11–20)", distanceMeters: 18, targetFace: .wa40_triple_vertical, endsCount: 10, arrowsPerEnd: 3)
            ]
        case .wa18m_30arrows:
            return [
                RoundStage(stageIndex: 0, titleRu: "18м Зал (30 стрел)", titleEn: "18m Indoor (30 arrows)", distanceMeters: 18, targetFace: .wa40_triple_vertical, endsCount: 10, arrowsPerEnd: 3)
            ]
        case .wa25m_60arrows:
            return [
                RoundStage(stageIndex: 0, titleRu: "Дистанция 1 (25м • 1–10 серии)", titleEn: "Half 1 (25m • Ends 1–10)", distanceMeters: 25, targetFace: .wa60_triple_vertical, endsCount: 10, arrowsPerEnd: 3),
                RoundStage(stageIndex: 1, titleRu: "Дистанция 2 (25м • 11–20 серии)", titleEn: "Half 2 (25m • Ends 11–20)", distanceMeters: 25, targetFace: .wa60_triple_vertical, endsCount: 10, arrowsPerEnd: 3)
            ]
        case .waIndoorCombined120:
            return [
                RoundStage(stageIndex: 0, titleRu: "Этап 1: 25м (60 стрел, WA 60см)", titleEn: "Stage 1: 25m (60 arr, WA 60cm)", distanceMeters: 25, targetFace: .wa60_triple_vertical, endsCount: 20, arrowsPerEnd: 3),
                RoundStage(stageIndex: 1, titleRu: "Этап 2: 18м (60 стрел, WA 40см)", titleEn: "Stage 2: 18m (60 arr, WA 40cm)", distanceMeters: 18, targetFace: .wa40_triple_vertical, endsCount: 20, arrowsPerEnd: 3)
            ]
        case .vegas300:
            return [
                RoundStage(stageIndex: 0, titleRu: "Vegas 300 (18м • 10 серий)", titleEn: "Vegas 300 (18m • 10 ends)", distanceMeters: 18, targetFace: .wa40_triple_triangular, endsCount: 10, arrowsPerEnd: 3)
            ]
        case .wa720_70m:
            return [
                RoundStage(stageIndex: 0, titleRu: "70м — Первая половина (36 стрел)", titleEn: "70m — First Half (36 arrows)", distanceMeters: 70, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "70м — Вторая половина (36 стрел)", titleEn: "70m — Second Half (36 arrows)", distanceMeters: 70, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa720_60m:
            return [
                RoundStage(stageIndex: 0, titleRu: "60м — Первая половина (36 стрел)", titleEn: "60m — First Half (36 arrows)", distanceMeters: 60, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "60м — Вторая половина (36 стрел)", titleEn: "60m — Second Half (36 arrows)", distanceMeters: 60, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa720_50m:
            return [
                RoundStage(stageIndex: 0, titleRu: "50м — Первая половина (36 стрел)", titleEn: "50m — First Half (36 arrows)", distanceMeters: 50, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "50м — Вторая половина (36 стрел)", titleEn: "50m — Second Half (36 arrows)", distanceMeters: 50, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa720_50m_barebow:
            return [
                RoundStage(stageIndex: 0, titleRu: "50м Баребоу — 1-я половина (36 стрел)", titleEn: "50m Barebow — Half 1 (36 arrows)", distanceMeters: 50, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "50м Баребоу — 2-я половина (36 стрел)", titleEn: "50m Barebow — Half 2 (36 arrows)", distanceMeters: 50, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa1440_men:
            return [
                RoundStage(stageIndex: 0, titleRu: "90 м (122 см • 36 стрел)", titleEn: "90m (122cm • 36 arrows)", distanceMeters: 90, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "70 м (122 см • 36 стрел)", titleEn: "70m (122cm • 36 arrows)", distanceMeters: 70, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 2, titleRu: "50 м (80 см • 36 стрел)", titleEn: "50m (80cm • 36 arrows)", distanceMeters: 50, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 3, titleRu: "30 м (80 см • 36 стрел)", titleEn: "30m (80cm • 36 arrows)", distanceMeters: 30, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa1440_women:
            return [
                RoundStage(stageIndex: 0, titleRu: "70 м (122 см • 36 стрел)", titleEn: "70m (122cm • 36 arrows)", distanceMeters: 70, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "60 м (122 см • 36 стрел)", titleEn: "60m (122cm • 36 arrows)", distanceMeters: 60, targetFace: .wa122, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 2, titleRu: "50 м (80 см • 36 стрел)", titleEn: "50m (80cm • 36 arrows)", distanceMeters: 50, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6),
                RoundStage(stageIndex: 3, titleRu: "30 м (80 см • 36 стрел)", titleEn: "30m (80cm • 36 arrows)", distanceMeters: 30, targetFace: .wa80_6ring, endsCount: 6, arrowsPerEnd: 6)
            ]
        case .wa900:
            return [
                RoundStage(stageIndex: 0, titleRu: "60 м (122 см • 30 стрел)", titleEn: "60m (122cm • 30 arrows)", distanceMeters: 60, targetFace: .wa122, endsCount: 5, arrowsPerEnd: 6),
                RoundStage(stageIndex: 1, titleRu: "50 м (122 см • 30 стрел)", titleEn: "50m (122cm • 30 arrows)", distanceMeters: 50, targetFace: .wa122, endsCount: 5, arrowsPerEnd: 6),
                RoundStage(stageIndex: 2, titleRu: "40 м (122 см • 30 стрел)", titleEn: "40m (122cm • 30 arrows)", distanceMeters: 40, targetFace: .wa122, endsCount: 5, arrowsPerEnd: 6)
            ]
        case .waField24:
            return [
                RoundStage(stageIndex: 0, titleRu: "Рубежи 1–12 (Немаркированные / Поле)", titleEn: "Targets 1–12 (Field Course)", distanceMeters: 35, targetFace: .waField, endsCount: 12, arrowsPerEnd: 3),
                RoundStage(stageIndex: 1, titleRu: "Рубежи 13–24 (Маркированные / Поле)", titleEn: "Targets 13–24 (Field Course)", distanceMeters: 40, targetFace: .waField, endsCount: 12, arrowsPerEnd: 3)
            ]
        case .individualMatchPlay:
            return [
                RoundStage(stageIndex: 0, titleRu: "Спарринг (5 серий × 3)", titleEn: "Match Play (5 ends × 3)", distanceMeters: 70, targetFace: .wa122, endsCount: 5, arrowsPerEnd: 3)
            ]
        case .teamMatchPlay:
            return [
                RoundStage(stageIndex: 0, titleRu: "Командный матч (4 × 6)", titleEn: "Team Match (4 × 6)", distanceMeters: 70, targetFace: .wa122, endsCount: 4, arrowsPerEnd: 6)
            ]
        case .mixedTeamMatchPlay:
            return [
                RoundStage(stageIndex: 0, titleRu: "Микст (4 × 4)", titleEn: "Mixed Team (4 × 4)", distanceMeters: 70, targetFace: .wa122, endsCount: 4, arrowsPerEnd: 4)
            ]
        case .customPractice:
            return []
        }
    }

    /// Имеет ли упражнение фиксированный официальный лимит серий
    public var hasFixedEndLimit: Bool {
        self != .customPractice
    }

    /// Количество стрел в одной серии
    public var arrowsPerEnd: Int {
        if let first = stages.first {
            return first.arrowsPerEnd
        }
        return 3
    }

    /// Общее количество серий в раунде
    public var totalEnds: Int {
        let sum = stages.reduce(0) { $0 + $1.endsCount }
        return sum > 0 ? sum : 10
    }

    /// Общее количество стрел в официальном раунде
    public var totalArrows: Int {
        stages.reduce(0) { $0 + $1.totalArrows }
    }

    /// Максимально возможная сумма очков в упражнении
    public var maxPossibleScore: Int {
        let maxPerArrow = (defaultRuleset == .waField) ? 6 : 10
        return totalArrows * maxPerArrow
    }

    /// Начальная дистанция раунда
    public var initialDistanceMeters: Double {
        stages.first?.distanceMeters ?? 18.0
    }

    /// Стандартная начальная мишень для упражнения
    public var defaultTargetFace: TargetFace {
        stages.first?.targetFace ?? .wa40_single
    }

    /// Определяет активный этап упражнения по номеру серии (1-indexed)
    public func stage(forEndNumber endNumber: Int) -> RoundStage? {
        guard !stages.isEmpty else { return nil }
        var accumulated = 0
        for st in stages {
            accumulated += st.endsCount
            if endNumber <= accumulated {
                return st
            }
        }
        return stages.last
    }
}
