import Foundation
import ArcheryCore

public enum WatchHand: String, CaseIterable, Codable, Identifiable {
    case bowHandLeft = "bow_left"   // Watch on left wrist (bow arm for right-handed archer)
    case bowHandRight = "bow_right" // Watch on right wrist (bow arm for left-handed archer)
    case stringHand = "string_hand" // Watch on drawing hand
    
    public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .bowHandLeft: return L10n.tr("Левая рука (Упор)", "Left Hand (Bow Arm)")
        case .bowHandRight: return L10n.tr("Правая рука (Упор)", "Right Hand (Bow Arm)")
        case .stringHand: return L10n.tr("Тянущая рука (Тетива)", "Drawing Hand (String)")
        }
    }
}

public enum MotionSensitivity: String, CaseIterable, Codable, Identifiable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    
    public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .low: return L10n.tr("Низкая", "Low")
        case .medium: return L10n.tr("Стандартная", "Standard")
        case .high: return L10n.tr("Высокая", "High")
        }
    }
}

public struct SyncedBowInfo: Codable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var division: BowDivision
    public var drawWeightLbs: Double
    public var isDefault: Bool
    public var isCalibrated: Bool
    public var recoilThresholdG: Double = 2.2
    public var calibrationTolerancePercent: Double = 25.0
    
    public init(
        id: UUID = UUID(),
        name: String,
        division: BowDivision,
        drawWeightLbs: Double = 38.0,
        isDefault: Bool = false,
        isCalibrated: Bool = false,
        recoilThresholdG: Double = 2.2,
        calibrationTolerancePercent: Double = 25.0
    ) {
        self.id = id
        self.name = name
        self.division = division
        self.drawWeightLbs = drawWeightLbs
        self.isDefault = isDefault
        self.isCalibrated = isCalibrated
        self.recoilThresholdG = recoilThresholdG
        self.calibrationTolerancePercent = calibrationTolerancePercent
    }
}

public struct SyncedArrowInfo: Codable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var spine: Int?
    public var diameterMm: Double
    public var isDefault: Bool
    
    public init(id: UUID = UUID(), name: String, spine: Int? = nil, diameterMm: Double = 5.5, isDefault: Bool = false) {
        self.id = id
        self.name = name
        self.spine = spine
        self.diameterMm = diameterMm
        self.isDefault = isDefault
    }

    enum CodingKeys: String, CodingKey {
        case id, name, spine, diameterMm, isDefault
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        spine = try c.decodeIfPresent(Int.self, forKey: .spine)
        diameterMm = try c.decodeIfPresent(Double.self, forKey: .diameterMm) ?? 5.5
        isDefault = try c.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
    }
}

public struct SyncedLocationInfo: Codable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var isIndoor: Bool
    public var isFavorite: Bool
    
    public init(id: UUID = UUID(), name: String, isIndoor: Bool = true, isFavorite: Bool = false) {
        self.id = id
        self.name = name
        self.isIndoor = isIndoor
        self.isFavorite = isFavorite
    }
}

