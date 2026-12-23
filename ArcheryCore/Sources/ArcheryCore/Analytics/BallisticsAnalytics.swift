import Foundation

/// Аналитика кучности стрельбы, расчет СТП, R50/R95, внешней баллистики прицела и отбора древков стрел
public struct BallisticsAnalytics: Sendable {

    /// Точка в декартовых координатах (в миллиметрах относительно центра мишени / спота)
    public struct PointMm: Hashable, Sendable {
        public let x: Double
        public let y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }

        public var distanceFromCenter: Double {
            return sqrt(x * x + y * y)
        }
    }

    /// Рекомендация по смещению мушки прицела (правило «мушка за стрелой»)
    public struct SightAdjustment: Sendable, Equatable {
        public let horizontalClicks: Double
        public let verticalClicks: Double
        public let moveRight: Bool
        public let moveDown: Bool

        public var formattedSummary: String {
            let hDir = moveRight
                ? L10n.tr("→ Вправо", "→ Right")
                : L10n.tr("← Влево", "← Left")
            let vDir = moveDown
                ? L10n.tr("↓ Вниз", "↓ Down")
                : L10n.tr("↑ Вверх", "↑ Up")
            let unit = L10n.tr("кл.", "cl.")
            return String(format: "%@ %.1f %@  •  %@ %.1f %@", hDir, horizontalClicks, unit, vDir, verticalClicks, unit)
        }
    }

    /// Анализ индивидуальной стрелы по номеру древка (#1..#12) для выявления «отрывных» стрел
    public struct ShaftPerformance: Sendable, Identifiable, Equatable {
        public var id: Int { arrowNumber }
        public let arrowNumber: Int
        public let shotCount: Int
        public let averageScore: Double
        public let localMpiMm: PointMm
        /// Смещение СТП данной стрелы относительно общей СТП всего комплекта (мм)
        public let offsetFromGroupMpiMm: PointMm
        /// Радиальное отклонение древка от общей СТП в единицах Sigma комплекта
        public let radialZScore: Double
        /// Является ли стрела статистическим выбросом («отрывное древко», требующее проверки хвостовика/пера/спайна)
        public let isOutlierRogue: Bool
    }

    /// Результаты анализа группы стрел
    public struct GroupAnalysis: Sendable {
        public let centerOfImpactMm: PointMm
        public let centerOfImpactNormalized: PointMm
        public let extremeSpreadMm: Double
        public let groupRadiusMm: Double
        public let sigmaXMm: Double
        public let sigmaYMm: Double
        public let r50Mm: Double
        public let r95Mm: Double
        public let arrowCount: Int

        public var standardDeviationX: Double { sigmaXMm }
        public var standardDeviationY: Double { sigmaYMm }

        /// Расчет поправки прицела в кликах по смещению СТП (правило «двигай мушку в сторону группы»)
        public func sightAdjustment(
            distanceMeters: Double,
            sightExtensionMeters: Double = 0.85,
            mmPerClick: Double = 0.20
        ) -> SightAdjustment {
            let safeDistance = max(5.0, distanceMeters)
            let safeExtension = max(0.3, sightExtensionMeters)
            let safeClickMm = max(0.02, mmPerClick)

            let targetShiftPerClickMm = safeClickMm * (safeDistance / safeExtension)
            let hClicks = abs(centerOfImpactMm.x) / targetShiftPerClickMm
            let vClicks = abs(centerOfImpactMm.y) / targetShiftPerClickMm

            return SightAdjustment(
                horizontalClicks: hClicks,
                verticalClicks: vClicks,
                moveRight: centerOfImpactMm.x >= 0,
                moveDown: centerOfImpactMm.y >= 0
            )
        }
    }

    /// Перевод одного попадания в физические миллиметры относительно центра мишени (или локального центра спота на тройнике)
    public static func pointInMillimeters(for hit: ArrowHit, targetFace: TargetFace) -> PointMm? {
        guard let normX = hit.normalizedX, let normY = hit.normalizedY else { return nil }

        switch targetFace {
        case .wa40_triple_vertical, .wa60_triple_vertical:
            let spotScale = 0.31
            let offsets = [-0.65, 0.0, 0.65]
            let resolvedOffset: Double
            if let idx = hit.spotIndex, offsets.indices.contains(idx) {
                resolvedOffset = offsets[idx]
            } else {
                resolvedOffset = offsets.min(by: { abs(normY - $0) < abs(normY - $1) }) ?? 0.0
            }
            let localNormX = normX / spotScale
            let localNormY = (normY - resolvedOffset) / spotScale
            let spotRadiusMm = targetFace.canvasOuterRingRadiusMillimeters
            return PointMm(x: localNormX * spotRadiusMm, y: localNormY * spotRadiusMm)

        case .wa40_triple_triangular:
            let spotScale = 0.34
            let spots: [(cx: Double, cy: Double)] = [
                (0.0, -0.46),
                (-0.42, 0.38),
                (0.42, 0.38)
            ]
            let resolvedSpot: (cx: Double, cy: Double)
            if let idx = hit.spotIndex, spots.indices.contains(idx) {
                resolvedSpot = spots[idx]
            } else {
                resolvedSpot = spots.min(by: {
                    let d1 = pow(normX - $0.cx, 2) + pow(normY - $0.cy, 2)
                    let d2 = pow(normX - $1.cx, 2) + pow(normY - $1.cy, 2)
                    return d1 < d2
                }) ?? spots[0]
            }
            let localNormX = (normX - resolvedSpot.cx) / spotScale
            let localNormY = (normY - resolvedSpot.cy) / spotScale
            let spotRadiusMm = targetFace.canvasOuterRingRadiusMillimeters
            return PointMm(x: localNormX * spotRadiusMm, y: localNormY * spotRadiusMm)

        case .wa122, .wa80_6ring, .wa80_5ring, .wa80_10ring, .wa60, .wa40_single, .waField:
            let outerRadiusMm = targetFace.canvasOuterRingRadiusMillimeters
            return PointMm(x: normX * outerRadiusMm, y: normY * outerRadiusMm)
        }
    }

    /// Расчет баллистического анализа одной серии / тренировки
    public static func analyzeGroup(hits: [ArrowHit], targetFace: TargetFace) -> GroupAnalysis? {
        let validPoints = hits.compactMap { pointInMillimeters(for: $0, targetFace: targetFace) }
        return computeAnalysis(from: validPoints, referenceOuterRadiusMm: targetFace.canvasOuterRingRadiusMillimeters)
    }

    /// Расчет сводного баллистического анализа по нескольким тренировкам с разными мишенями
    public static func analyzeSessions(_ sessions: [(hits: [ArrowHit], targetFace: TargetFace)]) -> GroupAnalysis? {
        let validPoints: [PointMm] = sessions.flatMap { entry in
            entry.hits.compactMap { pointInMillimeters(for: $0, targetFace: entry.targetFace) }
        }
        let refRadius = sessions.first?.targetFace.canvasOuterRingRadiusMillimeters ?? TargetFace.wa122.canvasOuterRingRadiusMillimeters
        return computeAnalysis(from: validPoints, referenceOuterRadiusMm: refRadius)
    }

    /// Анализ кучности по индивидуальным номерам стрел (#1..#12) и автоматический поиск «отрывных» древков
    public static func analyzeShaftConsistency(hits: [ArrowHit], targetFace: TargetFace) -> [ShaftPerformance] {
        let numberedHits = hits.filter { $0.arrowNumber != nil }
        guard !numberedHits.isEmpty else { return [] }

        let allPoints = numberedHits.compactMap { pointInMillimeters(for: $0, targetFace: targetFace) }
        let globalMeanX = allPoints.isEmpty ? 0.0 : allPoints.reduce(0.0) { $0 + $1.x } / Double(allPoints.count)
        let globalMeanY = allPoints.isEmpty ? 0.0 : allPoints.reduce(0.0) { $0 + $1.y } / Double(allPoints.count)

        let globalSigma: Double = {
            guard allPoints.count >= 3 else { return 25.0 }
            let div = Double(allPoints.count - 1)
            let vx = allPoints.reduce(0.0) { $0 + pow($1.x - globalMeanX, 2) } / div
            let vy = allPoints.reduce(0.0) { $0 + pow($1.y - globalMeanY, 2) } / div
            return max(8.0, 0.5 * (sqrt(vx) + sqrt(vy)))
        }()

        let grouped = Dictionary(grouping: numberedHits) { $0.arrowNumber! }
        var results: [ShaftPerformance] = []

        for (num, shaftHits) in grouped {
            let avgPts = Double(shaftHits.reduce(0) { $0 + $1.score.points }) / Double(shaftHits.count)
            let ptsMm = shaftHits.compactMap { pointInMillimeters(for: $0, targetFace: targetFace) }

            let mx = ptsMm.isEmpty ? globalMeanX : ptsMm.reduce(0.0) { $0 + $1.x } / Double(ptsMm.count)
            let my = ptsMm.isEmpty ? globalMeanY : ptsMm.reduce(0.0) { $0 + $1.y } / Double(ptsMm.count)
            let offX = mx - globalMeanX
            let offY = my - globalMeanY
            let radialOffset = sqrt(offX * offX + offY * offY)
            let zScore = radialOffset / globalSigma

            // Статистический критерий отрывной стрелы: >= 3 выстрелов с координатами и увод СТП древка > 1.55 sigma (или падение очков > 1.3)
            let globalAvgScore = Double(numberedHits.reduce(0) { $0 + $1.score.points }) / Double(numberedHits.count)
            let isRogue = (ptsMm.count >= 3 && zScore >= 1.55) || (shaftHits.count >= 3 && (globalAvgScore - avgPts) >= 1.35)

            results.append(
                ShaftPerformance(
                    arrowNumber: num,
                    shotCount: shaftHits.count,
                    averageScore: avgPts,
                    localMpiMm: PointMm(x: mx, y: my),
                    offsetFromGroupMpiMm: PointMm(x: offX, y: offY),
                    radialZScore: zScore,
                    isOutlierRogue: isRogue
                )
            )
        }

        return results.sorted { $0.arrowNumber < $1.arrowNumber }
    }

    private static func computeAnalysis(from validPoints: [PointMm], referenceOuterRadiusMm: Double) -> GroupAnalysis? {
        guard validPoints.count >= 2 else { return nil }

        let count = Double(validPoints.count)
        let meanX = validPoints.reduce(0.0) { $0 + $1.x } / count
        let meanY = validPoints.reduce(0.0) { $0 + $1.y } / count
        let ctp = PointMm(x: meanX, y: meanY)

        var maxDistance = 0.0
        for i in 0..<validPoints.count {
            for j in (i + 1)..<validPoints.count {
                let dx = validPoints[i].x - validPoints[j].x
                let dy = validPoints[i].y - validPoints[j].y
                let dist = sqrt(dx * dx + dy * dy)
                if dist > maxDistance {
                    maxDistance = dist
                }
            }
        }

        let maxRadiusFromCtp = validPoints.reduce(0.0) { currentMax, point in
            let dx = point.x - meanX
            let dy = point.y - meanY
            return max(currentMax, sqrt(dx * dx + dy * dy))
        }

        let sampleDivisor = max(1.0, count - 1.0)
        let varianceX = validPoints.reduce(0.0) { $0 + pow($1.x - meanX, 2) } / sampleDivisor
        let varianceY = validPoints.reduce(0.0) { $0 + pow($1.y - meanY, 2) } / sampleDivisor
        let sigmaX = sqrt(varianceX)
        let sigmaY = sqrt(varianceY)

        let meanRadialSigma = 0.5 * (sigmaX + sigmaY)
        let r50 = 1.1774 * meanRadialSigma
        let r95 = 2.4477 * meanRadialSigma

        let safeRadiusMm = max(1.0, referenceOuterRadiusMm)
        let ctpNormalized = PointMm(x: meanX / safeRadiusMm, y: meanY / safeRadiusMm)

        return GroupAnalysis(
            centerOfImpactMm: ctp,
            centerOfImpactNormalized: ctpNormalized,
            extremeSpreadMm: maxDistance,
            groupRadiusMm: maxRadiusFromCtp,
            sigmaXMm: sigmaX,
            sigmaYMm: sigmaY,
            r50Mm: r50,
            r95Mm: r95,
            arrowCount: validPoints.count
        )
    }
}

