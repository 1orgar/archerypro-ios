#if DEBUG
import SwiftUI
import ArcheryCore

/// Генератор реалистичной телеметрии Apple Watch (200 Гц IMU, Aim Trace, Bow Cant, пульс) для съемки скриншотов App Store
@MainActor
public enum MarketingWatchDemoSeeder {

    public static var isMarketingDemoActive: Bool {
        ProcessInfo.processInfo.arguments.contains("--MarketingDemo")
    }

    public static var requestedRoute: String {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--ScreenshotRoute"), idx + 1 < args.count {
            return args[idx + 1]
        }
        return "home"
    }

    public static func makeConfiguredState() -> (state: WatchWorkoutState, featuredShot: ShotBiomechanics) {
        let detector = MotionShotDetector.shared
        var s = WatchSettings.default
        s.isScoreTrackingEnabled = true
        s.hasPhoneSetup = true
        s.bowName = "Hoyt Formula XD 42#"
        s.bowId = UUID()
        s.bowDivision = .recurve
        s.arrowSetName = "Easton X10 450"
        s.arrowSetId = UUID()
        s.arrowDiameterMm = 5.2
        s.locationName = L10n.tr("Лукодром 70м", "Olympic 70m")
        s.locationId = UUID()
        s.distanceMeters = 70.0
        s.isIndoor = false
        s.targetFace = .wa122
        s.arrowsPerEnd = 6
        s.scoringInputMode = (requestedRoute == "target_loupe") ? .visualTarget : .buttons
        detector.settings = s

        // Live telemetry for stability & workout views
        detector.currentPhase = .holdAim
        detector.liveStabilityScore = 97.4
        detector.liveAimDuration = 2.3
        detector.liveCantAngleDeg = 0.4
        detector.activeSamplingRateHz = 200
        detector.isWalkingSuppressed = false

        let wm = WorkoutManager.shared
        wm.isRunning = (requestedRoute != "home")
        wm.isPaused = false
        wm.heartRate = 108
        wm.activeCalories = 186
        wm.walkingDistanceMeters = 640
        wm.elapsedTime = 1645

        var tracePts: [AimTracePoint] = []
        for k in 0..<24 {
            let t = Double(k) / 23.0
            let damp = 1.0 - 0.58 * t
            let yaw = sin(t * 7.4) * 10.5 * damp + 0.8
            let pitch = cos(t * 5.8) * 8.6 * damp - 0.5
            tracePts.append(AimTracePoint(relativeTime: -1.2 + t * 1.2, yawMoa: yaw, pitchMoa: pitch))
        }

        let featuredShot = ShotBiomechanics(
            shotNumber: 21,
            endNumber: 4,
            timestamp: Date(),
            setupDuration: 1.4,
            drawDuration: 1.8,
            aimDuration: 2.3,
            followThroughDuration: 1.2,
            stabilityScore: 97.4,
            tremorVariance: 0.019,
            releaseRecoilPeakG: 2.9,
            heartRateBpm: 108,
            score: .x,
            aimAngularRMSMoa: 11.0,
            cantAngleDeg: 0.4,
            preReleaseFlinchScore: 0.06,
            techniqueTag: .cleanRelease,
            posturalSwayRatio: 0.65,
            aimTracePoints: tracePts,
            heartRateDeltaBpm: -5.8
        )
        detector.lastDetectedShot = featuredShot

        let state = WatchWorkoutState(
            isScoreTrackingEnabled: true,
            arrowsPerEnd: 6,
            bowDivision: .recurve,
            targetFace: .wa122,
            distanceMeters: 70.0,
            isIndoor: false
        )
        if requestedRoute != "home" {
            state.isWorkoutActive = true
            state.bowName = s.bowName
            state.locationName = s.locationName
            state.completedEnds = [
                [.x, .ten, .ten, .nine, .nine, .eight],
                [.x, .x, .ten, .ten, .nine, .eight],
                [.x, .ten, .ten, .ten, .nine, .nine]
            ]
            state.currentEndNumber = 4
            state.currentEndHits = [.x, .ten, .nine]
            state.currentEndDetailedHits = [
                ArrowHit(score: .x, normalizedX: 0.018, normalizedY: -0.012, distanceToCenterMm: 13.0),
                ArrowHit(score: .ten, normalizedX: -0.048, normalizedY: 0.032, distanceToCenterMm: 35.0),
                ArrowHit(score: .nine, normalizedX: 0.115, normalizedY: 0.065, distanceToCenterMm: 81.0)
            ]
            state.allSessionShots = [featuredShot]
        }
        return (state, featuredShot)
    }
}

public struct MarketingWatchScreenshotRootView: View {
    @State private var demo = MarketingWatchDemoSeeder.makeConfiguredState()
    private let route = MarketingWatchDemoSeeder.requestedRoute

    public init() {}

    public var body: some View {
        switch route {
        case "stability":
            WatchLiveStabilityTabView(state: demo.state)
        case "keypad", "target_loupe":
            QuickScoreInputView(state: demo.state)
        case "aim_trace":
            NavigationStack {
                ShotDetailView(shot: demo.featuredShot)
            }
        case "timer":
            WatchTimerAndBreathingView(state: demo.state)
        case "workout":
            ActiveWorkoutView(state: demo.state)
        default:
            ContentView()
        }
    }
}
#endif
