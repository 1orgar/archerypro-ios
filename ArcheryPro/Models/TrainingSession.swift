import Foundation
import SwiftData
import ArcheryCore

// MARK: - Training Session Model
@Model
public final class TrainingSession {
    public var id: UUID = UUID()
    public var date: Date = Date()
    public var title: String = L10n.isEnglish ? "Training Session" : "Тренировочная сессия"
    public var notes: String = ""
    public var divisionRaw: String = BowDivision.recurve.rawValue
    public var targetFaceRaw: String = TargetFace.wa122.rawValue
    public var roundTypeRaw: String? = RoundType.customPractice.rawValue
    public var scoringRulesetRaw: String? = ScoringRuleset.waStandard.rawValue
    public var trackInnerXInIndoor: Bool? = true
    public var distanceMeters: Double = 70.0
    public var isIndoor: Bool = false
    public var arrowsPerEnd: Int = 6
    public var weatherConditions: String? = nil
    public var isCompleted: Bool? = false
    public var completedAt: Date? = nil
    public var isArchived: Bool? = false
    public var archivedAt: Date? = nil
    public var elapsedDurationSeconds: Double? = nil
    public var walkingDistanceMeters: Double? = nil
    public var isSavedToHealthKit: Bool? = false
    
    public var isSessionCompleted: Bool {
        get { isCompleted ?? false }
        set { isCompleted = newValue }
    }
    
    public var isSessionArchived: Bool {
        get { isArchived ?? false }
        set { isArchived = newValue }
    }

    public var hasHealthKitRecord: Bool {
        get { isSavedToHealthKit ?? false }
        set { isSavedToHealthKit = newValue }
    }
    
    @Relationship(deleteRule: .cascade, inverse: \SessionEnd.session)
    public var ends: [SessionEnd]? = []
    
    public var endsList: [SessionEnd] {
        get { ends ?? [] }
        set { ends = newValue }
    }

    @Relationship(deleteRule: .cascade, inverse: \PersistedShotBiomechanics.session)
    public var biomechanicsShots: [PersistedShotBiomechanics]? = []

    public var biomechanicsShotsList: [PersistedShotBiomechanics] {
        get { (biomechanicsShots ?? []).sorted { $0.shotNumber < $1.shotNumber } }
        set { biomechanicsShots = newValue }
    }
    
    @Relationship(deleteRule: .nullify)
    public var bow: BowEquipment?
    
    @Relationship(deleteRule: .nullify)
    public var arrowSet: ArrowSet?
    
    @Relationship(deleteRule: .nullify)
    public var location: ArcheryLocation?
    
    public var bowNameSnapshot: String?
    public var arrowSetNameSnapshot: String?
    public var locationNameSnapshot: String?
    
    @Attribute(.externalStorage) public var photoData1: Data?
    @Attribute(.externalStorage) public var photoData2: Data?
    @Attribute(.externalStorage) public var photoData3: Data?
    
    public var photos: [Data] {
        [photoData1, photoData2, photoData3].compactMap { $0 }
    }
    
    @discardableResult
    public func addPhoto(_ data: Data) -> Bool {
        if photoData1 == nil {
            photoData1 = data
            return true
        } else if photoData2 == nil {
            photoData2 = data
            return true
        } else if photoData3 == nil {
            photoData3 = data
            return true
        }
        return false
    }
    