// MARK: - Physics Sight Ballistics & Sight Tape Solver
/// Физический баллистический солвер прицельных меток и таблиц перехватов (String-Walking) с учетом гравитационного и аэродинамического падения стрелы
public struct SightBallisticsSolver: Sendable {

    public struct CalibrationMark: Sendable, Hashable {
        public let distanceMeters: Double
        public let elevationMark: Double

        public init(distanceMeters: Double, elevationMark: Double) {
            self.distanceMeters = distanceMeters
            self.elevationMark = elevationMark
        }
    }

    public struct SightTapeEntry: Sendable, Identifiable, Equatable {
        public var id: Int { Int(round(distanceMeters)) }
        public let distanceMeters: Double
        public let predictedMark: Double
        public let isMeasuredAnchor: Bool
        /// Ориентировочный перехват по тетиве ниже гнезда (мм) для Голого лука (Barebow String-Walking, ноль на 50м)
        public let barebowCrawlMm: Double
    }

    /// Предсказывает прицельную метку на любой дистанции по 1, 2 или >=3 опорным точкам с учетом квадратичной аэродинамической баллистики
    public static func estimateMark(
        for targetDistanceMeters: Double,
        marks: [CalibrationMark],
        estimatedArrowSpeedMps: Double = 62.0,
        sightExtensionMeters: Double = 0.85
    ) -> Double? {
        // Дедупликация по дистанции (сохраняем последнее значение во входном массиве)
        var deduped: [CalibrationMark] = []
        for m in marks {
            if let existingIdx = deduped.firstIndex(where: { abs($0.distanceMeters - m.distanceMeters) < 0.05 }) {
                deduped[existingIdx] = m
            } else {
                deduped.append(m)
            }
        }
        let sorted = deduped.sorted { $0.distanceMeters < $1.distanceMeters }
        guard !sorted.isEmpty else { return nil }

        // Точное совпадение с пристрелянной дистанцией
        if let exact = sorted.first(where: { abs($0.distanceMeters - targetDistanceMeters) < 0.1 }) {
            return exact.elevationMark
        }

        if sorted.count == 1 {
            return sorted[0].elevationMark
        }

        // >= 3 уникальных дистанций: метод наименьших квадратов для квадратичной баллистической кривой m(D) = c0 + c1*D + c2*D^2
        if sorted.count >= 3, let coeffs = fitQuadraticLeastSquares(sorted) {
            return coeffs.c0 + coeffs.c1 * targetDistanceMeters + coeffs.c2 * targetDistanceMeters * targetDistanceMeters
        }

        // 2 опорные дистанции: физическая баллистическая модель с учетом параболического проседания + аэродинамического торможения (~14% добавки к g/(2*v0^2))
        let p1 = sorted[0]
        let p2 = sorted[1]
        let d1 = p1.distanceMeters
        let d2 = p2.distanceMeters
        guard abs(d2 - d1) > 0.05 else { return p1.elevationMark }

        // Определяем знак шкалы прицела (у большинства прицелов с ростом дистанции число на шкале растет вниз, либо уменьшается)
        let rawSlope = (p2.elevationMark - p1.elevationMark) / (d2 - d1)
        let sign: Double = rawSlope >= 0 ? 1.0 : -1.0

        let v0 = max(35.0, min(115.0, estimatedArrowSpeedMps))
        let g = 9.80665
        // Аэродинамический коэффициент замедления стрелы на траектории (~0.0028 1/м)
        let dragFactor = 1.14
        // Угловое проседание tan(theta) ~ g*D / (2*v0^2); на шкале в мм (или делениях ~10мм):
        // Масштабируем квадратичный член пропорционально наблюдаемому масштабу шкалы пользователя между d1 и d2
        let physicalDropSlope = (g * dragFactor) / (2.0 * v0 * v0) * max(0.35, sightExtensionMeters) * 100.0 // см шкалы на метр
        let observedAbsSlope = abs(rawSlope)
        let scaleRatio = observedAbsSlope > 1e-5 ? (observedAbsSlope / max(1e-5, physicalDropSlope)) : 1.0
        // Умеренная нелинейность аэродинамического торможения на больших дистанциях: c2 ~ 0.0045 * scaleSlope
        let c2 = sign * min(abs(rawSlope) * 0.0065, 0.0035 * scaleRatio)
        let c1 = ((p2.elevationMark - p1.elevationMark) - c2 * (d2 * d2 - d1 * d1)) / (d2 - d1)
        let c0 = p1.elevationMark - c1 * d1 - c2 * d1 * d1

        return c0 + c1 * targetDistanceMeters + c2 * targetDistanceMeters * targetDistanceMeters
    }

