import Foundation
import SwiftData
import ArcheryCore

// MARK: - Bow Equipment Model
@Model
public final class BowEquipment {
    public var id: UUID = UUID()
    public var name: String = ""
    public var divisionRaw: String = BowDivision.recurve.rawValue
    public var drawWeightLbs: Double = 38.0
    public var bowLengthInches: Double? = 68.0
    public var riserModel: String? = nil
    public var limbsModel: String? = nil
    public var sightModel: String? = nil
    public var stabilizerModel: String? = nil
    public var notes: String = ""
    public var isDefault: Bool = false
    public var createdAt: Date = Date()
    public var calibrationJson: String? = nil
    public var recoilThresholdG: Double = 2.2
    public var calibrationTolerancePercent: Double = 25.0

    // MARK: - Structured Bow Tuning Passport & String Wear Counter (v2.0)
    public var braceHeightMm: Double? = nil
    public var upperTillerMm: Double? = nil
    public var lowerTillerMm: Double? = nil
    public var nockingPointMm: Double? = nil
    public var plungerTension: String? = nil
    /// Вынос прицельной планки от глаза/пип-сайта до мушки в миллиметрах (стандарт ~850 мм)
    public var sightExtensionMm: Double? = 850.0
    /// Шаг одного клика микровинта прицела в мм (стандарт ~0.20 мм / Shibuya ~0.20 / Axcel ~0.04)
    public var sightClickMm: Double? = 0.20
    /// Начальный сброс счетчика при замене тетивы и рекомендуемый ресурс тетивы (выстрелов)
    public var stringResetAtShotCount: Int? = 0
    public var stringMaxRecommendedShots: Int? = 5000
    
    @Relationship(deleteRule: .cascade, inverse: \SightMark.bow)
    public var sightMarks: [SightMark]? = []
    
    public var sightMarksList: [SightMark] {
        get { sightMarks ?? [] }
        set { sightMarks = newValue }
    }
    
    @Relationship(deleteRule: .nullify, inverse: \TrainingSession.bow)
    public var sessions: [TrainingSession]? = []
    
    public init(
        id: UUID = UUID(),
        name: String,
        division: BowDivision = .recurve,
        drawWeightLbs: Double = 38.0,
        bowLengthInches: Double? = 68.0,
        riserModel: String? = nil,
        limbsModel: String? = nil,
        sightModel: String? = nil,
        stabilizerModel: String? = nil,
        notes: String = "",
        isDefault: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.divisionRaw = division.rawValue
        self.drawWeightLbs = drawWeightLbs
        self.bowLengthInches = bowLengthInches
        self.riserModel = riserModel
        self.limbsModel = limbsModel
        self.sightModel = sightModel
        self.stabilizerModel = stabilizerModel
        self.notes = notes
        self.isDefault = isDefault
        self.createdAt = createdAt
    }
    
    public var division: BowDivision {
        get { BowDivision(rawValue: divisionRaw) ?? .recurve }
        set { divisionRaw = newValue.rawValue }
    }
    
    public var calibration: BowCalibration? {
        get {
            guard let json = calibrationJson, !json.isEmpty, let data = json.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(BowCalibration.self, from: data)
        }
        set {
            if let newValue = newValue, let data = try? JSONEncoder().encode(newValue) {
                calibrationJson = String(data: data, encoding: .utf8)
            } else {
                calibrationJson = nil
            }
        }
    }

    /// Общий настрел лука по всем тренировкам в дневнике
    public var totalLoggedShots: Int {
        (sessions ?? []).reduce(0) { $0 + $1.totalArrowsCount }
    }

    /// Текущий настрел установленной тетивы с момента последней замены
    public var currentStringShots: Int {
        max(0, totalLoggedShots - (stringResetAtShotCount ?? 0))
    }

    public var effectiveSightExtensionMeters: Double {
        max(0.35, (sightExtensionMm ?? 850.0) / 1000.0)
    }

    public var effectiveSightClickMm: Double {
        max(0.02, sightClickMm ?? 0.20)
    }

    public var estimatedArrowSpeedMps: Double {
        let passport = ArrowPhysicsCalculator.compute(
            lengthInches: 28.5,
            shaftGpi: 7.4,
            pointWeightGrains: 110.0,
            bowDrawWeightLbs: drawWeightLbs,
            division: division
        )
        return passport.estimatedSpeedMps
    }
    
    /// Физический расчет прицельной метки на любой дистанции с учетом гравитационно-аэродинамической параболы (SightBallisticsSolver)
    public func estimatedMark(for distanceMeters: Double) -> Double? {
        let ordered = sightMarksList.sorted { $0.dateRecorded < $1.dateRecorded }
        let calMarks = ordered.map {
            SightBallisticsSolver.CalibrationMark(distanceMeters: $0.distanceMeters, elevationMark: $0.verticalElevation)
        }
        return SightBallisticsSolver.estimateMark(
            for: distanceMeters,
            marks: calMarks,
            estimatedArrowSpeedMps: estimatedArrowSpeedMps,
            sightExtensionMeters: effectiveSightExtensionMeters
        )
    }

    /// Полная прицельная лента (Sight Tape) и таблица перехватов Barebow (10..90м)
    public func generateSightTape() -> [SightBallisticsSolver.SightTapeEntry] {
        let ordered = sightMarksList.sorted { $0.dateRecorded < $1.dateRecorded }
        let calMarks = ordered.map {
            SightBallisticsSolver.CalibrationMark(distanceMeters: $0.distanceMeters, elevationMark: $0.verticalElevation)
        }
        return SightBallisticsSolver.generateSightTape(
            marks: calMarks,
            estimatedArrowSpeedMps: estimatedArrowSpeedMps
        )
    }
}
