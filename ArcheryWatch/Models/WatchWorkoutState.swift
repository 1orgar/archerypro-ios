import Foundation
import ArcheryCore

@Observable
public final class WatchWorkoutState {
    public var sessionId: UUID = UUID()
    public var sessionStartedAt: Date = Date()
    public var isScoreTrackingEnabled: Bool = true
    
    public var sessionTitle: String = ""
    public var locationId: UUID? = nil
    public var locationName: String = ""
    public var bowId: UUID? = nil
    public var bowName: String = ""
    public var arrowSetId: UUID? = nil
    public var arrowSetName: String = ""
    public var arrowDiameterMm: Double = 5.5
    public var bowDivision: BowDivision = .recurve
    public var isIndoor: Bool = true
    public var targetFace: TargetFace = .wa40_triple_vertical
    public var distanceMeters: Double = 18.0
    public var arrowsPerEnd: Int = 3
    
    public var currentEndNumber: Int = 1
    public var currentEndHits: [ScoreValue] = []
    public var currentEndDetailedHits: [ArrowHit] = []
    public var currentEndShots: [ShotBiomechanics] = []
    public var completedEnds: [[ScoreValue]] = []
    public var completedDetailedEnds: [[ArrowHit]] = []
    public var allSessionShots: [ShotBiomechanics] = []
    
    // Live metrics
    public var currentPhase: ShotPhase = .idle
    public var currentStabilityScore: Double = 90.0 // 0..100
    public var currentAimDuration: TimeInterval = 0.0
    public var currentHeartRate: Double = 0.0
    public var activeCalories: Double = 0.0
    public var walkingDistanceMeters: Double = 0.0
    public var elapsedTime: TimeInterval = 0.0
    
    public var isWorkoutActive: Bool = false
    public var isPaused: Bool = false

    private static let checkpointKey = "ArcheryWatchActiveWorkoutCheckpointV2"

    private struct CheckpointPayload: Codable {
        var sessionId: UUID
        var sessionStartedAt: Date
        var isScoreTrackingEnabled: Bool
        var sessionTitle: String
        var locationId: UUID?
        var locationName: String
        var bowId: UUID?
        var bowName: String
        var arrowSetId: UUID?
        var arrowSetName: String
        var arrowDiameterMm: Double
        var bowDivision: BowDivision
        var isIndoor: Bool
        var targetFace: TargetFace
        var distanceMeters: Double
        var arrowsPerEnd: Int
        var currentEndNumber: Int
        var currentEndHits: [ScoreValue]
        var currentEndDetailedHits: [ArrowHit]
        var currentEndShots: [ShotBiomechanics]
        var completedEnds: [[ScoreValue]]
        var completedDetailedEnds: [[ArrowHit]]
        var allSessionShots: [ShotBiomechanics]
        var elapsedTime: TimeInterval
        var walkingDistanceMeters: Double
        var isPaused: Bool
    }
    
    public init(
        isScoreTrackingEnabled: Bool = true,
        arrowsPerEnd: Int = 3,
        bowDivision: BowDivision = .recurve,
        targetFace: TargetFace = .wa40_triple_vertical,
        distanceMeters: Double = 18.0,
        isIndoor: Bool = true
    ) {
        self.isScoreTrackingEnabled = isScoreTrackingEnabled
        self.arrowsPerEnd = arrowsPerEnd
        self.bowDivision = bowDivision
        self.targetFace = targetFace
        self.distanceMeters = distanceMeters
        self.isIndoor = isIndoor
        self.sessionTitle = Self.defaultSessionTitle()
    }
    
    public static func defaultSessionTitle() -> String {
        let formatter = DateFormatter()
        formatter.locale = L10n.isEnglish ? Locale(identifier: "en_US") : Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM.yyyy HH:mm"
        return "\(L10n.tr("Тренировка", "Workout")) \(formatter.string(from: Date()))"
    }