    /// Генерация полной прицельной ленты (Sight Tape) и таблицы перехватов Barebow для дистанций [10..90м]
    public static func generateSightTape(
        marks: [CalibrationMark],
        distances: [Double] = [10, 15, 18, 20, 25, 30, 40, 50, 60, 70, 90],
        estimatedArrowSpeedMps: Double = 62.0,
        pointOnDistanceMeters: Double = 50.0,
        eyeToArrowAnchorMm: Double = 115.0,
        drawLengthMm: Double = 710.0
    ) -> [SightTapeEntry] {
        return distances.compactMap { dist in
            let pred = estimateMark(
                for: dist,
                marks: marks,
                estimatedArrowSpeedMps: estimatedArrowSpeedMps
            ) ?? 0.0
            let isAnchor = marks.contains { abs($0.distanceMeters - dist) < 0.15 }

            // Расчет перехвата по тетиве для Barebow (String-Walking): на pointOnDistance перехват = 0 мм; ближе — перехват вниз
            let v0 = max(35.0, estimatedArrowSpeedMps)
            let g = 9.80665
            let anglePointOn = (g * pointOnDistanceMeters) / (2.0 * v0 * v0)
            let angleDist = (g * dist) / (2.0 * v0 * v0)
            let crawl = max(0.0, (anglePointOn - angleDist) * drawLengthMm + (eyeToArrowAnchorMm * (1.0 - dist / max(10.0, pointOnDistanceMeters)) * 0.38))

            return SightTapeEntry(
                distanceMeters: dist,
                predictedMark: pred,
                isMeasuredAnchor: isAnchor,
                barebowCrawlMm: crawl
            )
        }
    }

