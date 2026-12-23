import Foundation

/// Платформонезависимая цифровая обработка сигналов IMU (гироскоп + акселерометр + пульс) для биомеханики выстрела «SCATT-lite»
public struct BiomechanicsDSP: Sendable {

    /// Универсальный сэмпл движения в трехмерном пространстве (не требует импорта CoreMotion в ArcheryCore)
    public struct IMUSample: Sendable, Equatable {
        /// Аппаратное монотонное время сэмпла (сек)
        public let timestamp: Double
        /// Линейное ускорение пользователя без гравитации (G)
        public let userAccX: Double
        public let userAccY: Double
        public let userAccZ: Double
        /// Вектор гравитации в системе координат часов (-1..+1 G)
        public let gravX: Double
        public let gravY: Double
        public let gravZ: Double
        /// Угловая скорость гироскопа (рад/с)
        public let gyroX: Double
        public let gyroY: Double
        public let gyroZ: Double

        public init(
            timestamp: Double,
            userAccX: Double, userAccY: Double, userAccZ: Double,
            gravX: Double = 0, gravY: Double = 0, gravZ: Double = -1,
            gyroX: Double, gyroY: Double, gyroZ: Double
        ) {
            self.timestamp = timestamp
            self.userAccX = userAccX
            self.userAccY = userAccY
            self.userAccZ = userAccZ
            self.gravX = gravX
            self.gravY = gravY
            self.gravZ = gravZ
            self.gyroX = gyroX
            self.gyroY = gyroY
            self.gyroZ = gyroZ
        }

        public var accelMagnitudeG: Double {
            sqrt(userAccX * userAccX + userAccY * userAccY + userAccZ * userAccZ)
        }

        public var gyroMagnitudeRadS: Double {
            sqrt(gyroX * gyroX + gyroY * gyroY + gyroZ * gyroZ)
        }
    }

    /// Полный биомеханический паспорт одного выстрела после анализа окна удержания и выпуска
    public struct ShotWindowAnalysis: Sendable, Equatable {
        public let stabilityScore: Double
        public let angularRMSMoa: Double
        public let cantAngleDeg: Double
        public let preReleaseFlinchScore: Double
        public let techniqueTag: TechniqueDiagnosisTag
        public let posturalSwayRatio: Double
        public let aimTrace: [AimTracePoint]
    }

    /// Статистика ритмичности удержания и психофизиологической корреляции за тренировку
    public struct SessionBiomechanicsInsights: Sendable, Equatable {
        /// Среднее время прицеливания (с)
        public let meanAimDuration: Double
        /// Стандартное отклонение времени прицеливания (с)
        public let sdAimDuration: Double
        /// Коэффициент вариации ритма прохождения кликера CV% (<= 15% = эталонный автоматизм; > 30% = кликерная боязнь)
        public let aimConsistencyCVPercent: Double
        /// Оптимальная пульсовая зона десяток спортсмена (bpm min..max), если есть выстрелы с ЧСС и очками
        public let optimalHeartRateRangeBpm: ClosedRange<Double>?
        /// Средняя кардио-децелерация в удачных выстрелах (уд/мин)
        public let meanCardiacDecelerationBpm: Double?
        /// Процент чистых выпусков без срыва и завала
        public let cleanReleasePercent: Double
    }

    /// Инвариантная проверка поднятой руки упора / тянущей руки по углу вектора гравитации относительно продольной оси предплечья (ось X часов)
    /// Работает одинаково при ношении часов снаружи запястья, внутри запястья и при любой ориентации Digital Crown!
    public static func isBowArmRaised(gravX: Double, gravY: Double, gravZ: Double, isStringHand: Bool = false) -> Bool {
        // Когда рука опущена вдоль тела, продольная ось ремешка/предплечья направлена вертикально вниз/вверх -> |gravX| близок к 0.85..1.0.
        // Когда рука поднята в стойку лучника горизонтально к мишени, ось предплечья горизонтальна -> |gravX| < 0.52 (угол к горизонту < ~31°)!
        let norm = max(0.5, sqrt(gravX * gravX + gravY * gravY + gravZ * gravZ))
        let nx = abs(gravX) / norm
        return isStringHand ? (nx < 0.65) : (nx < 0.52)
    }

