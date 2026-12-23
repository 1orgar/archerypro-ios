import Foundation

/// Спортивные разряды и звания ЕВСК (Стрельба из лука) + знаки отличия World Archery Target Award
public enum SportsRank: String, Codable, CaseIterable, Comparable, Sendable, Identifiable {
    case unranked = "unranked"
    case thirdClass = "III"
    case secondClass = "II"
    case firstClass = "I"
    case kms = "KMS"
    case ms = "MS"
    case msmk = "MSMK"

    public var id: String { rawValue }

    public var shortBadge: String {
        switch self {
        case .unranked: return "—"
        case .thirdClass: return L10n.tr("III разр.", "Class III")
        case .secondClass: return L10n.tr("II разр.", "Class II")
        case .firstClass: return L10n.tr("I разр.", "Class I")
        case .kms: return L10n.tr("КМС", "CMS")
        case .ms: return L10n.tr("МС", "MS")
        case .msmk: return L10n.tr("МСМК", "MSIC")
        }
    }

    public var fullTitle: String {
        switch self {
        case .unranked: return L10n.tr("Без разряда", "Unclassified")
        case .thirdClass: return L10n.tr("III спортивный разряд", "3rd Sports Class")
        case .secondClass: return L10n.tr("II спортивный разряд", "2nd Sports Class")
        case .firstClass: return L10n.tr("I спортивный разряд", "1st Sports Class")
        case .kms: return L10n.tr("Кандидат в мастера спорта (КМС)", "Candidate Master of Sport")
        case .ms: return L10n.tr("Мастер спорта (МС)", "Master of Sport")
        case .msmk: return L10n.tr("Мастер спорта международного класса (МСМК)", "International Master of Sport")
        }
    }

    private var sortOrder: Int {
        switch self {
        case .unranked: return 0
        case .thirdClass: return 1
        case .secondClass: return 2
        case .firstClass: return 3
        case .kms: return 4
        case .ms: return 5
        case .msmk: return 6
        }
    }

    public static func < (lhs: SportsRank, rhs: SportsRank) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

/// Результат оценки выполнения норматива ЕВСК и World Archery Target Award
public struct ClassificationEvaluation: Sendable, Equatable {
    public let achievedRank: SportsRank
    public let nextRank: SportsRank?
    public let nextRankTargetScore: Int?
    public let pointsToNextRank: Int?
    public let waTargetAwardPin: String?

    public init(
        achievedRank: SportsRank,
        nextRank: SportsRank?,
        nextRankTargetScore: Int?,
        pointsToNextRank: Int?,
        waTargetAwardPin: String?
    ) {
        self.achievedRank = achievedRank
        self.nextRank = nextRank
        self.nextRankTargetScore = nextRankTargetScore
        self.pointsToNextRank = pointsToNextRank
        self.waTargetAwardPin = waTargetAwardPin
    }
}

/// Калькулятор выполнения разрядных нормативов ЕВСК РФ и значков World Archery Target Awards
public struct SportsClassificationEngine: Sendable {

    /// Оценивает результат завершенного официального раунда
    public static func evaluate(
        roundType: RoundType,
        division: BowDivision,
        gender: Gender = .men,
        totalScore: Int,
        arrowsShot: Int
    ) -> ClassificationEvaluation? {
        guard roundType != .customPractice, roundType.totalArrows > 0 else { return nil }
        // Оцениваем только при отстреле >= 90% плановых стрел раунда
        guard arrowsShot >= Int(Double(roundType.totalArrows) * 0.9) else { return nil }

        let thresholds = normTable(for: roundType, division: division, gender: gender)
        guard !thresholds.isEmpty else { return nil }

        let sortedAsc = thresholds.sorted { $0.rank < $1.rank }
        var achieved: SportsRank = .unranked
        var nextEntry: (rank: SportsRank, score: Int)? = nil

        for entry in sortedAsc {
            if totalScore >= entry.score {
                achieved = entry.rank
            } else if nextEntry == nil {
                nextEntry = entry
            }
        }

        let waPin = evaluateWATargetPin(roundType: roundType, totalScore: totalScore)
        let deficit = nextEntry.map { max(0, $0.score - totalScore) }

        return ClassificationEvaluation(
            achievedRank: achieved,
            nextRank: nextEntry?.rank,
            nextRankTargetScore: nextEntry?.score,
            pointsToNextRank: deficit,
            waTargetAwardPin: waPin
        )
    }