public struct SyncedActiveSessionInfo: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var date: Date
    public var bowId: UUID?
    public var bowName: String
    public var arrowSetId: UUID?
    public var arrowSetName: String
    public var locationId: UUID?
    public var locationName: String
    public var division: BowDivision
    public var isIndoor: Bool
    public var targetFace: TargetFace
    public var distanceMeters: Double
    public var arrowsPerEnd: Int
    public var totalScore: Int
    public var totalArrows: Int
    public var currentEndNumber: Int
    public var currentEndHits: [ScoreValue]
    public var completedEnds: [[ScoreValue]]
    public var currentEndDetailedHits: [ArrowHit]
    public var completedDetailedEnds: [[ArrowHit]]
    
    public init(
        id: UUID = UUID(),
        title: String,
        date: Date = Date(),
        bowId: UUID? = nil,
        bowName: String = "",
        arrowSetId: UUID? = nil,
        arrowSetName: String = "",
        locationId: UUID? = nil,
        locationName: String = "",
        division: BowDivision = .recurve,
        isIndoor: Bool = true,
        targetFace: TargetFace = .wa40_triple_vertical,
        distanceMeters: Double = 18.0,
        arrowsPerEnd: Int = 3,
        totalScore: Int = 0,
        totalArrows: Int = 0,
        currentEndNumber: Int = 1,
        currentEndHits: [ScoreValue] = [],
        completedEnds: [[ScoreValue]] = [],
        currentEndDetailedHits: [ArrowHit] = [],
        completedDetailedEnds: [[ArrowHit]] = []
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.bowId = bowId
        self.bowName = bowName
        self.arrowSetId = arrowSetId
        self.arrowSetName = arrowSetName
        self.locationId = locationId
        self.locationName = locationName
        self.division = division
        self.isIndoor = isIndoor
        self.targetFace = targetFace
        self.distanceMeters = distanceMeters
        self.arrowsPerEnd = arrowsPerEnd
        self.totalScore = totalScore
        self.totalArrows = totalArrows
        self.currentEndNumber = currentEndNumber
        self.currentEndHits = currentEndHits
        self.completedEnds = completedEnds
        self.currentEndDetailedHits = currentEndDetailedHits.isEmpty ? currentEndHits.map { ArrowHit.valueOnly($0) } : currentEndDetailedHits
        self.completedDetailedEnds = completedDetailedEnds.isEmpty ? completedEnds.map { $0.map { ArrowHit.valueOnly($0) } } : completedDetailedEnds
    }

    enum CodingKeys: String, CodingKey {
        case id, title, date
        case bowId, bowName, arrowSetId, arrowSetName, locationId, locationName
        case division, isIndoor, targetFace, distanceMeters, arrowsPerEnd
        case totalScore, totalArrows, currentEndNumber
        case currentEndHits, completedEnds
        case currentEndDetailedHits, completedDetailedEnds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        bowId = try c.decodeIfPresent(UUID.self, forKey: .bowId)
        bowName = try c.decodeIfPresent(String.self, forKey: .bowName) ?? ""
        arrowSetId = try c.decodeIfPresent(UUID.self, forKey: .arrowSetId)
        arrowSetName = try c.decodeIfPresent(String.self, forKey: .arrowSetName) ?? ""
        locationId = try c.decodeIfPresent(UUID.self, forKey: .locationId)
        locationName = try c.decodeIfPresent(String.self, forKey: .locationName) ?? ""
        division = try c.decodeIfPresent(BowDivision.self, forKey: .division) ?? .recurve
        isIndoor = try c.decodeIfPresent(Bool.self, forKey: .isIndoor) ?? true
        targetFace = try c.decodeIfPresent(TargetFace.self, forKey: .targetFace) ?? .wa40_triple_vertical
        distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters) ?? 18.0
        arrowsPerEnd = try c.decodeIfPresent(Int.self, forKey: .arrowsPerEnd) ?? 3
        totalScore = try c.decodeIfPresent(Int.self, forKey: .totalScore) ?? 0
        totalArrows = try c.decodeIfPresent(Int.self, forKey: .totalArrows) ?? 0
        currentEndNumber = try c.decodeIfPresent(Int.self, forKey: .currentEndNumber) ?? 1
        let curHits = try c.decodeIfPresent([ScoreValue].self, forKey: .currentEndHits) ?? []
        let compEnds = try c.decodeIfPresent([[ScoreValue]].self, forKey: .completedEnds) ?? []
        currentEndHits = curHits
        completedEnds = compEnds
        currentEndDetailedHits = try c.decodeIfPresent([ArrowHit].self, forKey: .currentEndDetailedHits)
            ?? curHits.map { ArrowHit.valueOnly($0) }
        completedDetailedEnds = try c.decodeIfPresent([[ArrowHit]].self, forKey: .completedDetailedEnds)
            ?? compEnds.map { $0.map { ArrowHit.valueOnly($0) } }
    }
}