    public func removePhoto(at index: Int) {
        var current = photos
        guard index >= 0 && index < current.count else { return }
        current.remove(at: index)
        photoData1 = current.indices.contains(0) ? current[0] : nil
        photoData2 = current.indices.contains(1) ? current[1] : nil
        photoData3 = current.indices.contains(2) ? current[2] : nil
    }
    
    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        title: String = L10n.isEnglish ? "Training Session" : "Тренировочная сессия",
        notes: String = "",
        division: BowDivision = .recurve,
        targetFace: TargetFace = .wa122,
        roundType: RoundType = .customPractice,
        scoringRuleset: ScoringRuleset = .waStandard,
        trackInnerXInIndoor: Bool = true,
        distanceMeters: Double = 70.0,
        isIndoor: Bool = false,
        arrowsPerEnd: Int = 6,
        weatherConditions: String? = nil,
        isCompleted: Bool? = false,
        completedAt: Date? = nil,
        elapsedDurationSeconds: Double? = nil,
        walkingDistanceMeters: Double? = nil,
        isSavedToHealthKit: Bool? = false,
        bow: BowEquipment? = nil,
        arrowSet: ArrowSet? = nil,
        location: ArcheryLocation? = nil
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.notes = notes
        self.divisionRaw = division.rawValue
        self.targetFaceRaw = targetFace.rawValue
        self.roundTypeRaw = roundType.rawValue
        self.scoringRulesetRaw = scoringRuleset.rawValue
        self.trackInnerXInIndoor = trackInnerXInIndoor
        self.distanceMeters = distanceMeters
        self.isIndoor = isIndoor
        self.arrowsPerEnd = arrowsPerEnd
        self.weatherConditions = weatherConditions
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.elapsedDurationSeconds = elapsedDurationSeconds
        self.walkingDistanceMeters = walkingDistanceMeters
        self.isSavedToHealthKit = isSavedToHealthKit
        self.bow = bow
        self.arrowSet = arrowSet
        self.location = location
        self.bowNameSnapshot = bow?.name
        self.arrowSetNameSnapshot = arrowSet?.name
        self.locationNameSnapshot = location?.name
    }
    
    public var division: BowDivision {
        get { BowDivision(rawValue: divisionRaw) ?? .recurve }
        set { divisionRaw = newValue.rawValue }
    }
    
    public var targetFace: TargetFace {
        get { TargetFace(rawValue: targetFaceRaw) ?? .wa122 }
        set { targetFaceRaw = newValue.rawValue }
    }

    public var roundType: RoundType {
        get { roundTypeRaw.flatMap { RoundType(rawValue: $0) } ?? .customPractice }
        set { roundTypeRaw = newValue.rawValue }
    }

    public var scoringRuleset: ScoringRuleset {
        get {
            if let raw = scoringRulesetRaw, let rs = ScoringRuleset(rawValue: raw) {
                return rs
            }
            return targetFace == .waField ? .waField : roundType.defaultRuleset
        }
        set { scoringRulesetRaw = newValue.rawValue }
    }

    /// Активный этап для указанного номера серии (учитывает смену дистанций и мишеней в FITA 1440 / WA 900 / Indoor Combined)
    public func activeStage(forEndNumber endNumber: Int) -> RoundStage? {
        roundType.stage(forEndNumber: endNumber)
    }

    public func effectiveDistance(forEndNumber endNumber: Int) -> Double {
        activeStage(forEndNumber: endNumber)?.distanceMeters ?? distanceMeters
    }

    public func effectiveTargetFace(forEndNumber endNumber: Int) -> TargetFace {
        activeStage(forEndNumber: endNumber)?.targetFace ?? targetFace
    }

    /// Подитоги по дистанциям/половинам официального упражнения (30+30 в зале, 36+36 в WA 720, 4 дистанции в FITA 1440)
    public var stageSubtotals: [(stage: RoundStage, score: Int, arrows: Int, tens: Int)] {
        let stages = roundType.stages
        guard !stages.isEmpty else { return [] }
        let sortedEnds = endsList.sorted { $0.endNumber < $1.endNumber }
        var cursor = 0
        var results: [(RoundStage, Int, Int, Int)] = []
        for st in stages {
            let slice = sortedEnds.filter { $0.endNumber > cursor && $0.endNumber <= cursor + st.endsCount }
            cursor += st.endsCount
            let sc = slice.reduce(0) { $0 + $1.totalScore }
            let arr = slice.reduce(0) { $0 + $1.hitsList.count }
            let tns = slice.reduce(0) { $0 + $1.tensCount }
            if arr > 0 {
                results.append((st, sc, arr, tns))
            }
        }
        return results
    }

    /// Оценка выполнения спортивного разряда ЕВСК РФ и значка World Archery Target Award
    public var classificationEvaluation: ClassificationEvaluation? {
        SportsClassificationEngine.evaluate(
            roundType: roundType,
            division: division,
            gender: .men,
            totalScore: totalScore,
            arrowsShot: totalArrowsCount
        )
    }
    
    public var totalScore: Int {
        endsList.reduce(0) { $0 + $1.totalScore }
    }

    public var maxPossibleScorePerArrow: Int {
        switch scoringRuleset {
        case .waField: return 6
        case .wa3D: return 11
        case .waStandard, .vegas300: return 10
        }
    }
    
    public var tensCount: Int {
        endsList.reduce(0) { $0 + $1.tensCount }
    }
    
    public var xCount: Int {
        endsList.reduce(0) { $0 + $1.xCount }
    }

    /// Количество попаданий во внутреннюю десятку (Inner-10 / чистый крест в зале и на улице)
    public var innerTenCount: Int {
        effectiveAllHits.filter { $0.isInnerTen || $0.score == .x }.count
    }
    
    public var totalArrowsCount: Int {
        endsList.reduce(0) { $0 + $1.hitsList.count }
    }
    
    public var averageArrowScore: Double {
        let count = totalArrowsCount
        guard count > 0 else { return 0.0 }
        return Double(totalScore) / Double(count)
    }
    
    public var allHits: [ArrowHit] {
        endsList.sorted { $0.endNumber < $1.endNumber }.flatMap {
            $0.hitsList.sorted { $0.orderIndex < $1.orderIndex }.map { $0.toDomainHit() }
        }
    }

    /// Попадания с учетом правил WA 14.2.2 для тройников (штрафные стрелы конвертированы в Miss)
    public var effectiveAllHits: [ArrowHit] {
        endsList.sorted { $0.endNumber < $1.endNumber }.flatMap { end in
            end.effectiveHits.map { item in
                var domain = item.hit.toDomainHit()
                domain.score = item.score
                return domain
            }
        }
    }

    /// Оценка пройденной пешком дистанции к щитам за тренировку (в метрах)
    public var effectiveWalkingDistanceMeters: Double {
        if let recorded = walkingDistanceMeters, recorded > 10 {
            return recorded
        }
        let nonEmptyEnds = endsList.filter { !$0.hitsList.isEmpty }
        guard !nonEmptyEnds.isEmpty else { return 0 }
        return nonEmptyEnds.reduce(0.0) { $0 + 2.0 * effectiveDistance(forEndNumber: $1.endNumber) }
    }
    
    /// Частотное распределение попаданий по очкам (для графика)
    public var scoreDistribution: [ScoreValue: Int] {
        var dist: [ScoreValue: Int] = [:]
        for end in endsList {
            for (_, effScore, _) in end.effectiveHits {
                dist[effScore, default: 0] += 1
            }
        }
        return dist
    }

    /// Оценка реальной длительности стрельбы (без многосуточного простоя черновика)
    public var estimatedActiveDurationSeconds: TimeInterval {
        if let recorded = elapsedDurationSeconds, recorded > 0 {
            return recorded
        }
        let allTimestamps = endsList.map { $0.timestamp }.sorted()
        if let first = allTimestamps.first, let last = allTimestamps.last, last > first {
            let span = last.timeIntervalSince(first) + 180.0
            if span <= 6 * 3600 {
                return max(60.0, span)
            }
        }
        if let end = completedAt {
            let wallSpan = end.timeIntervalSince(date)
            if wallSpan > 0 && wallSpan <= 4 * 3600 {
                return max(60.0, wallSpan)
            }
        }
        return max(300.0, Double(totalArrowsCount) * 45.0)
    }

    public var domainBiomechanicsShots: [ShotBiomechanics] {
        let shots = biomechanicsShotsList.map { $0.toDomain() }
        // Дополнительно обогащаем очками по номеру серии/порядку, если на часах ввод очков шел после серии
        let flatHits = effectiveAllHits
        return shots.enumerated().map { idx, s in
            var copy = s
            if copy.score == nil && flatHits.indices.contains(idx) {
                copy.score = flatHits[idx].score
            }
            return copy
        }
    }

    public var biomechanicsInsights: BiomechanicsDSP.SessionBiomechanicsInsights? {
        BiomechanicsDSP.analyzeSessionInsights(shots: domainBiomechanicsShots)
    }

    public var averageStabilityScore: Double? {
        let shots = biomechanicsShotsList
        guard !shots.isEmpty else { return nil }
        return shots.reduce(0.0) { $0 + $1.stabilityScore } / Double(shots.count)
    }

    public var averageAimDurationSeconds: Double? {
        let shots = biomechanicsShotsList.filter { $0.aimDuration > 0 }
        guard !shots.isEmpty else { return nil }
        return shots.reduce(0.0) { $0 + $1.aimDuration } / Double(shots.count)
    }

    public var averageShotHeartRateBpm: Double? {
        let hrs = biomechanicsShotsList.compactMap { $0.heartRateBpm }.filter { $0 > 0 }
        guard !hrs.isEmpty else { return nil }
        return hrs.reduce(0.0, +) / Double(hrs.count)
    }
}

