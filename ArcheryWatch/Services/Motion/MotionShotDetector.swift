import Foundation
@preconcurrency import CoreMotion
import WatchKit
import SwiftUI
import ArcheryCore

@Observable
public final class MotionShotDetector: @unchecked Sendable {
    public static let shared = MotionShotDetector()
    
    private let motionManager = CMMotionManager()
    private let pedometer = CMPedometer()
    private let stabilityAnalyzer = StabilityAnalyzer(maxCapacity: 260)
    private let sensorQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "org.ksholokhov.ArcheryWatch.IMUSensorQueue"
        q.maxConcurrentOperationCount = 1
        q.qualityOfService = .userInteractive
        return q
    }()
    private var batchedTask: Task<Void, Never>?
    
    public var settings: WatchSettings = .default
    public var currentPhase: ShotPhase = .idle
    public var liveStabilityScore: Double = 90.0
    public var liveAimDuration: TimeInterval = 0.0
    public var liveCantAngleDeg: Double = 0.0
    public var isWalkingSuppressed: Bool = false
    public var activeSamplingRateHz: Int = 100
    public var lastDetectedShot: ShotBiomechanics?
    
    public var onPhaseChanged: ((ShotPhase) -> Void)?
    public var onShotCompleted: ((ShotBiomechanics) -> Void)?
    private var shotHandlers: [String: (ShotBiomechanics) -> Void] = [:]
    
    private var isSensorStreamRunning: Bool = false
    public var isDetecting: Bool {
        isSensorStreamRunning || motionManager.isDeviceMotionActive
    }
    
    // Monotonic hardware sensor clock state (eliminates Date() UI jitter)
    private var phaseStartSensorTime: TimeInterval? = nil
    private var lastReleaseSensorTime: TimeInterval = -999.0
    private var lastUIUpdateSensorTime: TimeInterval = -999.0
    private var lastWalkingStepWallTime: Date = .distantPast

    private var setupDuration: TimeInterval = 0.0
    private var drawDuration: TimeInterval = 0.0
    private var aimDuration: TimeInterval = 0.0
    private var followThroughDuration: TimeInterval = 0.0
    private var setupHeartRateBpm: Double? = nil
    
    private var peakRecoilG: Double = 0.0
    private var shotCounter: Int = 0
    
    // Sliding ~2.0-second motion ring buffer (up to 400 samples @ 200 Hz)
    private var motionBuffer: [MotionSample] = []
    
    public init() {
        loadSettings()
    }

    public func setShotHandler(id: String, handler: @escaping (ShotBiomechanics) -> Void) {
        shotHandlers[id] = handler
    }

    public func removeShotHandler(id: String) {
        shotHandlers.removeValue(forKey: id)
    }
    
    public func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: "ArcheryWatchSettings"),
           let decoded = try? JSONDecoder().decode(WatchSettings.self, from: data) {
            self.settings = decoded
        }
    }
    
    public func saveSettings() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: "ArcheryWatchSettings")
        }
    }
    
    public func startDetection() {
        guard !isSensorStreamRunning else { return }
        
        motionBuffer.removeAll(keepingCapacity: true)
        resetPhaseTimings()
        currentPhase = .idle
        phaseStartSensorTime = nil
        isSensorStreamRunning = true

        // 1. Start CMPedometer walking cadence gate to prevent phantom shots when walking to target / pulling arrows
        if CMPedometer.isStepCountingAvailable() {
            var prevSteps = 0
            pedometer.startUpdates(from: Date()) { [weak self] data, _ in
                guard let self = self, let steps = data?.numberOfSteps.intValue else { return }
                let delta = steps - prevSteps
                prevSteps = steps
                // >= 3 continuous steps indicates walking to/from target butt
                if delta >= 3 {
                    self.lastWalkingStepWallTime = Date()
                    DispatchQueue.main.async {
                        self.isWalkingSuppressed = true
                    }
                }
            }
        }

        // 2. Prefer high-frequency 200 Hz CMBatchedSensorManager on Apple Watch Series 8 / Ultra and newer
        if CMBatchedSensorManager.isDeviceMotionSupported {
            activeSamplingRateHz = 200
            let manager = CMBatchedSensorManager()
            batchedTask = Task.detached(priority: .high) { [weak self] in
                do {
                    for try await batch in manager.deviceMotionUpdates() {
                        guard let self = self, self.isSensorStreamRunning else { break }
                        let samples = batch.map { motion in
                            MotionSample(
                                timestamp: motion.timestamp,
                                acceleration: motion.userAcceleration,
                                gravity: motion.gravity,
                                rotationRate: motion.rotationRate
                            )
                        }
                        self.sensorQueue.addOperation {
                            for sample in samples {
                                self.processSample(sample)
                            }
                        }
                    }
                } catch {
                    // Fallback seamlessly to 100 Hz CMMotionManager if batched sensor stream fails
                    self?.startStandard100HzMotion()
                }
            }
        } else {
            startStandard100HzMotion()
        }
    }

    private func startStandard100HzMotion() {
        guard motionManager.isDeviceMotionAvailable else { return }
        activeSamplingRateHz = 100
        motionManager.deviceMotionUpdateInterval = 1.0 / 100.0 // 100 Hz
        motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: sensorQueue) { [weak self] motion, _ in
            guard let self = self, let motion = motion else { return }
            self.processDeviceMotion(motion)
        }
    }

    private func processDeviceMotion(_ motion: CMDeviceMotion) {
        let sample = MotionSample(
            timestamp: motion.timestamp,
            acceleration: motion.userAcceleration,
            gravity: motion.gravity,
            rotationRate: motion.rotationRate
        )
        processSample(sample)
    }
    
    public func stopDetection() {
        isSensorStreamRunning = false
        batchedTask?.cancel()
        batchedTask = nil
        motionManager.stopDeviceMotionUpdates()
        pedometer.stopUpdates()
        DispatchQueue.main.async {
            self.currentPhase = .idle
            self.isWalkingSuppressed = false
        }
        sensorQueue.addOperation { [weak self] in
            self?.motionBuffer.removeAll()
            self?.resetPhaseTimings()
        }
    }

    private func resetPhaseTimings() {
        setupDuration = 0.0
        drawDuration = 0.0
        aimDuration = 0.0
        followThroughDuration = 0.0
        peakRecoilG = 0.0
        setupHeartRateBpm = nil
        stabilityAnalyzer.reset()
    }

    private var sensitivityMultiplier: Double {
        switch settings.sensitivity {
        case .high: return 0.80
        case .medium: return 1.00
        case .low: return 1.25
        }
    }
    
    // MARK: - High-Precision Monotonic Biomechanics State Machine
    public func processSample(_ sample: MotionSample) {
        let ts = sample.timestamp
        if phaseStartSensorTime == nil {
            phaseStartSensorTime = ts
        }

        motionBuffer.append(sample)
        let maxBuf = activeSamplingRateHz * 2 + 20
        if motionBuffer.count > maxBuf {
            motionBuffer.removeFirst(motionBuffer.count - maxBuf)
        }

        // Walking lockout: suppress false shot detection while walking to target & for 4.0s after stopping
        let walkingCooldownActive = Date().timeIntervalSince(lastWalkingStepWallTime) < 4.0
        if walkingCooldownActive {
            if currentPhase != .idle {
                resetPhaseTimings()
                transition(to: .idle, at: ts)
            }
            return
        } else if isWalkingSuppressed {
            DispatchQueue.main.async { self.isWalkingSuppressed = false }
        }
        
        let timeInCurrentPhase = max(0.0, ts - (phaseStartSensorTime ?? ts))
        let timeSinceLast = ts - lastReleaseSensorTime
        
        let userAccMagnitude = sample.magnitude
        let gyroMagnitude = sample.gyroMagnitude
        let cal = settings.currentCalibration
        
        // Orientation-invariant raised arm detection (works on outer wrist, inner wrist, left/right arm, any Digital Crown side!)
        let isArmRaised = BiomechanicsDSP.isBowArmRaised(
            gravX: sample.gravity.x,
            gravY: sample.gravity.y,
            gravZ: sample.gravity.z,
            isStringHand: settings.watchHand == .stringHand
        )
        
        switch currentPhase {
        case .idle:
            if isArmRaised && userAccMagnitude > 0.12 {
                resetPhaseTimings()
                let hr = WorkoutManager.shared.heartRate
                setupHeartRateBpm = hr > 40 ? hr : nil
                transition(to: .setup, at: ts)
            }
            
        case .setup:
            setupDuration = timeInCurrentPhase
            if isArmRaised {
                if timeInCurrentPhase >= 0.45 {
                    transition(to: .draw, at: ts)
                }
            } else if timeInCurrentPhase > 2.5 {
                resetPhaseTimings()
                transition(to: .idle, at: ts)
            }
            
        case .draw:
            drawDuration = timeInCurrentPhase
            if userAccMagnitude < 0.30 && timeInCurrentPhase >= 0.35 {
                stabilityAnalyzer.reset()
                transition(to: .holdAim, at: ts)
            } else if isArmRaised && timeInCurrentPhase >= 0.35 && timeSinceLast >= 0.90 {
                let eval = evaluate1_0sCurveSimilarity(cal: cal, sample: sample, currentAcc: userAccMagnitude, currentGyro: gyroMagnitude)
                if eval.isMatched {
                    peakRecoilG = eval.peakG
                    lastReleaseSensorTime = ts
                    transition(to: .release, at: ts)
                }
            } else if !isArmRaised && timeInCurrentPhase > 1.5 {
                resetPhaseTimings()
                transition(to: .idle, at: ts)
            }
            
        case .holdAim:
            aimDuration = timeInCurrentPhase
            stabilityAnalyzer.addSample(sample)
            
            // Throttle @Observable SwiftUI updates to ~12 Hz to keep Watch battery & CPU ultra-cool
            if ts - lastUIUpdateSensorTime >= 0.08 {
                lastUIUpdateSensorTime = ts
                let (stability, _) = stabilityAnalyzer.computeStability()
                let cant = BiomechanicsDSP.computeRelativeCantDegrees(
                    currentGrav: (sample.gravity.x, sample.gravity.y, sample.gravity.z),
                    referenceGrav: stabilityAnalyzer.referenceGravity
                )
                let curAim = timeInCurrentPhase
                DispatchQueue.main.async {
                    self.liveStabilityScore = stability
                    self.liveAimDuration = curAim
                    self.liveCantAngleDeg = cant
                    self.onPhaseChanged?(.holdAim)
                }
            }
            
            if timeInCurrentPhase >= 0.25 && timeSinceLast >= 0.90 {
                let eval = evaluate1_0sCurveSimilarity(cal: cal, sample: sample, currentAcc: userAccMagnitude, currentGyro: gyroMagnitude)
                if eval.isMatched {
                    peakRecoilG = eval.peakG
                    lastReleaseSensorTime = ts
                    transition(to: .release, at: ts)
                    return
                }
            }
            if !isArmRaised && timeInCurrentPhase > 0.6 {
                resetPhaseTimings()
                transition(to: .idle, at: ts)
            }
            
        case .release:
            if userAccMagnitude > peakRecoilG {
                peakRecoilG = userAccMagnitude
            }
            if timeInCurrentPhase >= 0.16 {
                transition(to: .followThrough, at: ts)
            }
            
        case .followThrough:
            followThroughDuration = timeInCurrentPhase
            if userAccMagnitude > peakRecoilG {
                peakRecoilG = userAccMagnitude
            }
            if timeInCurrentPhase >= 0.55 || (!isArmRaised && timeInCurrentPhase >= 0.25) {
                completeShot(recoilG: peakRecoilG, isSimulated: false)
                transition(to: .completed, at: ts)
            }
            
        case .completed:
            if timeInCurrentPhase >= 0.45 {
                resetPhaseTimings()
                transition(to: .idle, at: ts)
            }
        }
    }
    
    // MARK: - Algorithmic 1.0s Curve Matching & Arrow-Pulling Rejection
    private func evaluate1_0sCurveSimilarity(
        cal: BowCalibration,
        sample: MotionSample,
        currentAcc: Double,
        currentGyro: Double
    ) -> (isMatched: Bool, peakG: Double) {
        let sens = sensitivityMultiplier
        let effectiveMinG = cal.effectiveMinG * sens
        let effectiveMinGyro = cal.effectiveMinGyro * sens

        let minTriggerThreshold = effectiveMinG * 0.62
        let isSpike = currentAcc >= minTriggerThreshold || (currentAcc >= minTriggerThreshold * 0.80 && currentGyro >= effectiveMinGyro * 0.72)
        guard isSpike else {
            return (false, currentAcc)
        }

        // Pre-release stillness check: true archery release MUST be preceded by calm aiming stillness (~0.25s..0.4s)
        var hasPreReleaseStillness = false
        let preSamplesCount = max(12, activeSamplingRateHz / 3)
        if motionBuffer.count >= preSamplesCount + 4 {
            let preSpikeSlice = motionBuffer.dropLast(3).suffix(preSamplesCount)
            let holdAccels = preSpikeSlice.map { $0.magnitude }
            let holdMean = holdAccels.reduce(0.0, +) / Double(holdAccels.count)
            let holdVar = holdAccels.reduce(0.0) { $0 + pow($1 - holdMean, 2) } / Double(holdAccels.count)
            hasPreReleaseStillness = (holdMean < 0.42 && holdVar < 0.30)
        }

        // Reject arrow-pulling jerks: pulling an arrow from a foam boss has huge slow translational drag without sharp rotational riser shock
        if currentGyro < effectiveMinGyro * 0.38 && currentAcc < effectiveMinG * 1.15 {
            return (false, currentAcc)
        }

        // Waveform Template Shape Cross-Correlation (mandatory check when calibrated!)
        if cal.hasTimeSeriesTemplate && motionBuffer.count >= 20 {
            let template = cal.timeSeriesCurve
            let numPoints = template.count
            let windowLen = min(motionBuffer.count, activeSamplingRateHz)
            let bufferSlice = Array(motionBuffer.suffix(windowLen))
            if numPoints > 1, let peakIdx = bufferSlice.indices.max(by: { bufferSlice[$0].magnitude < bufferSlice[$1].magnitude }) {
                let peakG = bufferSlice[peakIdx].magnitude
                if peakG >= effectiveMinG * 0.62 {
                    let preSpan = max(6, activeSamplingRateHz / 6)
                    let postSpan = max(12, activeSamplingRateHz / 3)
                    let startIdx = max(0, peakIdx - preSpan)
                    let endIdx = min(bufferSlice.count - 1, peakIdx + postSpan)
                    let candidateSlice = Array(bufferSlice[startIdx...endIdx])
                    if candidateSlice.count >= 8 {
                        var candidateAccels: [Double] = []
                        var candidateGyros: [Double] = []
                        let step = Double(candidateSlice.count - 1) / Double(numPoints - 1)
                        for i in 0..<numPoints {
                            let idx = min(candidateSlice.count - 1, Int(round(Double(i) * step)))
                            candidateAccels.append(candidateSlice[idx].magnitude)
                            candidateGyros.append(candidateSlice[idx].gyroMagnitude)
                        }
                        let rAcc = pearsonCorrelation(candidateAccels, template.map { $0.accelMagnitude })
                        let rGyro = pearsonCorrelation(candidateGyros, template.map { $0.gyroMagnitude })
                        let peakMatch = min(1.0, peakG / max(0.1, cal.avgRecoilG))
                        let compositeScore = 0.45 * max(0.0, rAcc) + 0.35 * max(0.0, rGyro) + 0.20 * min(1.0, peakMatch)

                        if (compositeScore >= 0.46 || rAcc >= 0.50) && (hasPreReleaseStillness || peakG >= effectiveMinG * 0.85) {
                            return (true, peakG)
                        }
                    }
                }
            }
        }

        // Uncalibrated / strong threshold match backed by pre-release aiming stillness
        let isRecoilMatched = hasPreReleaseStillness && (currentAcc >= effectiveMinG * 0.82)
        let isCombinedMatched = (currentAcc >= effectiveMinG * 0.88 && currentGyro >= effectiveMinGyro)
        if isRecoilMatched || isCombinedMatched {
            return (true, currentAcc)
        }
        
        return (false, currentAcc)
    }
    
    private func pearsonCorrelation(_ x: [Double], _ y: [Double]) -> Double {
        guard x.count == y.count, x.count > 1 else { return 0.0 }
        let n = Double(x.count)
        let meanX = x.reduce(0.0, +) / n
        let meanY = y.reduce(0.0, +) / n
        
        var num = 0.0
        var denX = 0.0
        var denY = 0.0
        
        for i in 0..<x.count {
            let dx = x[i] - meanX
            let dy = y[i] - meanY
            num += dx * dy
            denX += dx * dx
            denY += dy * dy
        }
        
        let denom = sqrt(denX * denY)
        guard denom > 1e-7 else { return 0.0 }
        return num / denom
    }
    
    private func transition(to newPhase: ShotPhase, at sensorTimestamp: TimeInterval) {
        currentPhase = newPhase
        phaseStartSensorTime = sensorTimestamp
        let hapticOn = settings.hapticFeedbackEnabled
        DispatchQueue.main.async {
            self.onPhaseChanged?(newPhase)
            if newPhase == .release && hapticOn {
                WKInterfaceDevice.current().play(.click)
            }
        }
    }
    
    public func completeShot(recoilG: Double? = nil, isSimulated: Bool = true) {
        shotCounter += 1
        let effAim = aimDuration > 0 ? aimDuration : (isSimulated ? 2.2 : 0.0)
        let (_, finalVariance) = stabilityAnalyzer.computeStability()
        let windowAnalysis = stabilityAnalyzer.analyzeFullShotWindow(aimDuration: effAim)
        let peakG = recoilG ?? peakRecoilG

        let releaseHr = WorkoutManager.shared.heartRate > 40 ? WorkoutManager.shared.heartRate : nil
        let hrDelta: Double? = {
            guard let rHr = releaseHr, let sHr = setupHeartRateBpm else { return nil }
            return rHr - sHr
        }()
        
        let shot = ShotBiomechanics(
            shotNumber: shotCounter,
            timestamp: Date(),
            setupDuration: setupDuration > 0 ? setupDuration : (isSimulated ? 0.8 : 0.0),
            drawDuration: drawDuration > 0 ? drawDuration : (isSimulated ? 1.1 : 0.0),
            aimDuration: effAim,
            followThroughDuration: followThroughDuration > 0 ? followThroughDuration : (isSimulated ? 0.6 : 0.0),
            stabilityScore: isSimulated ? 88.0 : windowAnalysis.stabilityScore,
            tremorVariance: finalVariance,
            releaseRecoilPeakG: peakG > 0 ? peakG : settings.currentCalibration.recoilThresholdG,
            heartRateBpm: releaseHr,
            aimAngularRMSMoa: windowAnalysis.angularRMSMoa,
            cantAngleDeg: windowAnalysis.cantAngleDeg,
            preReleaseFlinchScore: windowAnalysis.preReleaseFlinchScore,
            techniqueTag: windowAnalysis.techniqueTag,
            posturalSwayRatio: windowAnalysis.posturalSwayRatio,
            aimTracePoints: windowAnalysis.aimTrace,
            heartRateDeltaBpm: hrDelta
        )
        
        let handlersSnapshot = Array(shotHandlers.values)
        let legacyHandler = onShotCompleted
        let hapticOn = settings.hapticFeedbackEnabled
        DispatchQueue.main.async {
            self.lastDetectedShot = shot
            for handler in handlersSnapshot {
                handler(shot)
            }
            legacyHandler?(shot)
            if hapticOn {
                WKInterfaceDevice.current().play(.success)
            }
        }
    }
}