public enum ScoringInputMode: String, Codable, CaseIterable, Sendable {
    case buttons = "buttons"
    case visualTarget = "visualTarget"
    
    public var displayName: String {
        switch self {
        case .buttons: return L10n.scoringModeButtons
        case .visualTarget: return L10n.scoringModeVisualTarget
        }
    }
}

public struct WatchSettings: Codable {
    public var isScoreTrackingEnabled: Bool
    public var scoringInputMode: ScoringInputMode
    
    public var hasPhoneSetup: Bool
    public var locationId: UUID?
    public var locationName: String
    public var bowId: UUID?
    public var bowName: String
    public var arrowSetId: UUID?
    public var arrowSetName: String
    public var arrowDiameterMm: Double
    public var bowDivision: BowDivision
    public var isIndoor: Bool
    public var targetFace: TargetFace
    public var distanceMeters: Double
    public var arrowsPerEnd: Int
    
    public var availableBows: [SyncedBowInfo]
    public var availableArrowSets: [SyncedArrowInfo]
    public var availableLocations: [SyncedLocationInfo]
    public var activeSessions: [SyncedActiveSessionInfo]
    
    public var bowCalibrations: [String: BowCalibration]
    
    public var watchHand: WatchHand
    public var sensitivity: MotionSensitivity
    public var hapticFeedbackEnabled: Bool
    public var autoDetectShots: Bool
    
    public init(
        isScoreTrackingEnabled: Bool = true,
        scoringInputMode: ScoringInputMode = .buttons,
        hasPhoneSetup: Bool = false,
        locationId: UUID? = nil,
        locationName: String = "",
        bowId: UUID? = nil,
        bowName: String = "",
        arrowSetId: UUID? = nil,
        arrowSetName: String = "",
        arrowDiameterMm: Double = 5.5,
        bowDivision: BowDivision = .recurve,
        isIndoor: Bool = true,
        targetFace: TargetFace = .wa40_triple_vertical,
        distanceMeters: Double = 18.0,
        arrowsPerEnd: Int = 3,
        availableBows: [SyncedBowInfo] = [],
        availableArrowSets: [SyncedArrowInfo] = [],
        availableLocations: [SyncedLocationInfo] = [],
        activeSessions: [SyncedActiveSessionInfo] = [],
        bowCalibrations: [String: BowCalibration] = [:],
        watchHand: WatchHand = .bowHandLeft,
        sensitivity: MotionSensitivity = .medium,
        hapticFeedbackEnabled: Bool = true,
        autoDetectShots: Bool = true
    ) {
        self.isScoreTrackingEnabled = isScoreTrackingEnabled
        self.scoringInputMode = scoringInputMode
        self.hasPhoneSetup = hasPhoneSetup
        self.locationId = locationId
        self.locationName = locationName
        self.bowId = bowId
        self.bowName = bowName
        self.arrowSetId = arrowSetId
        self.arrowSetName = arrowSetName
        self.arrowDiameterMm = arrowDiameterMm
        self.bowDivision = bowDivision
        self.isIndoor = isIndoor
        self.targetFace = targetFace
        self.distanceMeters = distanceMeters
        self.arrowsPerEnd = arrowsPerEnd
        self.availableBows = availableBows
        self.availableArrowSets = availableArrowSets
        self.availableLocations = availableLocations
        self.activeSessions = activeSessions
        self.bowCalibrations = bowCalibrations
        self.watchHand = watchHand
        self.sensitivity = sensitivity
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.autoDetectShots = autoDetectShots
    }

