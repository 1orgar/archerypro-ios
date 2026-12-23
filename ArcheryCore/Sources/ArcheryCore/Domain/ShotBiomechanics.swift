import Foundation

public enum ShotPhase: String, CaseIterable, Codable, Sendable, Identifiable {
    case idle = "idle"
    case setup = "setup"
    case draw = "draw"
    case holdAim = "hold_aim"
    case release = "release"
    case followThrough = "follow_through"
    case completed = "completed"
    
    public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .idle: return L10n.tr("Готовность", "Ready")
        case .setup: return L10n.tr("Изготовка", "Setup")
        case .draw: return L10n.tr("Растяжка", "Draw")
        case .holdAim: return L10n.tr("Прицеливание", "Aim")
        case .release: return L10n.tr("Выпуск", "Release")
        case .followThrough: return L10n.tr("Доводка", "Follow-through")
        case .completed: return L10n.tr("Выстрел", "Shot")
        }
    }
    
    public var iconName: String {
        switch self {
        case .idle: return "figure.stand"
        case .setup: return "figure.archery"
        case .draw: return "arrow.up.left.and.arrow.down.right"
        case .holdAim: return "scope"
        case .release: return "bolt.fill"
        case .followThrough: return "arrow.forward"
        case .completed: return "checkmark.circle.fill"
        }
    }
}

public enum StabilityRating: String, Codable, Sendable {
    case excellent = "excellent"
    case good = "good"
    case moderate = "moderate"
    case unstable = "unstable"
    
    public var localizedName: String {
        switch self {
        case .excellent: return L10n.tr("Отличная", "Excellent")
        case .good: return L10n.tr("Хорошая", "Good")
        case .moderate: return L10n.tr("Умеренная", "Moderate")
        case .unstable: return L10n.tr("Нестабильно", "Unstable")
        }
    }
    
    public var colorName: String {
        switch self {
        case .excellent: return "green"
        case .good: return "yellow"
        case .moderate: return "orange"
        case .unstable: return "red"
        }
    }
}

/// Автоматическая диагностика техники выпуска по микродинамике гироскопа перед срывом тетивы
public enum TechniqueDiagnosisTag: String, Codable, CaseIterable, Sendable, Identifiable {
    case cleanRelease = "clean_release"
    case bowArmDrop = "bow_arm_drop"
    case lateralPluck = "lateral_pluck"
    case overheld = "overheld"
    case earlySnap = "early_snap"
    case excessiveCant = "excessive_cant"

    public var id: String { rawValue }

    public var localizedName: String {
        switch self {
        case .cleanRelease: return L10n.tr("Чистый выпуск", "Clean Release")
        case .bowArmDrop: return L10n.tr("Подсад упора вниз", "Bow-Arm Drop")
        case .lateralPluck: return L10n.tr("Боковой срыв / рывок", "Lateral Pluck")
        case .overheld: return L10n.tr("Затянутое удержание", "Overheld Aim")
        case .earlySnap: return L10n.tr("Быстрый выстрел навскидку", "Snap Shot")
        case .excessiveCant: return L10n.tr("Завал лука по крену", "Bow Canting")
        }
    }

    public var isPositive: Bool {
        self == .cleanRelease
    }
}

/// Точка виртуального трека прицельной марки («SCATT-lite» на запястье) за последние 1.2с перед выпуском
public struct AimTracePoint: Codable, Sendable, Equatable, Hashable {
    /// Время относительно момента выпуска [-1.20 ... 0.00 с]
    public var relativeTime: Double
    /// Горизонтальное угловое смещение мушки в угловых минутах (MOA, X+: вправо)
    public var yawMoa: Double
    /// Вертикальное угловое смещение мушки в угловых минутах (MOA, Y+: вниз)
    public var pitchMoa: Double

    public init(relativeTime: Double, yawMoa: Double, pitchMoa: Double) {
        self.relativeTime = relativeTime
        self.yawMoa = yawMoa
        self.pitchMoa = pitchMoa
    }
}

