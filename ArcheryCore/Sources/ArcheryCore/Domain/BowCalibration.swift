import Foundation

public struct TimeSeriesSample: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var relativeTime: Double // 0.0 ... 1.0s
    public var accelMagnitude: Double // Mean G
    public var gyroMagnitude: Double // Mean rad/s
    public var minAccelG: Double // Envelope lower bound
    public var maxAccelG: Double // Envelope upper bound
    public var minGyroRadS: Double // Envelope lower bound
    public var maxGyroRadS: Double // Envelope upper bound
    
    public init(
        relativeTime: Double,
        accelMagnitude: Double,
        gyroMagnitude: Double,
        minAccelG: Double = 0.0,
        maxAccelG: Double = 0.0,
        minGyroRadS: Double = 0.0,
        maxGyroRadS: Double = 0.0
    ) {
        self.relativeTime = relativeTime
        self.accelMagnitude = accelMagnitude
        self.gyroMagnitude = gyroMagnitude
        self.minAccelG = minAccelG
        self.maxAccelG = maxAccelG
        self.minGyroRadS = minGyroRadS
        self.maxGyroRadS = maxGyroRadS
    }
}

public struct CalibrationPoint: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var time: Double
    public var accelMagnitude: Double
    public var gyroMagnitude: Double
    
    public init(id: UUID = UUID(), time: Double, accelMagnitude: Double, gyroMagnitude: Double) {
        self.id = id
        self.time = time
        self.accelMagnitude = accelMagnitude
        self.gyroMagnitude = gyroMagnitude
    }
}

public struct ShotCalibrationRecording: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var shotNumber: Int
    public var points: [CalibrationPoint]
    public var selectedPeakTime: Double
    public var peakAccelG: Double
    public var gyroAtPeak: Double
    
    public init(
        id: UUID = UUID(),
        shotNumber: Int,
        points: [CalibrationPoint],
        selectedPeakTime: Double,
        peakAccelG: Double,
        gyroAtPeak: Double
    ) {
        self.id = id
        self.shotNumber = shotNumber
        self.points = points
        self.selectedPeakTime = selectedPeakTime
        self.peakAccelG = peakAccelG
        self.gyroAtPeak = gyroAtPeak
    }

    /// Прореживает сырую запись до компактного шага (~20 Гц), чтобы не превышать лимит 64 KB WatchConnectivity
    public func downsampled(maxPoints: Int = 100) -> ShotCalibrationRecording {
        guard points.count > maxPoints, maxPoints >= 10 else { return self }
        var compact: [CalibrationPoint] = []
        let step = Double(points.count - 1) / Double(maxPoints - 1)
        for i in 0..<maxPoints {
            let idx = min(points.count - 1, Int(round(Double(i) * step)))
            compact.append(points[idx])
        }
        // Гарантируем сохранение точки пика
        if let peakPoint = points.min(by: { abs($0.time - selectedPeakTime) < abs($1.time - selectedPeakTime) }),
           !compact.contains(where: { abs($0.time - peakPoint.time) < 0.005 }) {
            compact.append(peakPoint)
            compact.sort { $0.time < $1.time }
        }
        return ShotCalibrationRecording(
            id: id,
            shotNumber: shotNumber,
            points: compact,
            selectedPeakTime: selectedPeakTime,
            peakAccelG: peakAccelG,
            gyroAtPeak: gyroAtPeak
        )
    }
}

public struct BowCalibration: Codable, Equatable, Sendable {
    public var minRecoilG: Double
    public var maxRecoilG: Double
    public var avgRecoilG: Double
    public var minGyroRadS: Double
    public var maxGyroRadS: Double
    public var avgGyroRadS: Double
    public var tolerancePercent: Double
    public var calibratedShotsCount: Int
    public var lastCalibratedAt: Date?
    public var minHoldDurationSeconds: TimeInterval
    