    // MARK: - Crash Recovery Disk Checkpointing
    public func saveCheckpoint() {
        guard isWorkoutActive else { return }
        let payload = CheckpointPayload(
            sessionId: sessionId,
            sessionStartedAt: sessionStartedAt,
            isScoreTrackingEnabled: isScoreTrackingEnabled,
            sessionTitle: sessionTitle,
            locationId: locationId,
            locationName: locationName,
            bowId: bowId,
            bowName: bowName,
            arrowSetId: arrowSetId,
            arrowSetName: arrowSetName,
            arrowDiameterMm: arrowDiameterMm,
            bowDivision: bowDivision,
            isIndoor: isIndoor,
            targetFace: targetFace,
            distanceMeters: distanceMeters,
            arrowsPerEnd: arrowsPerEnd,
            currentEndNumber: currentEndNumber,
            currentEndHits: currentEndHits,
            currentEndDetailedHits: currentEndDetailedHits,
            currentEndShots: currentEndShots,
            completedEnds: completedEnds,
            completedDetailedEnds: completedDetailedEnds,
            allSessionShots: allSessionShots,
            elapsedTime: elapsedTime,
            walkingDistanceMeters: walkingDistanceMeters,
            isPaused: isPaused
        )
        if let data = try? JSONEncoder().encode(payload) {
            UserDefaults.standard.set(data, forKey: Self.checkpointKey)
        }
    }

    @discardableResult
    public func restoreCheckpointIfAvailable() -> Bool {
        guard !isWorkoutActive,
              let data = UserDefaults.standard.data(forKey: Self.checkpointKey),
              let p = try? JSONDecoder().decode(CheckpointPayload.self, from: data) else {
            return false
        }
        // Ignore stale checkpoints older than 18 hours
        guard Date().timeIntervalSince(p.sessionStartedAt) < 18 * 3600 else {
            clearCheckpoint()
            return false
        }
        sessionId = p.sessionId
        sessionStartedAt = p.sessionStartedAt
        isScoreTrackingEnabled = p.isScoreTrackingEnabled
        sessionTitle = p.sessionTitle
        locationId = p.locationId
        locationName = p.locationName
        bowId = p.bowId
        bowName = p.bowName
        arrowSetId = p.arrowSetId
        arrowSetName = p.arrowSetName
        arrowDiameterMm = p.arrowDiameterMm
        bowDivision = p.bowDivision
        isIndoor = p.isIndoor
        targetFace = p.targetFace
        distanceMeters = p.distanceMeters
        arrowsPerEnd = p.arrowsPerEnd
        currentEndNumber = p.currentEndNumber
        currentEndHits = p.currentEndHits
        currentEndDetailedHits = p.currentEndDetailedHits
        currentEndShots = p.currentEndShots
        completedEnds = p.completedEnds
        completedDetailedEnds = p.completedDetailedEnds
        allSessionShots = p.allSessionShots
        elapsedTime = p.elapsedTime
        walkingDistanceMeters = p.walkingDistanceMeters
        isPaused = p.isPaused
        isWorkoutActive = true
        return true
    }

    public func clearCheckpoint() {
        UserDefaults.standard.removeObject(forKey: Self.checkpointKey)
    }
    
    public func resumeFrom(synced: SyncedActiveSessionInfo) {
        self.sessionId = synced.id
        self.sessionStartedAt = synced.date
        self.isScoreTrackingEnabled = true
        self.sessionTitle = synced.title
        self.locationId = synced.locationId
        self.locationName = synced.locationName
        self.bowId = synced.bowId
        self.bowName = synced.bowName
        self.arrowSetId = synced.arrowSetId
        self.arrowSetName = synced.arrowSetName
        self.bowDivision = synced.division
        self.isIndoor = synced.isIndoor
        self.targetFace = synced.targetFace
        self.distanceMeters = synced.distanceMeters
        self.arrowsPerEnd = synced.arrowsPerEnd
        self.currentEndNumber = synced.currentEndNumber
        self.currentEndHits = synced.currentEndHits
        self.currentEndDetailedHits = synced.currentEndDetailedHits
        self.completedEnds = synced.completedEnds
        self.completedDetailedEnds = synced.completedDetailedEnds
        self.isWorkoutActive = true
        self.isPaused = false
        saveCheckpoint()
    }
    