    private static func evaluateWATargetPin(roundType: RoundType, totalScore: Int) -> String? {
        switch roundType {
        case .wa720_70m, .wa720_60m, .wa720_50m, .wa720_50m_barebow:
            if totalScore >= 675 { return "WA Purple Star (675+)" }
            if totalScore >= 650 { return "WA Gold Star (650+)" }
            if totalScore >= 600 { return "WA Red Star (600+)" }
            if totalScore >= 550 { return "WA Blue Star (550+)" }
            if totalScore >= 500 { return "WA Black Star (500+)" }
            return nil
        case .wa18m_60arrows, .wa25m_60arrows:
            if totalScore >= 585 { return "WA Indoor Purple Pin (585+)" }
            if totalScore >= 575 { return "WA Indoor Gold Pin (575+)" }
            if totalScore >= 550 { return "WA Indoor Red Pin (550+)" }
            if totalScore >= 525 { return "WA Indoor Blue Pin (525+)" }
            if totalScore >= 500 { return "WA Indoor Black Pin (500+)" }
            return nil
        default:
            return nil
        }
    }

    /// Ориентировочные зачетные нормативы ЕВСК (Мужчины / Женщины по основным упражнениям WA)
    private static func normTable(for round: RoundType, division: BowDivision, gender: Gender) -> [(rank: SportsRank, score: Int)] {
        let isWomen = (gender == .women)

        switch (round, division) {
        // Зимний зал 18м (60 стрел, макс. 600)
        case (.wa18m_60arrows, .recurve), (.wa25m_60arrows, .recurve):
            return isWomen
                ? [(.thirdClass, 470), (.secondClass, 505), (.firstClass, 535), (.kms, 556), (.ms, 570), (.msmk, 583)]
                : [(.thirdClass, 480), (.secondClass, 515), (.firstClass, 545), (.kms, 566), (.ms, 578), (.msmk, 589)]

        case (.wa18m_60arrows, .compound), (.wa25m_60arrows, .compound):
            return isWomen
                ? [(.thirdClass, 510), (.secondClass, 535), (.firstClass, 555), (.kms, 568), (.ms, 577), (.msmk, 586)]
                : [(.thirdClass, 520), (.secondClass, 545), (.firstClass, 563), (.kms, 575), (.ms, 584), (.msmk, 592)]

        case (.wa18m_60arrows, .barebow), (.wa25m_60arrows, .barebow):
            return isWomen
                ? [(.thirdClass, 370), (.secondClass, 415), (.firstClass, 455), (.kms, 490), (.ms, 518)]
                : [(.thirdClass, 390), (.secondClass, 435), (.firstClass, 475), (.kms, 508), (.ms, 534)]

        // Зал 18м половина (30 стрел, макс. 300) / Vegas 300
        case (.wa18m_30arrows, .recurve), (.vegas300, .recurve):
            return [(.thirdClass, 240), (.secondClass, 258), (.firstClass, 273), (.kms, 283), (.ms, 289)]
        case (.wa18m_30arrows, .compound), (.vegas300, .compound):
            return [(.thirdClass, 260), (.secondClass, 273), (.firstClass, 282), (.kms, 288), (.ms, 293)]

        // Улица WA 720 — 70м Классический лук (72 стрелы, макс. 720)
        case (.wa720_70m, .recurve), (.wa720_60m, .recurve):
            return isWomen
                ? [(.thirdClass, 500), (.secondClass, 545), (.firstClass, 585), (.kms, 616), (.ms, 638), (.msmk, 660)]
                : [(.thirdClass, 515), (.secondClass, 560), (.firstClass, 600), (.kms, 630), (.ms, 652), (.msmk, 672)]

        // Улица WA 720 — 50м Блочный лук (72 стрелы, макс. 720)
        case (.wa720_50m, .compound):
            return isWomen
                ? [(.thirdClass, 590), (.secondClass, 620), (.firstClass, 648), (.kms, 668), (.ms, 684), (.msmk, 697)]
                : [(.thirdClass, 605), (.secondClass, 635), (.firstClass, 660), (.kms, 680), (.ms, 695), (.msmk, 706)]

        // Улица WA 720 — 50м Баребоу (72 стрелы, макс. 720)
        case (.wa720_50m_barebow, .barebow), (.wa720_50m, .barebow):
            return isWomen
                ? [(.thirdClass, 430), (.secondClass, 480), (.firstClass, 530), (.kms, 575), (.ms, 610)]
                : [(.thirdClass, 455), (.secondClass, 505), (.firstClass, 555), (.kms, 595), (.ms, 630)]

        // Классический круг FITA / WA 1440 (144 стрелы, макс. 1440)
        case (.wa1440_men, .recurve):
            return [(.thirdClass, 1020), (.secondClass, 1110), (.firstClass, 1190), (.kms, 1255), (.ms, 1300), (.msmk, 1340)]
        case (.wa1440_women, .recurve):
            return [(.thirdClass, 1010), (.secondClass, 1100), (.firstClass, 1180), (.kms, 1245), (.ms, 1295), (.msmk, 1338)]
        case (.wa1440_men, .compound), (.wa1440_women, .compound):
            return [(.thirdClass, 1230), (.secondClass, 1280), (.firstClass, 1325), (.kms, 1358), (.ms, 1384), (.msmk, 1404)]

        default:
            return []
        }
    }
}