    // 1.0-second time series profile (21 samples, 0.05s step from t = 0.0 to 1.0s)
    // Pre-release hold (0.0 - 0.3s) -> Release spike (0.3s) -> Recoil follow-through (0.3 - 1.0s)
    public var timeSeriesCurve: [TimeSeriesSample]
    public var templateWindowDuration: Double // 1.0 second
    public var releaseOffsetInWindow: Double // 0.3 seconds
    
    // Raw 3-shot recordings for fine-tuning on iOS
    public var rawRecordings: [ShotCalibrationRecording]
    
    public init(
        minRecoilG: Double = 1.8,
        maxRecoilG: Double = 3.6,
        avgRecoilG: Double = 2.7,
        minGyroRadS: Double = 2.0,
        maxGyroRadS: Double = 5.2,
        avgGyroRadS: Double = 3.6,
        tolerancePercent: Double = 30.0,
        calibratedShotsCount: Int = 0,
        lastCalibratedAt: Date? = nil,
        minHoldDurationSeconds: TimeInterval = 0.8,
        timeSeriesCurve: [TimeSeriesSample] = [],
        templateWindowDuration: Double = 1.0,
        releaseOffsetInWindow: Double = 0.3,
        rawRecordings: [ShotCalibrationRecording] = []
    ) {
        self.minRecoilG = minRecoilG
        self.maxRecoilG = maxRecoilG
        self.avgRecoilG = avgRecoilG
        self.minGyroRadS = minGyroRadS
        self.maxGyroRadS = maxGyroRadS
        self.avgGyroRadS = avgGyroRadS
        self.tolerancePercent = tolerancePercent
        self.calibratedShotsCount = calibratedShotsCount
        self.lastCalibratedAt = lastCalibratedAt
        self.minHoldDurationSeconds = minHoldDurationSeconds
        self.timeSeriesCurve = timeSeriesCurve
        self.templateWindowDuration = templateWindowDuration
        self.releaseOffsetInWindow = releaseOffsetInWindow
        self.rawRecordings = rawRecordings
    }

