import Foundation
import CoreMotion
import ArcheryCore

public struct MotionSample: Sendable {
    public let timestamp: TimeInterval
    public let acceleration: CMAcceleration
    public let gravity: CMAcceleration
    public let rotationRate: CMRotationRate
    
    public init(
        timestamp: TimeInterval,
        acceleration: CMAcceleration,
        gravity: CMAcceleration = CMAcceleration(x: 0, y: 0, z: -1),
        rotationRate: CMRotationRate
    ) {
        self.timestamp = timestamp
        self.acceleration = acceleration
        self.gravity = gravity
        self.rotationRate = rotationRate
    }
    
    public var magnitude: Double {
        sqrt(acceleration.x * acceleration.x + acceleration.y * acceleration.y + acceleration.z * acceleration.z)
    }
    
    public var gyroMagnitude: Double {
        sqrt(rotationRate.x * rotationRate.x + rotationRate.y * rotationRate.y + rotationRate.z * rotationRate.z)
    }

    public func toDSPSample() -> BiomechanicsDSP.IMUSample {
        BiomechanicsDSP.IMUSample(
            timestamp: timestamp,
            userAccX: acceleration.x,
            userAccY: acceleration.y,
            userAccZ: acceleration.z,
            gravX: gravity.x,
            gravY: gravity.y,
            gravZ: gravity.z,
            gyroX: rotationRate.x,
            gyroY: rotationRate.y,
            gyroZ: rotationRate.z
        )
    }
}

public final class StabilityAnalyzer {
    private var samples: [MotionSample] = []
    private let maxCapacity: Int
    public var referenceGravity: (x: Double, y: Double, z: Double)?
    
    public init(maxCapacity: Int = 240) {
        self.maxCapacity = maxCapacity
    }
    
    public func reset() {
        samples.removeAll(keepingCapacity: true)
        referenceGravity = nil
    }
    
    public func addSample(_ sample: MotionSample) {
        if referenceGravity == nil {
            referenceGravity = (sample.gravity.x, sample.gravity.y, sample.gravity.z)
        }
        if samples.count >= maxCapacity {
            samples.removeFirst()
        }
        samples.append(sample)
    }

    /// Быстрый физически корректный расчет текущей стабильности в угловых минутах (MOA) для живого индикатора на часах
    public func computeStability() -> (score: Double, variance: Double) {
        guard samples.count >= 4 else {
            return (score: 86.0, variance: 0.03)
        }
        let recent = samples.suffix(80)
        let count = Double(recent.count)
        let meanGY = recent.reduce(0.0) { $0 + $1.rotationRate.y } / count
        let meanGZ = recent.reduce(0.0) { $0 + $1.rotationRate.z } / count
        let angularVarRadS2 = recent.reduce(0.0) {
            let dy = $1.rotationRate.y - meanGY
            let dz = $1.rotationRate.z - meanGZ
            return $0 + dy * dy + dz * dz
        } / max(1.0, count - 1.0)
        let rmsRadS = sqrt(angularVarRadS2)
        // Оценка эквивалентного углового разброса в MOA за ~0.25с окна корреляции
        let approxMoa = rmsRadS * 0.25 * 3437.74677
        let score = max(0.0, min(100.0, 100.0 * exp(-0.0098 * approxMoa)))
        return (score: score, variance: angularVarRadS2)
    }

    /// Полный SCATT-lite разбор окна прицеливания в момент завершения выстрела
    public func analyzeFullShotWindow(aimDuration: TimeInterval) -> BiomechanicsDSP.ShotWindowAnalysis {
        let dspSamples = samples.map { $0.toDSPSample() }
        return BiomechanicsDSP.analyzeAimWindow(
            samples: dspSamples,
            aimDuration: aimDuration,
            referenceGravity: referenceGravity
        )
    }
}