    private static func fitQuadraticLeastSquares(_ pts: [CalibrationMark]) -> (c0: Double, c1: Double, c2: Double)? {
        let n = Double(pts.count)
        var sx = 0.0, sx2 = 0.0, sx3 = 0.0, sx4 = 0.0
        var sy = 0.0, sxy = 0.0, sx2y = 0.0

        for p in pts {
            let x = p.distanceMeters
            let y = p.elevationMark
            let x2 = x * x
            sx += x
            sx2 += x2
            sx3 += x2 * x
            sx4 += x2 * x2
            sy += y
            sxy += x * y
            sx2y += x2 * y
        }

        // Решение системы 3x3 методом Крамера
        let a11 = n,   a12 = sx,  a13 = sx2
        let a21 = sx,  a22 = sx2, a23 = sx3
        let a31 = sx2, a32 = sx3, a33 = sx4

        let det = a11 * (a22 * a33 - a23 * a32)
                - a12 * (a21 * a33 - a23 * a31)
                + a13 * (a21 * a32 - a22 * a31)
        guard abs(det) > 1e-6 else { return nil }

        let det0 = sy   * (a22 * a33 - a23 * a32)
                 - a12  * (sxy * a33 - a23 * sx2y)
                 + a13  * (sxy * a32 - a22 * sx2y)

        let det1 = a11  * (sxy * a33 - a23 * sx2y)
                 - sy   * (a21 * a33 - a23 * a31)
                 + a13  * (a21 * sx2y - sxy * a31)

        let det2 = a11  * (a22 * sx2y - sxy * a32)
                 - a12  * (a21 * sx2y - sxy * a31)
                 + sy   * (a21 * a32 - a22 * a31)

        return (det0 / det, det1 / det, det2 / det)
    }
}