// MARK: - Session End Model
@Model
public final class SessionEnd {
    public var id: UUID = UUID()
    public var endNumber: Int = 1
    public var timestamp: Date = Date()
    public var session: TrainingSession? = nil
    
    @Relationship(deleteRule: .cascade, inverse: \PersistedArrowHit.end)
    public var hits: [PersistedArrowHit]? = []
    
    public var hitsList: [PersistedArrowHit] {
        get { hits ?? [] }
        set { hits = newValue }
    }
    
    public init(id: UUID = UUID(), endNumber: Int = 1, timestamp: Date = Date(), session: TrainingSession? = nil) {
        self.id = id
        self.endNumber = endNumber
        self.timestamp = timestamp
        self.session = session
    }

    public var resolvedTargetFace: TargetFace {
        session?.effectiveTargetFace(forEndNumber: endNumber) ?? session?.targetFace ?? .wa122
    }
    
    public var effectiveHits: [(hit: PersistedArrowHit, score: ScoreValue, isPenalized: Bool)] {
        let sorted = hitsList.sorted { $0.orderIndex < $1.orderIndex }
        let face = resolvedTargetFace
        guard face.isMultiSpot else {
            return sorted.map { ($0, $0.scoreValue, false) }
        }
        
        let domainHits = sorted.map { $0.toDomainHit() }
        let evaluated = ArcheryRulesEngine.applyMultiSpotRule(hits: domainHits, targetFace: face)
        
        return zip(sorted, evaluated).map { ($0.0, $0.1.effectiveScore, $0.1.isPenalized) }
    }
    
