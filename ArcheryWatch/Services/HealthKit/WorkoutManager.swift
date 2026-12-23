import Foundation
import HealthKit
import ArcheryCore

@Observable
public final class WorkoutManager: NSObject {
    public static let shared = WorkoutManager()
    
    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    
    public var isAuthorized: Bool = false
    public var isRunning: Bool = false
    public var isPaused: Bool = false
    public var heartRate: Double = 0.0
    public var activeCalories: Double = 0.0
    public var walkingDistanceMeters: Double = 0.0
    public var elapsedTime: TimeInterval = 0.0
    
    private var accumulatedTime: TimeInterval = 0.0
    private var lastResumeDate: Date?
    private var lastSegmentStartDate: Date = Date()
    private var timer: Timer?
    
    public override init() {
        super.init()
        checkAuthorizationStatus()
    }

    public func checkAuthorizationStatus() {
        guard HKHealthStore.isHealthDataAvailable() else {
            isAuthorized = false
            return
        }
        let status = healthStore.authorizationStatus(for: HKObjectType.workoutType())
        DispatchQueue.main.async {
            self.isAuthorized = (status == .sharingAuthorized)
        }
    }
    
    // MARK: - Authorization
    public func requestAuthorization(completion: @escaping (Bool) -> Void) {
        guard HKHealthStore.isHealthDataAvailable() else {
            completion(false)
            return
        }
        
        let hasShareKey = Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil
        let hasUpdateKey = Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") != nil
        
        guard hasShareKey || hasUpdateKey else {
            DispatchQueue.main.async {
                self.isAuthorized = false
                completion(false)
            }
            return
        }
        
        var typesToRead: Set<HKObjectType> = []
        if hasShareKey {
            if let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) {
                typesToRead.insert(hrType)
            }
            if let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                typesToRead.insert(calType)
            }
            if let distType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                typesToRead.insert(distType)
            }
        }
        
        var typesToShare: Set<HKSampleType> = []
        if hasUpdateKey {
            typesToShare.insert(HKObjectType.workoutType())
            if let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                typesToShare.insert(calType)
            }
            if let distType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                typesToShare.insert(distType)
            }
        }
        
        guard !typesToRead.isEmpty || !typesToShare.isEmpty else {
            DispatchQueue.main.async {
                self.isAuthorized = false
                completion(false)
            }
            return
        }
        
        healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) { [weak self] success, _ in
            DispatchQueue.main.async {
                self?.checkAuthorizationStatus()
                completion(success)
            }
        }
    }
    
    // MARK: - Crash Recovery from watchOS healthd
    public func recoverSessionIfNeeded() {
        guard HKHealthStore.isHealthDataAvailable(), session == nil else { return }
        healthStore.recoverActiveWorkoutSession { [weak self] recoveredSession, _ in
            guard let self = self, let recovered = recoveredSession else { return }
            DispatchQueue.main.async {
                let recoveredBuilder = recovered.associatedWorkoutBuilder()
                self.session = recovered
                self.builder = recoveredBuilder
                recovered.delegate = self
                recoveredBuilder.delegate = self
                recoveredBuilder.dataSource = HKLiveWorkoutDataSource(
                    healthStore: self.healthStore,
                    workoutConfiguration: recovered.workoutConfiguration
                )
                self.isRunning = true
                self.isPaused = (recovered.state == .paused)
                if let startDate = recovered.startDate {
                    self.accumulatedTime = max(0, Date().timeIntervalSince(startDate))
                    self.elapsedTime = self.accumulatedTime
                }
                if !self.isPaused {
                    self.lastResumeDate = Date()
                    self.startTimer()
                }
            }
        }
    }

    // MARK: - Workout Lifecycle
    public func startWorkout(isIndoor: Bool = false) {
        let now = Date()
        accumulatedTime = 0.0
        lastResumeDate = now
        lastSegmentStartDate = now
        elapsedTime = 0.0
        heartRate = 0.0
        activeCalories = 0.0
        walkingDistanceMeters = 0.0
        isRunning = true
        isPaused = false
        startTimer()
        
        guard HKHealthStore.isHealthDataAvailable() else { return }
        guard Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") != nil else { return }

        let launchHKSession: () -> Void = { [weak self] in
            guard let self = self, self.isRunning, self.session == nil else { return }
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .archery
            configuration.locationType = isIndoor ? .indoor : .outdoor
            
            do {
                let newSession = try HKWorkoutSession(healthStore: self.healthStore, configuration: configuration)
                let newBuilder = newSession.associatedWorkoutBuilder()
                
                self.session = newSession
                self.builder = newBuilder
                
                newSession.delegate = self
                newBuilder.delegate = self
                let ds = HKLiveWorkoutDataSource(healthStore: self.healthStore, workoutConfiguration: configuration)
                if let distType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                    ds.enableCollection(for: distType, predicate: nil)
                }
                newBuilder.dataSource = ds
                
                let sessionStart = Date()
                self.lastSegmentStartDate = sessionStart
                newSession.startActivity(with: sessionStart)
                newBuilder.beginCollection(withStart: sessionStart) { _, _ in }
            } catch {
                // Gracefully continue with local timer and CoreMotion if HealthKit session cannot start
            }
        }

        if isAuthorized {
            launchHKSession()
        } else {
            requestAuthorization { _ in
                launchHKSession()
            }
        }
    }

    /// Записывает сегмент завершенной серии в Apple Health / Fitness.app
    public func recordEndSegment(endNumber: Int, endScore: Int) {
        let now = Date()
        let start = min(lastSegmentStartDate, now.addingTimeInterval(-1.0))
        lastSegmentStartDate = now
        guard let b = builder else { return }
        let interval = DateInterval(start: start, end: now)
        let event = HKWorkoutEvent(
            type: .segment,
            dateInterval: interval,
            metadata: [
                "ArcheryEndNumber": endNumber,
                "ArcheryEndScore": endScore
            ]
        )
        b.addWorkoutEvents([event]) { _, _ in }
    }
    
    public func pauseWorkout() {
        guard !isPaused else { return }
        if let resumeDate = lastResumeDate {
            accumulatedTime += Date().timeIntervalSince(resumeDate)
            lastResumeDate = nil
        }
        elapsedTime = accumulatedTime
        session?.pause()
        isPaused = true
        stopTimer()
    }
    
    public func resumeWorkout() {
        guard isPaused else { return }
        lastResumeDate = Date()
        session?.resume()
        isPaused = false
        startTimer()
    }
    
    public func endWorkout(
        discardSession: Bool = false,
        summaryMetadata: [String: Any] = [:],
        completion: ((HKWorkout?) -> Void)? = nil
    ) {
        if let resumeDate = lastResumeDate {
            accumulatedTime += Date().timeIntervalSince(resumeDate)
            lastResumeDate = nil
        }
        elapsedTime = accumulatedTime
        stopTimer()
        isRunning = false
        isPaused = false
        
        if let s = session, let b = builder {
            s.end()
            if discardSession {
                b.discardWorkout()
                DispatchQueue.main.async {
                    self.session = nil
                    self.builder = nil
                    completion?(nil)
                }
            } else {
                let finalizeBlock = { [weak self] in
                    b.endCollection(withEnd: Date()) { _, _ in
                        b.finishWorkout { workout, _ in
                            DispatchQueue.main.async {
                                self?.session = nil
                                self?.builder = nil
                                completion?(workout)
                            }
                        }
                    }
                }
                if !summaryMetadata.isEmpty {
                    b.addMetadata(summaryMetadata) { _, _ in
                        finalizeBlock()
                    }
                } else {
                    finalizeBlock()
                }
            }
        } else {
            completion?(nil)
        }
    }
    
    // MARK: - Timer
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, !self.isPaused else { return }
            let liveDelta = self.lastResumeDate.map { Date().timeIntervalSince($0) } ?? 0.0
            self.elapsedTime = self.accumulatedTime + liveDelta
            WatchSyncService.shared.activeWorkoutState?.elapsedTime = self.elapsedTime
            WatchSyncService.shared.activeWorkoutState?.walkingDistanceMeters = self.walkingDistanceMeters
            
            #if targetEnvironment(simulator)
            if self.heartRate == 0 {
                self.heartRate = Double.random(in: 94...108)
            }
            self.activeCalories += 0.07
            #endif
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - HKWorkoutSessionDelegate
extension WorkoutManager: HKWorkoutSessionDelegate {
    public func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            switch toState {
            case .running:
                self.isRunning = true
                self.isPaused = false
            case .paused:
                self.isPaused = true
            case .ended, .stopped:
                self.isRunning = false
                self.isPaused = false
            default:
                break
            }
        }
    }
    
    public func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}
}

// MARK: - HKLiveWorkoutBuilderDelegate
extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    public func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    
    public func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType else { continue }
            let statistics = workoutBuilder.statistics(for: quantityType)
            
            DispatchQueue.main.async {
                if quantityType == HKQuantityType.quantityType(forIdentifier: .heartRate) {
                    let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
                    if let value = statistics?.mostRecentQuantity()?.doubleValue(for: heartRateUnit) {
                        self.heartRate = value
                    }
                } else if quantityType == HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                    let energyUnit = HKUnit.kilocalorie()
                    if let value = statistics?.sumQuantity()?.doubleValue(for: energyUnit) {
                        self.activeCalories = value
                    }
                } else if quantityType == HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                    if let meters = statistics?.sumQuantity()?.doubleValue(for: .meter()) {
                        self.walkingDistanceMeters = meters
                    }
                }
            }
        }
    }
}