    enum CodingKeys: String, CodingKey {
        case minRecoilG, maxRecoilG, avgRecoilG
        case minGyroRadS, maxGyroRadS, avgGyroRadS
        case tolerancePercent, calibratedShotsCount, lastCalibratedAt
        case minHoldDurationSeconds
        case timeSeriesCurve, templateWindowDuration, releaseOffsetInWindow
        case rawRecordings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        minRecoilG = try container.decodeIfPresent(Double.self, forKey: .minRecoilG) ?? 1.8
        maxRecoilG = try container.decodeIfPresent(Double.self, forKey: .maxRecoilG) ?? 3.6
        avgRecoilG = try container.decodeIfPresent(Double.self, forKey: .avgRecoilG) ?? 2.7
        minGyroRadS = try container.decodeIfPresent(Double.self, forKey: .minGyroRadS) ?? 2.0
        maxGyroRadS = try container.decodeIfPresent(Double.self, forKey: .maxGyroRadS) ?? 5.2
        avgGyroRadS = try container.decodeIfPresent(Double.self, forKey: .avgGyroRadS) ?? 3.6
        tolerancePercent = try container.decodeIfPresent(Double.self, forKey: .tolerancePercent) ?? 30.0
        calibratedShotsCount = try container.decodeIfPresent(Int.self, forKey: .calibratedShotsCount) ?? 0
        lastCalibratedAt = try container.decodeIfPresent(Date.self, forKey: .lastCalibratedAt)
        minHoldDurationSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .minHoldDurationSeconds) ?? 0.8
        timeSeriesCurve = try container.decodeIfPresent([TimeSeriesSample].self, forKey: .timeSeriesCurve) ?? []
        templateWindowDuration = try container.decodeIfPresent(Double.self, forKey: .templateWindowDuration) ?? 1.0
        releaseOffsetInWindow = try container.decodeIfPresent(Double.self, forKey: .releaseOffsetInWindow) ?? 0.3
        rawRecordings = try container.decodeIfPresent([ShotCalibrationRecording].self, forKey: .rawRecordings) ?? []
    }
    
    public var effectiveMinG: Double {
        max(0.8, minRecoilG * (1.0 - tolerancePercent / 100.0))
    }
    
    public var effectiveMaxG: Double {
        maxRecoilG * (1.0 + tolerancePercent / 100.0)
    }
    
    public var effectiveMinGyro: Double {
        max(0.5, minGyroRadS * (1.0 - tolerancePercent / 100.0))
    }
    
    public var recoilThresholdG: Double {
        get { effectiveMinG }
        set {
            let factor = max(0.1, 1.0 - tolerancePercent / 100.0)
            let clamped = max(0.8, newValue)
            minRecoilG = clamped / factor
            if avgRecoilG < minRecoilG { avgRecoilG = minRecoilG }
            if maxRecoilG < avgRecoilG { maxRecoilG = avgRecoilG * 1.25 }
        }
    }
    
    public var gyroThresholdRadS: Double {
        get { effectiveMinGyro }
        set {
            let factor = max(0.1, 1.0 - tolerancePercent / 100.0)
            let clamped = max(0.5, newValue)
            minGyroRadS = clamped / factor
            if avgGyroRadS < minGyroRadS { avgGyroRadS = minGyroRadS }
            if maxGyroRadS < avgGyroRadS { maxGyroRadS = avgGyroRadS * 1.25 }
        }
    }
    
    public var minHoldDuration: TimeInterval {
        get { minHoldDurationSeconds }
        set { minHoldDurationSeconds = max(0.2, newValue) }
    }
    
    public var hasTimeSeriesTemplate: Bool {
        !timeSeriesCurve.isEmpty
    }

    /// Возвращает облегченную копию без громоздких сырых записей для фоновой синхронизации через WCSession applicationContext (< 4 KB)
    public func strippedForSync() -> BowCalibration {
        var copy = self
        copy.rawRecordings = []
        return copy
    }
    
    // MARK: - 1.0-Second Window Extraction
    public static func extract1_0sWindow(from points: [CalibrationPoint], centeredAt peakTime: Double) -> [CalibrationPoint] {
        guard !points.isEmpty else { return [] }
        let startTime = max(0.0, peakTime - 0.3)
        var resampled: [CalibrationPoint] = []
        let numSteps = 20 // 21 points (step = 0.05s)
        let stepDuration = 1.0 / Double(numSteps)
        
        for i in 0...numSteps {
            let relTime = Double(i) * stepDuration
            let absTime = startTime + relTime
            let nearest = points.min(by: { abs($0.time - absTime) < abs($1.time - absTime) })
            let acc = nearest?.accelMagnitude ?? 0.1
            let gyro = nearest?.gyroMagnitude ?? 0.2
            resampled.append(CalibrationPoint(time: relTime, accelMagnitude: acc, gyroMagnitude: gyro))
        }
        return resampled
    }
    
    // MARK: - Recompute Calibration from 3 Shots
    public static func computeFromRecordings(
        _ recordings: [ShotCalibrationRecording],
        tolerancePercent: Double = 25.0
    ) -> BowCalibration {
        guard !recordings.isEmpty else {
            return BowCalibration(tolerancePercent: tolerancePercent)
        }
        
        let peaksG = recordings.map { $0.peakAccelG }
        let gyros = recordings.map { $0.gyroAtPeak }
        
        let minG = peaksG.min() ?? 2.0
        let maxG = peaksG.max() ?? 3.8
        let avgG = peaksG.reduce(0.0, +) / Double(peaksG.count)
        
        let minGyro = gyros.min() ?? 2.0
        let maxGyro = gyros.max() ?? 5.5
        let avgGyro = gyros.reduce(0.0, +) / Double(gyros.count)
        
        let extractedCurves = recordings.map { rec in
            extract1_0sWindow(from: rec.points, centeredAt: rec.selectedPeakTime)
        }
        
        var timeSeriesCurve: [TimeSeriesSample] = []
        let numSteps = 20
        
        for step in 0...numSteps {
            let relTime = Double(step) * 0.05
            var accelsAtStep: [Double] = []
            var gyrosAtStep: [Double] = []
            
            for curve in extractedCurves {
                if step < curve.count {
                    accelsAtStep.append(curve[step].accelMagnitude)
                    gyrosAtStep.append(curve[step].gyroMagnitude)
                }
            }
            
            let avgAcc = accelsAtStep.isEmpty ? 0.1 : accelsAtStep.reduce(0.0, +) / Double(accelsAtStep.count)
            let minAcc = accelsAtStep.min() ?? (avgAcc * 0.7)
            let maxAcc = accelsAtStep.max() ?? (avgAcc * 1.3)
            
            let avgGyr = gyrosAtStep.isEmpty ? 0.2 : gyrosAtStep.reduce(0.0, +) / Double(gyrosAtStep.count)
            let minGyr = gyrosAtStep.min() ?? (avgGyr * 0.7)
            let maxGyr = gyrosAtStep.max() ?? (avgGyr * 1.3)
            
            timeSeriesCurve.append(
                TimeSeriesSample(
                    relativeTime: relTime,
                    accelMagnitude: avgAcc,
                    gyroMagnitude: avgGyr,
                    minAccelG: minAcc,
                    maxAccelG: maxAcc,
                    minGyroRadS: minGyr,
                    maxGyroRadS: maxGyr
                )
            )
        }
        
        let compactRecordings = recordings.map { $0.downsampled(maxPoints: 100) }

        return BowCalibration(
            minRecoilG: minG,
            maxRecoilG: maxG,
            avgRecoilG: avgG,
            minGyroRadS: minGyro,
            maxGyroRadS: maxGyro,
            avgGyroRadS: avgGyro,
            tolerancePercent: tolerancePercent,
            calibratedShotsCount: recordings.count,
            lastCalibratedAt: Date(),
            timeSeriesCurve: timeSeriesCurve,
            templateWindowDuration: 1.0,
            releaseOffsetInWindow: 0.3,
            rawRecordings: compactRecordings
        )
    }
    
    // MARK: - Baseline Fallback Recordings Generator
    public static func defaultRecordings(peakRecoilG: Double = 2.8) -> [ShotCalibrationRecording] {
        var recs: [ShotCalibrationRecording] = []
        let shotOffsets = [3.2, 3.45, 3.15]
        let gOffsets = [peakRecoilG * 0.95, peakRecoilG * 1.05, peakRecoilG * 1.0]
        let gyroOffsets = [4.2, 4.6, 4.4]
        
        for shotNum in 1...3 {
            let peakTime = shotOffsets[shotNum - 1]
            let targetPeakG = gOffsets[shotNum - 1]
            let targetGyro = gyroOffsets[shotNum - 1]
            var pts: [CalibrationPoint] = []
            
            for step in 0...100 {
                let t = Double(step) * 0.05
                let dt = abs(t - peakTime)
                let acc: Double
                let gyro: Double
                
                if dt < 0.15 {
                    let spike = (1.0 - (dt / 0.15))
                    acc = targetPeakG * spike + 0.12
                    gyro = targetGyro * spike + 0.25
                } else if t > 1.2 && t < peakTime {
                    acc = 0.08 + (Double(step % 4) * 0.008)
                    gyro = 0.22 + (Double(step % 3) * 0.01)
                } else {
                    acc = 0.24 + (Double(step % 5) * 0.015)
                    gyro = 0.75 + (Double(step % 4) * 0.02)
                }
                pts.append(CalibrationPoint(time: t, accelMagnitude: acc, gyroMagnitude: gyro))
            }
            
            recs.append(
                ShotCalibrationRecording(
                    shotNumber: shotNum,
                    points: pts,
                    selectedPeakTime: peakTime,
                    peakAccelG: targetPeakG,
                    gyroAtPeak: targetGyro
                )
            )
        }
        return recs
    }
}