    enum CodingKeys: String, CodingKey {
        case isScoreTrackingEnabled, scoringInputMode, hasPhoneSetup
        case locationId, locationName, bowId, bowName, arrowSetId, arrowSetName, arrowDiameterMm
        case bowDivision, isIndoor, targetFace, distanceMeters, arrowsPerEnd
        case availableBows, availableArrowSets, availableLocations, activeSessions
        case bowCalibrations, watchHand, sensitivity, hapticFeedbackEnabled, autoDetectShots
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isScoreTrackingEnabled = try c.decodeIfPresent(Bool.self, forKey: .isScoreTrackingEnabled) ?? true
        scoringInputMode = try c.decodeIfPresent(ScoringInputMode.self, forKey: .scoringInputMode) ?? .buttons
        hasPhoneSetup = try c.decodeIfPresent(Bool.self, forKey: .hasPhoneSetup) ?? false
        locationId = try c.decodeIfPresent(UUID.self, forKey: .locationId)
        locationName = try c.decodeIfPresent(String.self, forKey: .locationName) ?? ""
        bowId = try c.decodeIfPresent(UUID.self, forKey: .bowId)
        bowName = try c.decodeIfPresent(String.self, forKey: .bowName) ?? ""
        arrowSetId = try c.decodeIfPresent(UUID.self, forKey: .arrowSetId)
        arrowSetName = try c.decodeIfPresent(String.self, forKey: .arrowSetName) ?? ""
        arrowDiameterMm = try c.decodeIfPresent(Double.self, forKey: .arrowDiameterMm) ?? 5.5
        bowDivision = try c.decodeIfPresent(BowDivision.self, forKey: .bowDivision) ?? .recurve
        isIndoor = try c.decodeIfPresent(Bool.self, forKey: .isIndoor) ?? true
        targetFace = try c.decodeIfPresent(TargetFace.self, forKey: .targetFace) ?? .wa40_triple_vertical
        distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters) ?? 18.0
        arrowsPerEnd = try c.decodeIfPresent(Int.self, forKey: .arrowsPerEnd) ?? 3
        availableBows = try c.decodeIfPresent([SyncedBowInfo].self, forKey: .availableBows) ?? []
        availableArrowSets = try c.decodeIfPresent([SyncedArrowInfo].self, forKey: .availableArrowSets) ?? []
        availableLocations = try c.decodeIfPresent([SyncedLocationInfo].self, forKey: .availableLocations) ?? []
        activeSessions = try c.decodeIfPresent([SyncedActiveSessionInfo].self, forKey: .activeSessions) ?? []
        bowCalibrations = try c.decodeIfPresent([String: BowCalibration].self, forKey: .bowCalibrations) ?? [:]
        watchHand = try c.decodeIfPresent(WatchHand.self, forKey: .watchHand) ?? .bowHandLeft
        sensitivity = try c.decodeIfPresent(MotionSensitivity.self, forKey: .sensitivity) ?? .medium
        hapticFeedbackEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticFeedbackEnabled) ?? true
        autoDetectShots = try c.decodeIfPresent(Bool.self, forKey: .autoDetectShots) ?? true
    }

    public var calibrationKey: String {
        bowId?.uuidString ?? bowName
    }
    
    public var currentCalibration: BowCalibration {
        get {
            if let idStr = bowId?.uuidString, let byId = bowCalibrations[idStr] {
                return byId
            }
            if let custom = bowCalibrations[bowName] {
                return custom
            }
            switch bowDivision {
            case .compound:
                return BowCalibration(
                    minRecoilG: 2.2, maxRecoilG: 4.2, avgRecoilG: 3.2,
                    minGyroRadS: 2.5, maxGyroRadS: 5.8, avgGyroRadS: 4.2,
                    timeSeriesCurve: Self.generateDefault1_0sTemplate(peakG: 3.2, peakGyro: 4.2),
                    templateWindowDuration: 1.0, releaseOffsetInWindow: 0.3
                )
            case .barebow:
                return BowCalibration(
                    minRecoilG: 1.6, maxRecoilG: 3.2, avgRecoilG: 2.4,
                    minGyroRadS: 1.8, maxGyroRadS: 4.5, avgGyroRadS: 3.0,
                    timeSeriesCurve: Self.generateDefault1_0sTemplate(peakG: 2.4, peakGyro: 3.0),
                    templateWindowDuration: 1.0, releaseOffsetInWindow: 0.3
                )
            case .longbow:
                return BowCalibration(
                    minRecoilG: 1.5, maxRecoilG: 3.0, avgRecoilG: 2.2,
                    minGyroRadS: 1.5, maxGyroRadS: 4.0, avgGyroRadS: 2.8,
                    timeSeriesCurve: Self.generateDefault1_0sTemplate(peakG: 2.2, peakGyro: 2.8),
                    templateWindowDuration: 1.0, releaseOffsetInWindow: 0.3
                )
            case .recurve:
                return BowCalibration(
                    minRecoilG: 1.8, maxRecoilG: 3.6, avgRecoilG: 2.7,
                    minGyroRadS: 2.0, maxGyroRadS: 5.2, avgGyroRadS: 3.6,
                    timeSeriesCurve: Self.generateDefault1_0sTemplate(peakG: 2.7, peakGyro: 3.6),
                    templateWindowDuration: 1.0, releaseOffsetInWindow: 0.3
                )
            }
        }
        set {
            if let idStr = bowId?.uuidString {
                bowCalibrations[idStr] = newValue
            }
            if !bowName.isEmpty {
                bowCalibrations[bowName] = newValue
            }
        }
    }
    
    public static func generateDefault1_0sTemplate(peakG: Double, peakGyro: Double) -> [TimeSeriesSample] {
        var samples: [TimeSeriesSample] = []
        for i in 0...20 {
            let t = Double(i) * 0.05
            let dt = abs(t - 0.3)
            let acc: Double
            let gyro: Double
            if dt < 0.10 {
                let spike = 1.0 - (dt / 0.10)
                acc = 0.08 + (peakG - 0.08) * spike
                gyro = 0.25 + (peakGyro - 0.25) * spike
            } else if t < 0.3 {
                acc = 0.08
                gyro = 0.25
            } else {
                acc = max(0.08, 0.08 + (peakG * 0.4) * exp(-(t - 0.3) * 4.0))
                gyro = max(0.25, 0.25 + (peakGyro * 0.4) * exp(-(t - 0.3) * 4.0))
            }
            samples.append(
                TimeSeriesSample(
                    relativeTime: t,
                    accelMagnitude: acc,
                    gyroMagnitude: gyro,
                    minAccelG: acc * 0.7,
                    maxAccelG: acc * 1.3,
                    minGyroRadS: gyro * 0.7,
                    maxGyroRadS: gyro * 1.3
                )
            )
        }
        return samples
    }
    
    public var hasCalibrationForSelectedBow: Bool {
        if let idStr = bowId?.uuidString, bowCalibrations[idStr] != nil {
            return true
        }
        return !bowName.isEmpty && bowCalibrations[bowName] != nil
    }
    
    public var isReadyToTrain: Bool {
        if isScoreTrackingEnabled {
            return hasPhoneSetup &&
            !locationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !bowName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !arrowSetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } else {
            return !bowName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// Активирует автономный быстрый профиль в 1 тап прямо на Apple Watch без предварительной настройки телефона
    public mutating func applyStandaloneQuickPreset(indoor: Bool) {
        hasPhoneSetup = true
        isIndoor = indoor
        if bowName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bowName = bowDivision.shortDisplayName
        }
        if arrowSetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arrowSetName = L10n.tr("Основной комплект", "Default Arrows")
        }
        if locationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            locationName = indoor ? L10n.tr("Тир (Зал)", "Indoor Range") : L10n.tr("Стрельбище", "Outdoor Range")
        }
        let rec = TargetFace.recommendedSetup(for: bowDivision, isIndoor: indoor)
        distanceMeters = rec.distance
        targetFace = rec.face
        arrowsPerEnd = rec.arrowsPerEnd
    }
    
    public static let `default` = WatchSettings()
}