    public func updateFromSynced(_ synced: SyncedActiveSessionInfo) {
        guard isWorkoutActive, sessionId == synced.id else { return }
        
        let phoneTotalArrows = synced.totalArrows
        let watchTotalArrows = self.totalArrowsShot
        
        guard phoneTotalArrows > watchTotalArrows else { return }
        
        var mergedCompletedDetailed = synced.completedDetailedEnds
        for idx in mergedCompletedDetailed.indices {
            if completedDetailedEnds.indices.contains(idx) {
                let localHasCoords = completedDetailedEnds[idx].contains { $0.normalizedX != nil }
                let incomingHasCoords = mergedCompletedDetailed[idx].contains { $0.normalizedX != nil }
                if localHasCoords && !incomingHasCoords && completedDetailedEnds[idx].count == mergedCompletedDetailed[idx].count {
                    mergedCompletedDetailed[idx] = completedDetailedEnds[idx]
                }
            }
        }
        
        self.completedEnds = synced.completedEnds
        self.completedDetailedEnds = mergedCompletedDetailed
        self.currentEndNumber = synced.currentEndNumber
        self.currentEndHits = synced.currentEndHits
        self.currentEndDetailedHits = synced.currentEndDetailedHits
        saveCheckpoint()
    }
    
    // Multi-spot rule evaluation
    public var effectiveCurrentHits: [(hit: ArrowHit, effectiveScore: ScoreValue, isPenalized: Bool)] {
        if targetFace.isMultiSpot {
            return ArcheryRulesEngine.applyMultiSpotRule(hits: currentEndDetailedHits, targetFace: targetFace)
        } else {
            return currentEndDetailedHits.map { ($0, $0.score, false) }
        }
    }
    
    private var activeRuleset: ScoringRuleset {
        targetFace == .waField ? .waField : .waStandard
    }

    // Computed Properties
    public var totalArrowsShot: Int {
        let completedCount = completedEnds.reduce(0) { $0 + $1.count }
        return completedCount + currentEndHits.count
    }
    
    public var totalScore: Int {
        let ruleset = activeRuleset
        let completedTotal = completedDetailedEnds.reduce(0) { sum, endHits in
            let evaluated = targetFace.isMultiSpot ? ArcheryRulesEngine.applyMultiSpotRule(hits: endHits, targetFace: targetFace) : endHits.map { ($0, $0.score, false) }
            return sum + evaluated.reduce(0) { $0 + ruleset.points(for: $1.effectiveScore) }
        }
        return completedTotal + currentEndScore
    }
    
    public var currentEndScore: Int {
        let ruleset = activeRuleset
        return effectiveCurrentHits.reduce(0) { $0 + ruleset.points(for: $1.effectiveScore) }
    }
    
    public var averageArrowScore: Double {
        guard totalArrowsShot > 0 else { return 0.0 }
        return Double(totalScore) / Double(totalArrowsShot)
    }

    public var allRecordedShots: [ShotBiomechanics] {
        allSessionShots + currentEndShots
    }
    
    public var averageStabilityScore: Double {
        let shots = allRecordedShots
        guard !shots.isEmpty else { return currentStabilityScore }
        let sum = shots.reduce(0.0) { $0 + $1.stabilityScore }
        return sum / Double(shots.count)
    }
    
    public var averageAimDuration: TimeInterval {
        let shots = allRecordedShots.filter { $0.aimDuration > 0 }
        guard !shots.isEmpty else { return 0.0 }
        let sum = shots.reduce(0.0) { $0 + $1.aimDuration }
        return sum / Double(shots.count)
    }
    
    public var isCurrentEndFull: Bool {
        currentEndHits.count >= arrowsPerEnd
    }
    
    // Actions
    public func recordHit(
        _ score: ScoreValue,
        normalizedX: Double? = nil,
        normalizedY: Double? = nil,
        distanceToCenterMm: Double? = nil,
        spotIndex: Int? = nil,
        isInnerTen: Bool = false,
        isLineCutter: Bool = false
    ) {
        guard currentEndHits.count < arrowsPerEnd else { return }
        
        let hit = ArrowHit(
            score: score,
            normalizedX: normalizedX,
            normalizedY: normalizedY,
            distanceToCenterMm: distanceToCenterMm,
            spotIndex: spotIndex,
            isInnerTen: isInnerTen,
            isLineCutter: isLineCutter,
            timestamp: Date()
        )
        
        currentEndDetailedHits.append(hit)
        currentEndHits.append(score)
        
        // Pair chronologically with the FIRST unscored detected shot in this end (Shot #1 -> Hit #1, Shot #2 -> Hit #2, Shot #3 -> Hit #3)
        if let firstUnscoredIndex = currentEndShots.firstIndex(where: { $0.score == nil }) {
            currentEndShots[firstUnscoredIndex].score = score
        }
        saveCheckpoint()
    }
    
