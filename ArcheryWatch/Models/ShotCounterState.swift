import Foundation
import WatchKit
import SwiftUI
import ArcheryCore

@Observable
public final class ShotCounterState {
    public static let shared = ShotCounterState()
    
    public var totalCount: Int = 0
    public var isAutoDetectionEnabled: Bool = false
    public var lastShotTime: Date?
    public var lastShotRecoilG: Double?
    
    public init() {}
    
    public func countShot() {
        totalCount += 1
        lastShotTime = Date()
        WKInterfaceDevice.current().play(.click)
    }
    
    public func decrement() {
        if totalCount > 0 {
            totalCount -= 1
            WKInterfaceDevice.current().play(.directionDown)
        }
    }
    
    public func reset() {
        totalCount = 0
        lastShotTime = nil
        lastShotRecoilG = nil
        WKInterfaceDevice.current().play(.retry)
    }
    
    public func simulateShot() {
        let cal = MotionShotDetector.shared.settings.currentCalibration
        MotionShotDetector.shared.completeShot(recoilG: cal.recoilThresholdG * 1.15, isSimulated: true)
    }
    
    public func toggleAutoDetection() {
        setAutoDetection(enabled: !isAutoDetectionEnabled)
    }
    
    public func setAutoDetection(enabled: Bool) {
        isAutoDetectionEnabled = enabled
        let hasActiveWorkout = WatchSyncService.shared.activeWorkoutState?.isWorkoutActive == true
        
        if enabled {
            if !WorkoutManager.shared.isRunning {
                WorkoutManager.shared.startWorkout(isIndoor: MotionShotDetector.shared.settings.isIndoor)
            }
            
            // Register independent named handler without clobbering ActiveWorkoutView's workout listener
            MotionShotDetector.shared.setShotHandler(id: "shot_counter") { [weak self] shot in
                guard let self = self, self.isAutoDetectionEnabled else { return }
                self.totalCount += 1
                self.lastShotTime = Date()
                self.lastShotRecoilG = shot.releaseRecoilPeakG
            }
            
            if !MotionShotDetector.shared.isDetecting {
                MotionShotDetector.shared.startDetection()
            }
            WKInterfaceDevice.current().play(.start)
        } else {
            MotionShotDetector.shared.removeShotHandler(id: "shot_counter")
            if !hasActiveWorkout {
                MotionShotDetector.shared.stopDetection()
                if WorkoutManager.shared.isRunning {
                    WorkoutManager.shared.endWorkout(discardSession: true)
                }
            }
            WKInterfaceDevice.current().play(.stop)
        }
    }
}