// MARK: - Arrow Physics Calculator (FOC, Mass, Velocity, Kinetic Energy)
public struct ArrowPhysicsCalculator: Sendable {

    public struct ArrowBallisticsPassport: Sendable, Equatable {
        public let totalWeightGrains: Double
        public let focPercent: Double
        public let estimatedSpeedFps: Double
        public let estimatedSpeedMps: Double
        public let kineticEnergyJoules: Double
        public let momentumKgMps: Double
    }

    /// Полный расчет физики стрелы: общий вес (граны), баланс FOC (%), начальная скорость и кинетическая энергия
    public static func compute(
        lengthInches: Double,
        shaftGpi: Double,
        pointWeightGrains: Double,
        rearComponentsGrains: Double = 24.0, // хвостовик + перья + пин
        balancePointFromTipMm: Double? = nil,
        bowDrawWeightLbs: Double = 38.0,
        division: BowDivision = .recurve
    ) -> ArrowBallisticsPassport {
        let safeLenIn = max(20.0, min(35.0, lengthInches))
        let safeGpi = max(3.0, min(16.0, shaftGpi))
        let shaftGrains = safeLenIn * safeGpi
        let totalGrains = shaftGrains + max(40.0, pointWeightGrains) + max(5.0, rearComponentsGrains)

        let lengthMm = safeLenIn * 25.4
        let foc: Double
        if let measuredBalanceMm = balancePointFromTipMm, measuredBalanceMm > 50, measuredBalanceMm < lengthMm {
            // Классическая формула AMO FOC: ((L/2 - BalanceFromTip) / L) * 100%
            foc = ((lengthMm / 2.0 - measuredBalanceMm) / lengthMm) * 100.0
        } else {
            // Аналитический расчет центра масс стрелы из распределенной массы трубки, наконечника и оперения
            let cmFromTipInches = (pointWeightGrains * 0.4 + shaftGrains * (safeLenIn * 0.5) + rearComponentsGrains * (safeLenIn - 0.5)) / max(1.0, totalGrains)
            foc = ((safeLenIn * 0.5 - cmFromTipInches) / safeLenIn) * 100.0
        }

        // Оценка скорости вылета (AMO/IBO с поправкой на КПД типа лука и массу стрелы 5 gr/lb)
        let baseFpsAt5Gpp: Double = {
            switch division {
            case .compound: return 318.0
            case .recurve: return 212.0
            case .barebow: return 198.0
            case .longbow: return 176.0
            }
        }()
        let referenceGrains = max(120.0, bowDrawWeightLbs * 5.0)
        let grainDelta = totalGrains - referenceGrains
        // Каждые +3 грана сверх 5 GPP снижают скорость примерно на ~0.85 fps
        let estFps = max(110.0, min(360.0, baseFpsAt5Gpp - (grainDelta / 3.0) * 0.85 + (bowDrawWeightLbs - 38.0) * 1.15))
        let estMps = estFps * 0.3048

        let massKg = totalGrains * 0.00006479891
        let keJoules = 0.5 * massKg * estMps * estMps
        let momentum = massKg * estMps

        return ArrowBallisticsPassport(
            totalWeightGrains: totalGrains,
            focPercent: foc,
            estimatedSpeedFps: estFps,
            estimatedSpeedMps: estMps,
            kineticEnergyJoules: keJoules,
            momentumKgMps: momentum
        )
    }
}
