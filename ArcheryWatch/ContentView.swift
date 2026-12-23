import SwiftUI
import ArcheryCore

public struct ContentView: View {
    @State private var state = WatchWorkoutState()
    @State private var detector = MotionShotDetector.shared
    
    public init() {}
    
    public var body: some View {
        if state.isWorkoutActive {
            TabView {
                // Tab 1: Telemetry Health + Workout Controls
                ActiveWorkoutView(state: state)
                    .tabItem {
                        Image(systemName: "figure.archery")
                        Text(L10n.workout)
                    }
                
                // Tab 2: Score Input (Keypad with Digital Crown/Double Tap OR Visual Target)
                if state.isScoreTrackingEnabled {
                    QuickScoreInputView(state: state)
                        .tabItem {
                            Image(systemName: "target")
                            Text(L10n.score)
                        }
                }

                // Tab 3: Live Biomechanics, Cant Angle & Stability Ring (100/200 Hz CoreMotion)
                WatchLiveStabilityTabView(state: state)
                    .tabItem {
                        Image(systemName: "waveform.path.ecg")
                        Text(L10n.stability)
                    }

                // Tab 4: Official WA Line Timer (120s/240s/20s) & Haptic Breathing Pacer
                WatchTimerAndBreathingView(state: state)
                    .tabItem {
                        Image(systemName: "timer")
                        Text(L10n.tr("Таймер", "Timer"))
                    }
                
                // Tab 5: Shot Counter
                ShotCounterView()
                    .tabItem {
                        Image(systemName: "plusminus.circle.fill")
                        Text(L10n.counter)
                    }
            }
        } else {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 10) {
                        ActivityTargetLogoView(size: 48)
                            .padding(.top, 2)
                        
                        Text("ArcheryPro")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                        
                        HStack(spacing: 6) {
                            Circle()
                                .fill(detector.settings.isScoreTrackingEnabled ? Color.green : Color.blue)
                                .frame(width: 8, height: 8)
                            Text(detector.settings.isScoreTrackingEnabled ? L10n.modeDiaryScores : L10n.modeShotCounter)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.secondary)
                        }
                        
                        if detector.settings.isReadyToTrain {
                            VStack(spacing: 5) {
                                if detector.settings.isScoreTrackingEnabled {
                                    HStack(spacing: 5) {
                                        Image(systemName: "mappin.and.ellipse")
                                            .font(.system(size: 11))
                                            .foregroundColor(.red)
                                        Text(detector.settings.locationName)
                                            .font(.system(size: 12, weight: .bold))
                                            .lineLimit(1)
                                    }
                                }
                                
                                HStack(spacing: 5) {
                                    Image(systemName: "figure.archery")
                                        .font(.system(size: 11))
                                        .foregroundColor(.yellow)
                                    Text(detector.settings.bowName.isEmpty ? detector.settings.bowDivision.displayName : detector.settings.bowName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                }
                                
                                if detector.settings.isScoreTrackingEnabled {
                                    HStack(spacing: 5) {
                                        Image(systemName: "target")
                                            .font(.system(size: 11))
                                            .foregroundColor(.cyan)
                                        Text("\(Int(detector.settings.distanceMeters))m • \(detector.settings.arrowsPerEnd) \(L10n.isEnglish ? "arr." : "стр.") • \(detector.settings.isIndoor ? (L10n.isEnglish ? "Indoor" : "Зал") : (L10n.isEnglish ? "Outdoor" : "Улица"))")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity)
                            .background(Color(white: 0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            
                            if detector.settings.isScoreTrackingEnabled && !detector.settings.activeSessions.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(L10n.isEnglish ? "Active workout:" : "Активная тренировка:")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.orange)
                                    
                                    ForEach(detector.settings.activeSessions) { activeSession in
                                        Button(action: {
                                            resumeSession(activeSession)
                                        }) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                HStack {
                                                    Image(systemName: "play.circle.fill")
                                                        .foregroundColor(.orange)
                                                    Text(activeSession.title)
                                                        .font(.system(size: 12, weight: .bold))
                                                        .lineLimit(1)
                                                    Spacer()
                                                    Text("\(activeSession.totalScore) \(L10n.points)")
                                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                                        .foregroundColor(.yellow)
                                                }
                                                
                                                Text("\(L10n.end) \(activeSession.currentEndNumber) • \(activeSession.locationName)")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.secondary)
                                                    .lineLimit(1)
                                            }
                                            .padding(8)
                                            .background(Color.orange.opacity(0.18))
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                
                                Button(action: startNewWorkout) {
                                    Label(L10n.newWorkout, systemImage: "plus.circle.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                            } else {
                                Button(action: startNewWorkout) {
                                    Label(L10n.startWorkout, systemImage: "play.circle.fill")
                                        .font(.system(size: 15, weight: .black, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 4)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                                .watchPrimaryDoubleTapAction()
                            }
                        } else {
                            // 1-Tap Standalone Quick Start (no iPhone required!)
                            VStack(spacing: 6) {
                                Text(L10n.tr("Быстрый автономный старт", "1-Tap Standalone Start"))
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(.green)

                                HStack(spacing: 6) {
                                    Button(action: { quickStartStandalone(indoor: true) }) {
                                        Text(L10n.tr("🏢 18м Зал", "🏢 18m"))
                                            .font(.system(size: 11, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.green)

                                    Button(action: { quickStartStandalone(indoor: false) }) {
                                        Text(L10n.tr("☀️ Улица", "☀️ Outdoor"))
                                            .font(.system(size: 11, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.cyan)
                                }

                                Text(L10n.tr("Или синхронизируйте инвентарь с iPhone", "Or sync custom gear from iPhone"))
                                    .font(.system(size: 8.5))
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(8)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        
                        NavigationLink(destination: WatchSettingsView()) {
                            Label(L10n.settings, systemImage: "gearshape.fill")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.secondary)
                    }
                    .padding(.horizontal, 6)
                }
            }
            .onAppear {
                detector.loadSettings()
                WorkoutManager.shared.checkAuthorizationStatus()
                WatchSyncService.shared.requestDefaultsFromPhone()
                // Recover any active session checkpoint if watchOS restarted the UI process mid-workout
                if state.restoreCheckpointIfAvailable() {
                    WatchSyncService.shared.activeWorkoutState = state
                    WorkoutManager.shared.recoverSessionIfNeeded()
                }
            }
        }
    }

    private func quickStartStandalone(indoor: Bool) {
        detector.settings.applyStandaloneQuickPreset(indoor: indoor)
        detector.saveSettings()
        startNewWorkout()
    }
    
    private func startNewWorkout() {
        guard detector.settings.isReadyToTrain else { return }
        
        WatchSyncService.shared.activeWorkoutState = state
        state.startNewWorkout(with: detector.settings)
        WorkoutManager.shared.startWorkout(isIndoor: detector.settings.isIndoor)
        
        if detector.settings.isScoreTrackingEnabled {
            WatchSyncService.shared.startSessionOnPhone(state: state)
        }
    }
    
    private func resumeSession(_ activeSession: SyncedActiveSessionInfo) {
        WatchSyncService.shared.activeWorkoutState = state
        state.resumeFrom(synced: activeSession)
        WorkoutManager.shared.startWorkout(isIndoor: activeSession.isIndoor)
    }
}

// MARK: - Live Biomechanics & Stability Tab View
public struct WatchLiveStabilityTabView: View {
    @Bindable public var state: WatchWorkoutState
    private var detector = MotionShotDetector.shared
    private var workoutManager = WorkoutManager.shared

    public init(state: WatchWorkoutState) {
        self.state = state
    }

    public var body: some View {
        VStack(spacing: 5) {
            ShotPhaseBannerView(phase: detector.currentPhase)

            StabilityRingView(
                stabilityScore: detector.liveStabilityScore,
                aimDuration: detector.liveAimDuration,
                phase: detector.currentPhase
            )

            HStack(spacing: 6) {
                if detector.isWalkingSuppressed {
                    Text(L10n.tr("🚶 Фильтр шагов", "🚶 Walking lock"))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.orange)
                } else {
                    if workoutManager.heartRate > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 8.5))
                                .foregroundColor(.red)
                            Text("\(Int(workoutManager.heartRate))")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        }
                    }

                    if detector.currentPhase == .holdAim {
                        Text(String(format: "∠ %+.1f°", detector.liveCantAngleDeg))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(abs(detector.liveCantAngleDeg) > 4.5 ? .orange : .cyan)
                    } else if let lastShot = detector.lastDetectedShot {
                        Text(String(format: "⏱ %.1f\(L10n.tr("с", "s")) • %.1fG", lastShot.aimDuration, lastShot.releaseRecoilPeakG))
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.yellow)
                    } else {
                        Text("\(detector.activeSamplingRateHz) Hz IMU")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(Color.white.opacity(0.08))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 4)
    }
}

public extension View {
    @ViewBuilder
    func watchPrimaryDoubleTapAction() -> some View {
        if #available(watchOS 11.0, *) {
            self.handGestureShortcut(.primaryAction)
        } else {
            self
        }
    }
}