    /// Вычисление угла завала лука (Cant / Roll, в градусах) относительно опорного вектора гравитации в момент начала прицеливания
    public static func computeRelativeCantDegrees(
        currentGrav: (x: Double, y: Double, z: Double),
        referenceGrav: (x: Double, y: Double, z: Double)?
    ) -> Double {
        let rollCur = atan2(currentGrav.y, -currentGrav.z) * (180.0 / .pi)
        guard let ref = referenceGrav else {
            return 0.0
        }
        let rollRef = atan2(ref.y, -ref.z) * (180.0 / .pi)
        var diff = rollCur - rollRef
        while diff > 180.0 { diff -= 360.0 }
        while diff < -180.0 { diff += 360.0 }
        return diff
    }

    /// Полный анализ окна прицеливания перед выпуском: угловая кучность в MOA, виртуальный трек мушки (Aim Trace), детектор срыва и спектр тремора
    public static func analyzeAimWindow(
        samples: [IMUSample],
        aimDuration: Double,
        referenceGravity: (x: Double, y: Double, z: Double)? = nil
    ) -> ShotWindowAnalysis {
        guard samples.count >= 6, let lastTs = samples.last?.timestamp else {
            return ShotWindowAnalysis(
                stabilityScore: 82.0,
                angularRMSMoa: 18.0,
                cantAngleDeg: 0.0,
                preReleaseFlinchScore: 1.0,
                techniqueTag: aimDuration < 0.55 ? .earlySnap : .cleanRelease,
                posturalSwayRatio: 0.55,
                aimTrace: []
            )
        }

        // 1. Выделяем чистое окно удержания [t_release - 1.20s ... t_release - 0.06s], отсекая переход из тяги и сам удар релиза
        let cleanEndTs = lastTs - 0.06
        let cleanStartTs = lastTs - 1.20
        let settled = samples.filter { $0.timestamp >= cleanStartTs && $0.timestamp <= cleanEndTs }
        let workingSamples = settled.count >= 5 ? settled : Array(samples.dropLast(1))

        // 2. Интегрируем угловую скорость гироскопа (тангаж и рыскание) в угловые минуты (1 рад = 3437.74677 MOA) с удалением линейного дрейфа нуля
        let radToMoa = 3437.74677
        let meanGyroY = workingSamples.reduce(0.0) { $0 + $1.gyroY } / Double(workingSamples.count)
        let meanGyroZ = workingSamples.reduce(0.0) { $0 + $1.gyroZ } / Double(workingSamples.count)

        var rawTrace: [(t: Double, yawMoa: Double, pitchMoa: Double)] = []
        var cumYaw = 0.0
        var cumPitch = 0.0
        rawTrace.append((t: workingSamples[0].timestamp - lastTs, yawMoa: 0.0, pitchMoa: 0.0))

        for i in 1..<workingSamples.count {
            let dt = max(0.001, min(0.1, workingSamples[i].timestamp - workingSamples[i - 1].timestamp))
            // Ось Z / Y в плоскости предплечья формируют горизонтальное и вертикальное качание мушки
            let dYaw = (workingSamples[i].gyroZ - meanGyroZ) * dt * radToMoa
            let dPitch = (workingSamples[i].gyroY - meanGyroY) * dt * radToMoa
            cumYaw += dYaw
            cumPitch += dPitch
            rawTrace.append((t: workingSamples[i].timestamp - lastTs, yawMoa: cumYaw, pitchMoa: cumPitch))
        }

        // Центрируем траекторию мушки вокруг средней точки прицеливания
        let meanYaw = rawTrace.reduce(0.0) { $0 + $1.yawMoa } / Double(rawTrace.count)
        let meanPitch = rawTrace.reduce(0.0) { $0 + $1.pitchMoa } / Double(rawTrace.count)
        let centeredTrace = rawTrace.map {
            AimTracePoint(relativeTime: $0.t, yawMoa: $0.yawMoa - meanYaw, pitchMoa: $0.pitchMoa - meanPitch)
        }

        // Сжимаем трек до <= 24 точек для компактной синхронизации WatchConnectivity
        let downsampledTrace: [AimTracePoint] = {
            guard centeredTrace.count > 24 else { return centeredTrace }
            var res: [AimTracePoint] = []
            let step = Double(centeredTrace.count - 1) / 23.0
            for k in 0..<24 {
                let idx = min(centeredTrace.count - 1, Int(round(Double(k) * step)))
                res.append(centeredTrace[idx])
            }
            return res
        }()

        // 3. Физическое угловое рассеивание RMS в угловых минутах (MOA) и экспоненциальный индекс стабильности 0..100%
        let sumSqMoa = centeredTrace.reduce(0.0) { $0 + ($1.yawMoa * $1.yawMoa + $1.pitchMoa * $1.pitchMoa) }
        let rmsMoa = sqrt(sumSqMoa / Double(max(1, centeredTrace.count)))
        // Эталон: <= 6 MOA (элита МСМК) -> ~95%, 18 MOA -> ~84%, 45 MOA -> ~63%, >90 MOA -> <35%
        let stabilityScore = max(0.0, min(100.0, 100.0 * exp(-0.0098 * rmsMoa)))

        // 4. Детектор предвыпускного срыва / подсада упора в окне [-130 мс ... -20 мс] перед импульсом
        let preReleaseWindow = samples.filter { $0.timestamp >= (lastTs - 0.13) && $0.timestamp <= (lastTs - 0.02) }
        let calmHoldWindow = samples.filter { $0.timestamp >= (lastTs - 0.95) && $0.timestamp < (lastTs - 0.18) }

        let calmGyroMean = calmHoldWindow.isEmpty
            ? 0.22
            : max(0.10, calmHoldWindow.reduce(0.0) { $0 + $1.gyroMagnitudeRadS } / Double(calmHoldWindow.count))
        let preGyroMean = preReleaseWindow.isEmpty
            ? calmGyroMean
            : preReleaseWindow.reduce(0.0) { $0 + $1.gyroMagnitudeRadS } / Double(preReleaseWindow.count)
        let flinchRatio = preGyroMean / calmGyroMean

        // 5. Угол завала лука (Cant)
        let refG = referenceGravity ?? workingSamples.first.map { ($0.gravX, $0.gravY, $0.gravZ) }
        let releaseSample = workingSamples.last ?? samples.last!
        let cantDeg = computeRelativeCantDegrees(
            currentGrav: (releaseSample.gravX, releaseSample.gravY, releaseSample.gravZ),
            referenceGrav: refG
        )

        // 6. Спектральное отношение постурального качания (0.5–2.5 Гц) к нейромышечному тремору (6–12 Гц) через прямое ДПФ (Гоэрцель)
        let gyroSeries = workingSamples.map { $0.gyroMagnitudeRadS }
        let totalSpan = max(0.25, (workingSamples.last?.timestamp ?? 1.0) - (workingSamples.first?.timestamp ?? 0.0))
        let fs = Double(workingSamples.count) / totalSpan
        let lowBandPower = bandPowerDFT(signal: gyroSeries, sampleRate: fs, frequencies: [1.0, 1.75, 2.5])
        let highBandPower = bandPowerDFT(signal: gyroSeries, sampleRate: fs, frequencies: [6.5, 8.5, 10.5])
        let totalBand = lowBandPower + highBandPower
        let swayRatio = totalBand > 1e-9 ? (lowBandPower / totalBand) : 0.5

        // 7. Классификация техники выстрела
        let tag: TechniqueDiagnosisTag = {
            if aimDuration > 0 && aimDuration < 0.55 {
                return .earlySnap
            }
            if aimDuration > 6.5 {
                return .overheld
            }
            if abs(cantDeg) >= 5.5 {
                return .excessiveCant
            }
            if flinchRatio >= 2.35 && !preReleaseWindow.isEmpty {
                let pitchSurge = preReleaseWindow.reduce(0.0) { $0 + abs($1.gyroY) }
                let yawSurge = preReleaseWindow.reduce(0.0) { $0 + abs($1.gyroZ) }
                return pitchSurge >= yawSurge ? .bowArmDrop : .lateralPluck
            }
            return .cleanRelease
        }()

        return ShotWindowAnalysis(
            stabilityScore: stabilityScore,
            angularRMSMoa: rmsMoa,
            cantAngleDeg: cantDeg,
            preReleaseFlinchScore: flinchRatio,
            techniqueTag: tag,
            posturalSwayRatio: swayRatio,
            aimTrace: downsampledTrace
        )
    }

