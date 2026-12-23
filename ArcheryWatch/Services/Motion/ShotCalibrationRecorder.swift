import Foundation
import CoreMotion
import WatchKit
import SwiftUI
import ArcheryCore

@Observable
public final class ShotCalibrationRecorder {
    public static let shared = ShotCalibrationRecorder()
    
    private let motionManager = CMMotionManager()
    
    public enum CalibrationState {
        case idle
        case recording(shotIndex: Int) // 1, 2, 3
        case selectingPeaks(currentShotIndex: Int) // 1, 2, 3
        case completed
    }
    
    public var state: CalibrationState = .idle
    public var currentShotIndex: Int = 1 // 1..3
    
    // Live sensor values
    public var liveAccelG: Double = 0.0
    public var liveGyroRadS: Double = 0.0
    public var recordingStartTime: Date = Date()
    public var liveDuration: TimeInterval = 0.0
    
    // Buffers for 3 shots
    public var currentShotBuffer: [CalibrationPoint] = []
    public var completedRecordings: [ShotCalibrationRecording] = []
    
    private var timer: Timer?
    
    public init() {}
    
    public func startCalibration() {
        completedRecordings.removeAll()
        currentShotIndex = 1
        startRecordingShot(index: 1)
    }
    
    public func startRecordingShot(index: Int) {
        currentShotIndex = index
        currentShotBuffer.removeAll()
        recordingStartTime = Date()
        liveDuration = 0.0
        state = .recording(shotIndex: index)
        
        WKInterfaceDevice.current().play(.start)
        
        if motionManager.isDeviceMotionAvailable {
            motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
            motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, _ in
                guard let self = self, let motion = motion else { return }
                self.processLiveMotion(motion)
            }
        }
        
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.liveDuration = Date().timeIntervalSince(self.recordingStartTime)
            #if targetEnvironment(simulator)
            if !self.motionManager.isDeviceMotionActive {
                self.generateSimulatedSample()
            }
            #endif
        }
    }
    
    private func processLiveMotion(_ motion: CMDeviceMotion) {
        let acc = motion.userAcceleration
        let gyro = motion.rotationRate
        let accMag = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
        let gyroMag = sqrt(gyro.x * gyro.x + gyro.y * gyro.y + gyro.z * gyro.z)
        
        liveAccelG = accMag
        liveGyroRadS = gyroMag
        
        let elapsed = Date().timeIntervalSince(recordingStartTime)
        currentShotBuffer.append(CalibrationPoint(time: elapsed, accelMagnitude: accMag, gyroMagnitude: gyroMag))
    }
    
    private func generateSimulatedSample() {
        let t = liveDuration
        let noise = Double.random(in: -0.04...0.04)
        let gyroNoise = Double.random(in: -0.08...0.08)
        
        let sampleAcc: Double
        let sampleGyro: Double
        
        let peakTime = 3.5 + Double(currentShotIndex) * 0.2
        let dt = abs(t - peakTime)
        
        if dt < 0.15 {
            let spike = (1.0 - (dt / 0.15))
            let basePeak = 2.9 + Double(currentShotIndex) * 0.3
            sampleAcc = basePeak * spike + abs(noise)
            sampleGyro = 4.6 * spike + abs(gyroNoise)
        } else if t > 1.8 && t < peakTime {
            sampleAcc = 0.08 + abs(noise) * 0.5
            sampleGyro = 0.22 + abs(gyroNoise) * 0.4
        } else if t <= 1.8 {
            sampleAcc = 0.35 + abs(noise)
            sampleGyro = 1.2 + abs(gyroNoise)
        } else {
            sampleAcc = max(0.05, 0.45 * exp(-dt * 2.5) + abs(noise) * 0.3)
            sampleGyro = max(0.1, 1.6 * exp(-dt * 2.5) + abs(gyroNoise) * 0.3)
        }
        
        liveAccelG = sampleAcc
        liveGyroRadS = sampleGyro
        currentShotBuffer.append(CalibrationPoint(time: t, accelMagnitude: sampleAcc, gyroMagnitude: sampleGyro))
    }
    
    public func nextShotOrFinish() {
        timer?.invalidate()
        motionManager.stopDeviceMotionUpdates()
        
        var points = currentShotBuffer
        if points.isEmpty {
            points = generateFallbackPoints(shotNum: currentShotIndex)
        }
        
        let maxPoint = points.max(by: { $0.accelMagnitude < $1.accelMagnitude }) ?? CalibrationPoint(time: 3.5, accelMagnitude: 2.8, gyroMagnitude: 4.2)
        
        let recording = ShotCalibrationRecording(
            shotNumber: currentShotIndex,
            points: points,
            selectedPeakTime: maxPoint.time,
            peakAccelG: maxPoint.accelMagnitude,
            gyroAtPeak: maxPoint.gyroMagnitude
        ).downsampled(maxPoints: 100)
        completedRecordings.append(recording)
        WKInterfaceDevice.current().play(.click)
        
        if currentShotIndex < 3 {
            startRecordingShot(index: currentShotIndex + 1)
        } else {
            state = .completed
            WKInterfaceDevice.current().play(.success)
        }
    }
    
    public func updateSelectedPeak(for shotNumber: Int, at time: Double) {
        guard let idx = completedRecordings.firstIndex(where: { $0.shotNumber == shotNumber }) else { return }
        let recording = completedRecordings[idx]
        
        let closest = recording.points.min(by: { abs($0.time - time) < abs($1.time - time) })
        let peakG = closest?.accelMagnitude ?? 2.8
        let gyro = closest?.gyroMagnitude ?? 4.2
        
        completedRecordings[idx].selectedPeakTime = time
        completedRecordings[idx].peakAccelG = peakG
        completedRecordings[idx].gyroAtPeak = gyro
    }
    
    public func computeFinalCalibration() -> BowCalibration {
        let settings = MotionShotDetector.shared.settings
        let selectedBowTol = settings.availableBows.first(where: {
            (settings.bowId != nil && $0.id == settings.bowId) || $0.name == settings.bowName
        })?.calibrationTolerancePercent ?? 30.0
        return BowCalibration.computeFromRecordings(completedRecordings, tolerancePercent: selectedBowTol)
    }
    
    private func generateFallbackPoints(shotNum: Int) -> [CalibrationPoint] {
        var pts: [CalibrationPoint] = []
        let peakTime = 3.2 + Double(shotNum) * 0.3
        for step in 0...100 {
            let t = Double(step) * 0.05
            let dt = abs(t - peakTime)
            let acc: Double
            let gyro: Double
            if dt < 0.15 {
                let spike = (1.0 - (dt / 0.15))
                acc = (3.0 + Double(shotNum) * 0.3) * spike + 0.1
                gyro = 4.8 * spike + 0.2
            } else if t > 1.5 && t < peakTime {
                acc = 0.08 + Double.random(in: 0...0.03)
                gyro = 0.2 + Double.random(in: 0...0.05)
            } else {
                acc = 0.25 + Double.random(in: 0...0.05)
                gyro = 0.8 + Double.random(in: 0...0.1)
            }
            pts.append(CalibrationPoint(time: t, accelMagnitude: acc, gyroMagnitude: gyro))
        }
        return pts
    }
}