    public var totalScore: Int {
        let ruleset = session?.scoringRuleset ?? .waStandard
        return effectiveHits.reduce(0) { $0 + ruleset.points(for: $1.score) }
    }
    
    public var tensCount: Int {
        let ruleset = session?.scoringRuleset ?? .waStandard
        if ruleset == .waField {
            return effectiveHits.filter { $0.score == .six || $0.score == .five }.count
        }
        return effectiveHits.filter { $0.score == .ten || $0.score == .x }.count
    }
    
    public var xCount: Int {
        let ruleset = session?.scoringRuleset ?? .waStandard
        if ruleset == .waField {
            return effectiveHits.filter { $0.score == .six }.count
        }
        return effectiveHits.filter { $0.score == .x || ($0.hit.isInnerTen == true && session?.trackInnerXInIndoor == true && session?.isIndoor == true && !$0.isPenalized) }.count
    }
}

// MARK: - Persisted Arrow Hit Model
@Model
public final class PersistedArrowHit {
    public var id: UUID = UUID()
    public var scoreRaw: String = ScoreValue.miss.rawValue
    public var normalizedX: Double? = nil
    public var normalizedY: Double? = nil
    public var distanceToCenterMm: Double? = nil
    public var spotIndex: Int? = nil
    public var arrowNumber: Int? = nil
    public var isInnerTen: Bool? = false
    public var specialFlagRaw: String? = nil
    public var orderIndex: Int = 0
    public var end: SessionEnd? = nil
    
    public init(
        id: UUID = UUID(),
        scoreValue: ScoreValue = .miss,
        normalizedX: Double? = nil,
        normalizedY: Double? = nil,
        distanceToCenterMm: Double? = nil,
        spotIndex: Int? = nil,
        arrowNumber: Int? = nil,
        isInnerTen: Bool = false,
        specialFlag: ArrowSpecialFlag? = nil,
        orderIndex: Int = 0,
        end: SessionEnd? = nil
    ) {
        self.id = id
        self.scoreRaw = scoreValue.rawValue
        self.normalizedX = normalizedX
        self.normalizedY = normalizedY
        self.distanceToCenterMm = distanceToCenterMm
        self.spotIndex = spotIndex
        self.arrowNumber = arrowNumber
        self.isInnerTen = isInnerTen || scoreValue == .x
        self.specialFlagRaw = specialFlag?.rawValue
        self.orderIndex = orderIndex
        self.end = end
    }
    
    public var scoreValue: ScoreValue {
        get { ScoreValue(rawValue: scoreRaw) ?? .miss }
        set { scoreRaw = newValue.rawValue }
    }

    public var specialFlag: ArrowSpecialFlag? {
        get { specialFlagRaw.flatMap { ArrowSpecialFlag(rawValue: $0) } }
        set { specialFlagRaw = newValue?.rawValue }
    }
    
