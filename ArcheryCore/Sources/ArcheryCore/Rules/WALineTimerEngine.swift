import Foundation

/// Официальные режимы стрелкового таймера рубежа World Archery (WA Book 3, Art. 13.4 & 15.1)
public enum WALineTimerPreset: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Квалификация в зале или финальные сеты в группе: 10с подготовка + 120с (3 стрелы по 40с)
    case qualification3Arrows120s = "qual_120s"
    /// Квалификация на открытом воздухе: 10с подготовка + 240с (6 стрел по 40с)
    case qualification6Arrows240s = "qual_240s"
    /// Чередующаяся стрельба в олимпийских спаррингах: 10с подготовка + 20с на 1 стрелу
    case matchAlternating20s = "match_20s"
    /// Перестрелка / Para-Archery / Field: 10с подготовка + 30с на стрелу (или 40с)
    case shootOffOrPara30s = "para_30s"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .qualification3Arrows120s:
            return L10n.tr("120 с (3 стрелы • Зал/Сет)", "120s (3 arrows • Indoor)")
        case .qualification6Arrows240s:
            return L10n.tr("240 с (6 стрел • Улица)", "240s (6 arrows • Outdoor)")
        case .matchAlternating20s:
            return L10n.tr("20 с (1 стрела • Финал WA)", "20s (1 arrow • Match Play)")
        case .shootOffOrPara30s:
            return L10n.tr("30 с (1 стрела • Shoot-off)", "30s (1 arrow • Shoot-off)")
        }
    }

    public var preparationSeconds: Int { 10 }

    public var shootingSeconds: Int {
        switch self {
        case .qualification3Arrows120s: return 120
        case .qualification6Arrows240s: return 240
        case .matchAlternating20s: return 20
        case .shootOffOrPara30s: return 30
        }
    }

    public var warningThresholdSeconds: Int {
        switch self {
        case .qualification3Arrows120s, .qualification6Arrows240s: return 30
        case .matchAlternating20s: return 5
        case .shootOffOrPara30s: return 10
        }
    }

    public static func recommended(forArrowsPerEnd arrows: Int) -> WALineTimerPreset {
        if arrows >= 6 { return .qualification6Arrows240s }
        if arrows == 1 { return .matchAlternating20s }
        return .qualification3Arrows120s
    }
}

/// Фаза светофора рубежа World Archery
public enum WALineLightPhase: String, Codable, Sendable, Equatable {
    case idle = "idle"
    case preparationRed = "prep_red"       // Красный свет, выход на рубеж (2 свистка)
    case shootingGreen = "shoot_green"     // Зеленый свет, стрельба (1 свисток)
    case warningYellow = "warning_yellow"  // Желтый свет, осталось <= 30с (или 5с)
    case stopRed = "stop_red"              // Красный свет, окончание стрельбы (3 свистка)
}

/// Звуковой / вибро-сигнал судьи-информатора рубежа
public enum WAWhistleSignal: String, Sendable, Equatable {
    case twoWhistlesStartPrep   // 2 свистка: выход на линию стрельбы (10с подготовка)
    case oneWhistleStartShoot   // 1 свисток: начало стрельбы (зеленый)
    case yellowWarningAlert     // Переход в желтую зону (30с / 5с)
    case threeWhistlesStop      // 3 свистка: стрельба окончена, забрать стрелы
}

/// Чистый детерминированный конечный автомат стрелкового таймера World Archery
public struct WALineTimerState: Sendable, Equatable {
    public var preset: WALineTimerPreset
    public var phase: WALineLightPhase
    public var remainingSeconds: Int
    public var isPaused: Bool
    public var shootingLineLabel: String // "AB" или "CD"

    public init(
        preset: WALineTimerPreset = .qualification3Arrows120s,
        phase: WALineLightPhase = .idle,
        remainingSeconds: Int = 120,
        isPaused: Bool = false,
        shootingLineLabel: String = "AB"
    ) {
        self.preset = preset
        self.phase = phase
        self.remainingSeconds = remainingSeconds
        self.isPaused = isPaused
        self.shootingLineLabel = shootingLineLabel
    }

    public mutating func startCycle() -> WAWhistleSignal {
        phase = .preparationRed
        remainingSeconds = preset.preparationSeconds
        isPaused = false
        return .twoWhistlesStartPrep
    }

    public mutating func skipPreparationToShooting() -> WAWhistleSignal {
        phase = preset.shootingSeconds <= preset.warningThresholdSeconds ? .warningYellow : .shootingGreen
        remainingSeconds = preset.shootingSeconds
        isPaused = false
        return .oneWhistleStartShoot
    }

    public mutating func stopImmediately() -> WAWhistleSignal {
        phase = .stopRed
        remainingSeconds = 0
        isPaused = false
        return .threeWhistlesStop
    }

    public mutating func reset() {
        phase = .idle
        remainingSeconds = preset.shootingSeconds
        isPaused = false
    }

    /// Шаг таймера в 1 секунду; возвращает звуковой/тактильный сигнал при смене фазы светофора
    public mutating func tickOneSecond() -> WAWhistleSignal? {
        guard !isPaused else { return nil }

        switch phase {
        case .idle, .stopRed:
            return nil

        case .preparationRed:
            if remainingSeconds > 1 {
                remainingSeconds -= 1
                return nil
            } else {
                remainingSeconds = preset.shootingSeconds
                phase = remainingSeconds <= preset.warningThresholdSeconds ? .warningYellow : .shootingGreen
                return .oneWhistleStartShoot
            }

        case .shootingGreen:
            if remainingSeconds > 1 {
                remainingSeconds -= 1
                if remainingSeconds == preset.warningThresholdSeconds {
                    phase = .warningYellow
                    return .yellowWarningAlert
                }
                return nil
            } else {
                remainingSeconds = 0
                phase = .stopRed
                return .threeWhistlesStop
            }

        case .warningYellow:
            if remainingSeconds > 1 {
                remainingSeconds -= 1
                return nil
            } else {
                remainingSeconds = 0
                phase = .stopRed
                return .threeWhistlesStop
            }
        }
    }
}
