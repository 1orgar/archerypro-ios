import Foundation

/// Движок правил подсчета очков и тай-брейков World Archery (WA / FITA)
public struct ArcheryRulesEngine: Sendable {

    /// Полная оценка попадания с флагами внутренней десятки (Inner-10 / X) и касания линии (Line-cutter)
    public struct HitEvaluation: Sendable, Equatable {
        public let score: ScoreValue
        public let isInnerTen: Bool
        public let isLineCutter: Bool

        public init(score: ScoreValue, isInnerTen: Bool, isLineCutter: Bool) {
            self.score = score
            self.isInnerTen = isInnerTen
            self.isLineCutter = isLineCutter
        }
    }

    /// Детальный расчет очка, касания габаритной линии и внутренней 10-ки по физическому расстоянию от центра (мм)
    public static func evaluateHitDetailed(
        distanceFromCenterMm: Double,
        targetFace: TargetFace,
        division: BowDivision,
        isIndoor: Bool,
        arrowDiameterMm: Double = 9.3,
        ruleset: ScoringRuleset = .waStandard
    ) -> HitEvaluation {
        let clampedDiameter = max(0.0, min(arrowDiameterMm, 9.3))
        let halfArrow = clampedDiameter / 2.0
        let effectiveDistance = max(0.0, distanceFromCenterMm - halfArrow)
        let centerScore = evaluateRawRadius(
            effectiveDistance: distanceFromCenterMm,
            targetFace: targetFace,
            division: division,
            isIndoor: isIndoor,
            ruleset: ruleset
        )
        let edgeScore = evaluateRawRadius(
            effectiveDistance: effectiveDistance,
            targetFace: targetFace,
            division: division,
            isIndoor: isIndoor,
            ruleset: ruleset
        )
        let isInner = effectiveDistance <= targetFace.xRingRadiusMillimeters
        let isCutter = (edgeScore > centerScore)
        return HitEvaluation(score: edgeScore, isInnerTen: isInner, isLineCutter: isCutter)
    }

    /// Расчет значения очка по физическому расстоянию попадания от центра мишени (в мм)
    public static func evaluateScore(
        distanceFromCenterMm: Double,
        targetFace: TargetFace,
        division: BowDivision,
        isIndoor: Bool,
        arrowDiameterMm: Double = 9.3,
        ruleset: ScoringRuleset = .waStandard
    ) -> ScoreValue {
        return evaluateHitDetailed(
            distanceFromCenterMm: distanceFromCenterMm,
            targetFace: targetFace,
            division: division,
            isIndoor: isIndoor,
            arrowDiameterMm: arrowDiameterMm,
            ruleset: ruleset
        ).score
    }

    private static func evaluateRawRadius(
        effectiveDistance: Double,
        targetFace: TargetFace,
        division: BowDivision,
        isIndoor: Bool,
        ruleset: ScoringRuleset
    ) -> ScoreValue {
        // Специальная полевая мишень WA Field (6-5-4-3-2-1)
        if targetFace == .waField || ruleset == .waField {
            if effectiveDistance <= targetFace.xRingRadiusMillimeters {
                return .six
            }
            if effectiveDistance <= targetFace.tenRingRadiusMillimeters {
                return .five
            }
            for fieldScore in (1...4).reversed() {
                let mult = Double(6 - fieldScore) // 4->2, 3->3, 2->4, 1->5
                let radius = targetFace.ringStepMillimeters * mult
                if effectiveDistance <= radius {
                    return ScoreValue(rawValue: "\(fieldScore)") ?? .miss
                }
            }
            return .miss
        }

        // Формат Vegas 300: внутренний круг = X (10 очков + X), большой золотой круг = 10 для ВСЕХ дивизионов
        if ruleset == .vegas300 {
            if effectiveDistance <= targetFace.xRingRadiusMillimeters {
                return .x
            }
            if effectiveDistance <= targetFace.tenRingRadiusMillimeters {
                return .ten
            }
            for ring in (targetFace.minimumRingScore...9).reversed() {
                let ringMultiplier = Double(11 - ring)
                let ringRadius = targetFace.ringStepMillimeters * ringMultiplier
                if effectiveDistance <= ringRadius {
                    return ScoreValue(rawValue: "\(ring)") ?? .miss
                }
            }
            return .miss
        }

        // Стандарт World Archery (FITA)
        if effectiveDistance <= targetFace.xRingRadiusMillimeters {
            // В зальной стрельбе (Indoor WA) X не выделяется как отдельное очко в протоколе (максимум 10)
            return isIndoor ? .ten : .x
        }

        // Специфика блочного лука в зале (Indoor Compound 18м и 25м):
        // 10-ка считается только во внутреннем малом кольце, внешнее кольцо 10-ки считается как 9
        if division == .compound && isIndoor {
            if effectiveDistance <= targetFace.tenRingRadiusMillimeters {
                return .nine
            }
        } else {
            if effectiveDistance <= targetFace.tenRingRadiusMillimeters {
                return .ten
            }
        }

        for ring in (targetFace.minimumRingScore...9).reversed() {
            let ringMultiplier = Double(11 - ring)
            let ringRadius = targetFace.ringStepMillimeters * ringMultiplier
            if effectiveDistance <= ringRadius {
                return ScoreValue(rawValue: "\(ring)") ?? .miss
            }
        }

        return .miss
    }