    public func toDomainHit() -> ArrowHit {
        ArrowHit(
            id: id,
            score: scoreValue,
            normalizedX: normalizedX,
            normalizedY: normalizedY,
            distanceToCenterMm: distanceToCenterMm,
            spotIndex: spotIndex,
            arrowNumber: arrowNumber,
            isInnerTen: isInnerTen ?? (scoreValue == .x),
            isLineCutter: specialFlag == .lineCutter,
            specialFlag: specialFlag
        )
    }
}

// MARK: - Persisted Shot Biomechanics Model (from Apple Watch CoreMotion + HealthKit)
@Model
public final class PersistedShotBiomechanics {
    public var id: UUID = UUID()
    public var shotNumber: Int = 1
    public var endNumber: Int? = nil
    public var timestamp: Date = Date()
    public var setupDuration: Double = 0.0
    public var drawDuration: Double = 0.0
    public var aimDuration: Double = 0.0
    public var followThroughDuration: Double = 0.0
    public var stabilityScore: Double = 0.0
    public var tremorVariance: Double = 0.0
    public var releaseRecoilPeakG: Double = 0.0
    public var heartRateBpm: Double? = nil
    public var scoreRaw: String? = nil

    // v1.3 SCATT-lite & Psychophysiology Extensions
    public var aimAngularRMSMoa: Double? = nil
    public var cantAngleDeg: Double? = nil
    public var preReleaseFlinchScore: Double? = nil
    public var techniqueTagRaw: String? = nil
    public var posturalSwayRatio: Double? = nil
    public var aimTraceJson: String? = nil
    public var heartRateDeltaBpm: Double? = nil

    public var session: TrainingSession? = nil

    public init(from domain: ShotBiomechanics, session: TrainingSession? = nil) {
        self.id = domain.id
        self.shotNumber = domain.shotNumber
        self.endNumber = domain.endNumber
        self.timestamp = domain.timestamp
        self.setupDuration = domain.setupDuration
        self.drawDuration = domain.drawDuration
        self.aimDuration = domain.aimDuration
        self.followThroughDuration = domain.followThroughDuration
        self.stabilityScore = domain.stabilityScore
        self.tremorVariance = domain.tremorVariance
        self.releaseRecoilPeakG = domain.releaseRecoilPeakG
        self.heartRateBpm = domain.heartRateBpm
        self.scoreRaw = domain.scoreRaw
        self.aimAngularRMSMoa = domain.aimAngularRMSMoa
        self.cantAngleDeg = domain.cantAngleDeg
        self.preReleaseFlinchScore = domain.preReleaseFlinchScore
        self.techniqueTagRaw = domain.techniqueTag?.rawValue
        self.posturalSwayRatio = domain.posturalSwayRatio
        if let trace = domain.aimTracePoints, !trace.isEmpty,
           let data = try? JSONEncoder().encode(trace),
           let str = String(data: data, encoding: .utf8) {
            self.aimTraceJson = str
        }
        self.heartRateDeltaBpm = domain.heartRateDeltaBpm
        self.session = session
    }

    public func toDomain() -> ShotBiomechanics {
        let decodedTrace: [AimTracePoint]? = {
            guard let json = aimTraceJson, let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode([AimTracePoint].self, from: data)
        }()
        return ShotBiomechanics(
            id: id,
            shotNumber: shotNumber,
            endNumber: endNumber,
            timestamp: timestamp,
            setupDuration: setupDuration,
            drawDuration: drawDuration,
            aimDuration: aimDuration,
            followThroughDuration: followThroughDuration,
            stabilityScore: stabilityScore,
            tremorVariance: tremorVariance,
            releaseRecoilPeakG: releaseRecoilPeakG,
            heartRateBpm: heartRateBpm,
            score: scoreRaw.flatMap { ScoreValue(rawValue: $0) },
            aimAngularRMSMoa: aimAngularRMSMoa,
            cantAngleDeg: cantAngleDeg,
            preReleaseFlinchScore: preReleaseFlinchScore,
            techniqueTag: techniqueTagRaw.flatMap { TechniqueDiagnosisTag(rawValue: $0) },
            posturalSwayRatio: posturalSwayRatio,
            aimTracePoints: decodedTrace,
            heartRateDeltaBpm: heartRateDeltaBpm
        )
    }
}