public struct ShotBiomechanics: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var shotNumber: Int
    public var endNumber: Int?
    public var timestamp: Date
    public var setupDuration: TimeInterval
    public var drawDuration: TimeInterval
    public var aimDuration: TimeInterval
    public var followThroughDuration: TimeInterval
    public var stabilityScore: Double // 0.0 to 100.0%
    public var tremorVariance: Double // micro-shake dispersion
    public var releaseRecoilPeakG: Double // G-force at release
    public var heartRateBpm: Double?
    public var scoreRaw: String?

    // MARK: - Next-Gen v1.3 SCATT-lite & Psychophysiology Metrics
    /// Среднеквадратичное угловое рассеивание прицельной марки (MOA) в чистом окне удержания
    public var aimAngularRMSMoa: Double?
    /// Угол завала лука (крен / Roll в градусах относительно вертикали в момент выпуска)
    public var cantAngleDeg: Double?
    /// Индекс предвыпускного срыва (отношение угловой скорости за [-120..-20мс] к плато удержания)
    public var preReleaseFlinchScore: Double?
    /// Автоматический тег диагностики техники выстрела
    public var techniqueTag: TechniqueDiagnosisTag?
    /// Доля низкочастотного постурального качания корпуса (0.5–2.5 Гц) относительно высокочастотного мышечного тремора (6–12 Гц), 0..1
    public var posturalSwayRatio: Double?
    /// Сжатая траектория движения мушки перед выстрелом (до 24 точек)
    public var aimTracePoints: [AimTracePoint]?
    /// Изменение ЧСС от изготовки к выпуску (уд/мин; отрицательное значение = парасимпатическая кардио-децелерация)
    public var heartRateDeltaBpm: Double?
    
    public var score: ScoreValue? {
        get {
            guard let raw = scoreRaw else { return nil }
            return ScoreValue(rawValue: raw)
        }
        set {
            scoreRaw = newValue?.rawValue
        }
    }
    
    public var totalShotDuration: TimeInterval {
        setupDuration + drawDuration + aimDuration + followThroughDuration
    }
    
    public var stabilityRating: StabilityRating {
        if stabilityScore >= 85.0 { return .excellent }
        if stabilityScore >= 70.0 { return .good }
        if stabilityScore >= 55.0 { return .moderate }
        return .unstable
    }
    
    public init(
        id: UUID = UUID(),
        shotNumber: Int,
        endNumber: Int? = nil,
        timestamp: Date = Date(),
        setupDuration: TimeInterval = 0,
        drawDuration: TimeInterval = 0,
        aimDuration: TimeInterval = 0,
        followThroughDuration: TimeInterval = 0,
        stabilityScore: Double = 80.0,
        tremorVariance: Double = 0.05,
        releaseRecoilPeakG: Double = 3.2,
        heartRateBpm: Double? = nil,
        score: ScoreValue? = nil,
        aimAngularRMSMoa: Double? = nil,
        cantAngleDeg: Double? = nil,
        preReleaseFlinchScore: Double? = nil,
        techniqueTag: TechniqueDiagnosisTag? = nil,
        posturalSwayRatio: Double? = nil,
        aimTracePoints: [AimTracePoint]? = nil,
        heartRateDeltaBpm: Double? = nil
    ) {
        self.id = id
        self.shotNumber = shotNumber
        self.endNumber = endNumber
        self.timestamp = timestamp
        self.setupDuration = setupDuration
        self.drawDuration = drawDuration
        self.aimDuration = aimDuration
        self.followThroughDuration = followThroughDuration
        self.stabilityScore = stabilityScore
        self.tremorVariance = tremorVariance
        self.releaseRecoilPeakG = releaseRecoilPeakG
        self.heartRateBpm = heartRateBpm
        self.scoreRaw = score?.rawValue
        self.aimAngularRMSMoa = aimAngularRMSMoa
        self.cantAngleDeg = cantAngleDeg
        self.preReleaseFlinchScore = preReleaseFlinchScore
        self.techniqueTag = techniqueTag
        self.posturalSwayRatio = posturalSwayRatio
        self.aimTracePoints = aimTracePoints
        self.heartRateDeltaBpm = heartRateDeltaBpm
    }
}