    /// Применение правил World Archery для многоточечных мишеней (Тройников - WA Rule 14.2.2):
    /// Если в один спот (мишень) попало более 1 стрелы, засчитывается только стрела с НАИМЕНЬШИМ очком.
    /// Все остальные (с более высокими очками) в этом же споте аннулируются и считаются как Miss (M).
    public static func applyMultiSpotRule(hits: [ArrowHit], targetFace: TargetFace) -> [(hit: ArrowHit, effectiveScore: ScoreValue, isPenalized: Bool)] {
        guard targetFace.isMultiSpot else {
            return hits.map { ($0, $0.score, false) }
        }

        var penalizedHitIds = Set<UUID>()
        let spotGroups = Dictionary(grouping: hits.filter { $0.spotIndex != nil }) { $0.spotIndex! }

        for (_, spotHits) in spotGroups where spotHits.count > 1 {
            let sortedByScoreAsc = spotHits.sorted { hit1, hit2 in
                if hit1.score.points != hit2.score.points {
                    return hit1.score.points < hit2.score.points
                }
                return hit1.timestamp < hit2.timestamp
            }
            for higherHit in sortedByScoreAsc.dropFirst() {
                penalizedHitIds.insert(higherHit.id)
            }
        }

        return hits.map { hit in
            if penalizedHitIds.contains(hit.id) {
                return (hit, .miss, true)
            } else {
                return (hit, hit.score, false)
            }
        }
    }

    /// Результат квалификационного зачета одного лучника
    public struct QualificationResult: Identifiable, Comparable, Sendable {
        public var id: UUID { participant.id }
        public var participant: ArcherParticipant
        public var totalScore: Int
        public var tensAndXCount: Int
        public var xCount: Int
        public var ninesCount: Int
        public var isIndoor: Bool
        public var rank: Int

        public init(
            participant: ArcherParticipant,
            totalScore: Int,
            tensAndXCount: Int,
            xCount: Int,
            ninesCount: Int = 0,
            isIndoor: Bool = false,
            rank: Int = 0
        ) {
            self.participant = participant
            self.totalScore = totalScore
            self.tensAndXCount = tensAndXCount
            self.xCount = xCount
            self.ninesCount = ninesCount
            self.isIndoor = isIndoor
            self.rank = rank
        }

        public func hasEqualScoringMetrics(to other: QualificationResult) -> Bool {
            if totalScore != other.totalScore || tensAndXCount != other.tensAndXCount {
                return false
            }
            if isIndoor || other.isIndoor {
                return ninesCount == other.ninesCount
            }
            return xCount == other.xCount
        }

        /// Правило ранжирования World Archery:
        /// - Улица (Outdoor): Score -> (10 + X) -> X
        /// - Зал (Indoor): Score -> 10s -> 9s
        public static func < (lhs: QualificationResult, rhs: QualificationResult) -> Bool {
            if lhs.totalScore != rhs.totalScore {
                return lhs.totalScore < rhs.totalScore
            }
            if lhs.tensAndXCount != rhs.tensAndXCount {
                return lhs.tensAndXCount < rhs.tensAndXCount
            }
            if lhs.isIndoor || rhs.isIndoor {
                return lhs.ninesCount < rhs.ninesCount
            }
            return lhs.xCount < rhs.xCount
        }
    }

    /// Ранжирование участников квалификации по официальным правилам World Archery (с учетом равных мест при полном равенстве)
    public static func rankQualification(results: [QualificationResult]) -> [QualificationResult] {
        let sorted = results.sorted(by: >)
        var ranked: [QualificationResult] = []
        for (index, item) in sorted.enumerated() {
            var rankedItem = item
            if index > 0, ranked[index - 1].hasEqualScoringMetrics(to: item) {
                rankedItem.rank = ranked[index - 1].rank
            } else {
                rankedItem.rank = index + 1
            }
            ranked.append(rankedItem)
        }
        return ranked
    }
}
