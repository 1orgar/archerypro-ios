import SwiftUI
import ArcheryCore

public struct ActiveWorkoutView: View {
    @Bindable public var state: WatchWorkoutState
    @State private var showingSummarySheet = false
    
    private var workoutManager = WorkoutManager.shared
    private var shotDetector = MotionShotDetector.shared
    
    public init(state: WatchWorkoutState) {
        self.state = state
    }
    
    public var body: some View {
        VStack(spacing: 6) {
            // 1. Top Header: Series / Arrow Progress
            HStack {
                if state.isScoreTrackingEnabled {
                    Text("\(L10n.end) \(state.currentEndNumber)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(L10n.arrow) \(state.currentEndHits.count)/\(state.arrowsPerEnd)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                } else {
                    Text(L10n.modeShotCounter)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(ShotCounterState.shared.totalCount) \(L10n.shots.lowercased())")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.cyan)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
            
            // 2. Giant Duration Timer
            VStack(spacing: 0) {
                Text(formatDuration(workoutManager.elapsedTime))
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                
                Text(L10n.isEnglish ? "ELAPSED TIME" : "ДЛИТЕЛЬНОСТЬ")
                    .font(.system(size: 8.5, weight: .black))
                    .foregroundColor(.secondary)
                    .tracking(0.8)
            }
            .padding(.vertical, 2)
            
            // 3. Heart Rate (ЧСС) & Active Energy from Apple Health
            VStack(spacing: 2) {
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.red)
                        Text(workoutManager.heartRate > 0 ? "\(Int(workoutManager.heartRate))" : "—")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(L10n.isEnglish ? "BPM" : "УД/М")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.orange)
                        Text("\(Int(workoutManager.activeCalories))")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(L10n.isEnglish ? "CAL" : "ККАЛ")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                }
                
                HStack(spacing: 3) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 8))
                        .foregroundColor(.pink)
                    Text(workoutManager.walkingDistanceMeters >= 15
                         ? String(format: "Apple Health • 🚶 %d %@", Int(workoutManager.walkingDistanceMeters), L10n.tr("м", "m"))
                         : "Apple Health")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 2)
            
            Spacer(minLength: 0)
            
            // 4. Workout Controls: Pause / Resume & Finish
            if workoutManager.isPaused {
                HStack(spacing: 6) {
                    Button(action: togglePause) {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                            Text(L10n.resume)
                        }
                        .font(.system(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    
                    Button(role: .destructive, action: finishWorkout) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 38)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
            } else {
                Button(action: togglePause) {
                    HStack(spacing: 6) {
                        Image(systemName: "pause.fill")
                        Text(L10n.pause)
                    }
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.bordered)
                .tint(.yellow)
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 2)
        .onAppear {
            WatchSyncService.shared.activeWorkoutState = state
            startTracking()
        }
        .sheet(isPresented: $showingSummarySheet, onDismiss: {
            WatchSyncService.shared.activeWorkoutState = nil
            state.isWorkoutActive = false
            state.reset()
        }) {
            SessionMetricsSummaryView(state: state)
        }
    }
    
    private func startTracking() {
        ShotCounterState.shared.isAutoDetectionEnabled = true
        ShotCounterState.shared.setAutoDetection(enabled: true)
        
        shotDetector.onPhaseChanged = { newPhase in
            DispatchQueue.main.async {
                self.state.currentPhase = newPhase
                self.state.currentStabilityScore = self.shotDetector.liveStabilityScore
                self.state.currentAimDuration = self.shotDetector.liveAimDuration
            }
        }
        
        shotDetector.setShotHandler(id: "active_workout") { shot in
            self.state.addDetectedShot(shot)
        }
        
        shotDetector.startDetection()
    }
    
    private func togglePause() {
        if workoutManager.isPaused {
            workoutManager.resumeWorkout()
            state.isPaused = false
            ShotCounterState.shared.setAutoDetection(enabled: true)
            shotDetector.startDetection()
        } else {
            workoutManager.pauseWorkout()
            state.isPaused = true
            ShotCounterState.shared.isAutoDetectionEnabled = false
            shotDetector.removeShotHandler(id: "shot_counter")
            shotDetector.stopDetection()
        }
    }
    
    private func finishWorkout() {
        shotDetector.removeShotHandler(id: "active_workout")
        shotDetector.removeShotHandler(id: "shot_counter")
        shotDetector.stopDetection()
        ShotCounterState.shared.isAutoDetectionEnabled = false
        state.elapsedTime = workoutManager.elapsedTime

        let hasSummaryData = state.totalArrowsShot > 0 || !state.allRecordedShots.isEmpty
        let metadata: [String: Any] = [
            "ArcheryTotalArrows": state.totalArrowsShot,
            "ArcheryTotalScore": state.totalScore,
            "ArcheryAverageStability": state.averageStabilityScore,
            "ArcheryBowDivision": state.bowDivision.rawValue,
            "ArcheryDistanceMeters": state.distanceMeters,
            "ArcheryAppName": "ArcheryWatch"
        ]

        workoutManager.endWorkout(discardSession: !hasSummaryData, summaryMetadata: metadata) { workout in
            if self.state.isScoreTrackingEnabled {
                WatchSyncService.shared.sendCompletedSession(state: self.state, savedToHealthKit: workout != nil)
            }
            if hasSummaryData {
                self.showingSummarySheet = true
            } else {
                WatchSyncService.shared.activeWorkoutState = nil
                self.state.isWorkoutActive = false
                self.state.reset()
            }
        }
    }
    
    private func formatDuration(_ interval: TimeInterval) -> String {
        let mins = Int(interval) / 60
        let secs = Int(interval) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