    /// Сводный расчет ритмичности кликера (CV%) и персональной пульсовой зоны десяток по массиву выстрелов
    public static func analyzeSessionInsights(shots: [ShotBiomechanics]) -> SessionBiomechanicsInsights? {
        guard !shots.isEmpty else { return nil }

        let validAims = shots.map { $0.aimDuration }.filter { $0 > 0.2 }
        let meanAim = validAims.isEmpty ? 0.0 : validAims.reduce(0.0, +) / Double(validAims.count)
        let sdAim: Double = {
            guard validAims.count >= 2 else { return 0.0 }
            let variance = validAims.reduce(0.0) { $0 + pow($1 - meanAim, 2) } / Double(validAims.count - 1)
            return sqrt(variance)
        }()
        let cvPercent = meanAim > 0.05 ? (sdAim / meanAim) * 100.0 : 0.0

        // Персональная пульсовая зона десяток (межквартильный коридор ЧСС на выстрелах в 10 / X)
        let topScoreHrs = shots.compactMap { shot -> Double? in
            guard let sc = shot.score, sc.points >= 10, let hr = shot.heartRateBpm, hr > 40 else { return nil }
            return hr
        }.sorted()

        let optimalHrRange: ClosedRange<Double>? = {
            guard topScoreHrs.count >= 3 else { return nil }
            let q1 = topScoreHrs[max(0, topScoreHrs.count / 4)]
            let q3 = topScoreHrs[min(topScoreHrs.count - 1, (topScoreHrs.count * 3) / 4)]
            let low = floor(min(q1, q3 - 2.0))
            let high = ceil(max(q3, low + 4.0))
            return low...high
        }()

        let hrDeltas = shots.compactMap { $0.heartRateDeltaBpm }
        let meanHrDelta = hrDeltas.isEmpty ? nil : (hrDeltas.reduce(0.0, +) / Double(hrDeltas.count))

        let taggedShots = shots.compactMap { $0.techniqueTag }
        let cleanPct: Double = {
            if taggedShots.isEmpty {
                let goodCount = shots.filter { $0.stabilityScore >= 75.0 }.count
                return Double(goodCount) / Double(shots.count) * 100.0
            }
            let cleanCount = taggedShots.filter { $0 == .cleanRelease }.count
            return Double(cleanCount) / Double(taggedShots.count) * 100.0
        }()

        return SessionBiomechanicsInsights(
            meanAimDuration: meanAim,
            sdAimDuration: sdAim,
            aimConsistencyCVPercent: cvPercent,
            optimalHeartRateRangeBpm: optimalHrRange,
            meanCardiacDecelerationBpm: meanHrDelta,
            cleanReleasePercent: cleanPct
        )
    }

    private static func bandPowerDFT(signal: [Double], sampleRate: Double, frequencies: [Double]) -> Double {
        guard signal.count >= 6, sampleRate > 4.0 else { return 0.0 }
        let n = Double(signal.count)
        let mean = signal.reduce(0.0, +) / n
        let centered = signal.map { $0 - mean }

        var totalPower = 0.0
        for freq in frequencies where freq < sampleRate * 0.48 {
            var re = 0.0
            var im = 0.0
            let omega = 2.0 * Double.pi * freq / sampleRate
            for (k, x) in centered.enumerated() {
                // Окно Ханна для подавления спектральной утечки на коротком окне удержания
                let hann = 0.5 * (1.0 - cos(2.0 * Double.pi * Double(k) / max(1.0, n - 1.0)))
                let xw = x * hann
                let angle = omega * Double(k)
                re += xw * cos(angle)
                im -= xw * sin(angle)
            }
            totalPower += (re * re + im * im) / (n * n)
        }
        return totalPower
    }
}