    public func addDetectedShot(_ shot: ShotBiomechanics) {
        var tagged = shot
        tagged.endNumber = currentEndNumber
        // If user already tapped a score before shot completed (rare), bind automatically
        if currentEndShots.count < currentEndHits.count && tagged.score == nil {
            tagged.score = currentEndHits[currentEndShots.count]
        }
        currentEndShots.append(tagged)
        saveCheckpoint()
    }
    
    public func removeLastHit() {
        guard !currentEndHits.isEmpty else { return }
        currentEndHits.removeLast()
        if !currentEndDetailedHits.isEmpty {
            currentEndDetailedHits.removeLast()
        }
        if let lastScoredShotIndex = currentEndShots.lastIndex(where: { $0.score != nil }) {
            currentEndShots[lastScoredShotIndex].score = nil
        }
        saveCheckpoint()
    }
    
    public func completeCurrentEnd() {
        guard !currentEndHits.isEmpty else { return }
        let finishedEndNum = currentEndNumber
        let finishedScore = currentEndScore
        completedEnds.append(currentEndHits)
        completedDetailedEnds.append(currentEndDetailedHits)
        allSessionShots.append(contentsOf: currentEndShots)
        
        currentEndHits.removeAll()
        currentEndDetailedHits.removeAll()
        currentEndShots.removeAll()
        currentEndNumber += 1

        WorkoutManager.shared.recordEndSegment(endNumber: finishedEndNum, endScore: finishedScore)
        saveCheckpoint()
    }
    
    /// Pads any incomplete last end with Miss (M / 0 points) upon workout finish
    public func finalizeIncompleteEndWithMisses() {
        if !currentEndHits.isEmpty {
            if currentEndHits.count < arrowsPerEnd {
                let missingCount = arrowsPerEnd - currentEndHits.count
                for _ in 0..<missingCount {
                    let spotIdx = targetFace.isMultiSpot ? min(currentEndHits.count, 2) : nil
                    recordHit(.miss, spotIndex: spotIdx)
                }
            }
            completeCurrentEnd()
        } else if !currentEndShots.isEmpty {
            allSessionShots.append(contentsOf: currentEndShots)
            currentEndShots.removeAll()
        }

        if let lastIndex = completedEnds.indices.last, completedEnds[lastIndex].count < arrowsPerEnd {
            let missingCount = arrowsPerEnd - completedEnds[lastIndex].count
            for _ in 0..<missingCount {
                completedEnds[lastIndex].append(.miss)
                let spotIdx = targetFace.isMultiSpot ? min(completedDetailedEnds[lastIndex].count, 2) : nil
                completedDetailedEnds[lastIndex].append(ArrowHit(score: .miss, spotIndex: spotIdx, timestamp: Date()))
            }
        }
    }
    
    public func startNewWorkout(with settings: WatchSettings) {
        self.sessionId = UUID()
        self.sessionStartedAt = Date()
        self.isScoreTrackingEnabled = settings.isScoreTrackingEnabled
        self.sessionTitle = Self.defaultSessionTitle()
        self.locationId = settings.locationId
        self.locationName = settings.locationName
        self.bowId = settings.bowId
        self.bowName = settings.bowName
        self.arrowSetId = settings.arrowSetId
        self.arrowSetName = settings.arrowSetName
        self.arrowDiameterMm = settings.arrowDiameterMm
        self.bowDivision = settings.bowDivision
        self.isIndoor = settings.isIndoor
        self.targetFace = settings.targetFace
        self.distanceMeters = settings.distanceMeters
        self.arrowsPerEnd = settings.arrowsPerEnd
        self.currentEndNumber = 1
        self.currentEndHits.removeAll()
        self.currentEndDetailedHits.removeAll()
        self.currentEndShots.removeAll()
        self.completedEnds.removeAll()
        self.completedDetailedEnds.removeAll()
        self.allSessionShots.removeAll()
        self.isWorkoutActive = true
        self.isPaused = false
        self.elapsedTime = 0
        self.walkingDistanceMeters = 0
        saveCheckpoint()
    }
    
    public func reset() {
        clearCheckpoint()
        sessionId = UUID()
        sessionStartedAt = Date()
        currentEndNumber = 1
        currentEndHits.removeAll()
        currentEndDetailedHits.removeAll()
        currentEndShots.removeAll()
        completedEnds.removeAll()
        completedDetailedEnds.removeAll()
        allSessionShots.removeAll()
        isWorkoutActive = false
        isPaused = false
        elapsedTime = 0
        walkingDistanceMeters = 0
    }
}
