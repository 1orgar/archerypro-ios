import Foundation
import SwiftData
import WatchConnectivity
import HealthKit
import ArcheryCore

public struct WatchReceivedEnd: Identifiable {
    public var id: UUID = UUID()
    public var endNumber: Int
    public var hits: [ScoreValue]
    public var shots: [ShotBiomechanics]
    public var timestamp: Date
    
    public init(id: UUID = UUID(), endNumber: Int, hits: [ScoreValue], shots: [ShotBiomechanics], timestamp: Date = Date()) {
        self.id = id
        self.endNumber = endNumber
        self.hits = hits
        self.shots = shots
        self.timestamp = timestamp
    }
}

extension Notification.Name {
    public static let sessionCompletedFromWatch = Notification.Name("sessionCompletedFromWatch")
    public static let sessionDeletedFromWatch = Notification.Name("sessionDeletedFromWatch")
}

// MARK: - Phone Sync Service
@Observable
public final class PhoneSyncService: NSObject, WCSessionDelegate {
    public static let shared = PhoneSyncService()
    
    public var isPaired: Bool = false
    public var isWatchAppInstalled: Bool = false
    public var isReachable: Bool = false
    public var lastSyncMessage: String?
    
    public var receivedEnds: [WatchReceivedEnd] = []
    public var onEndReceived: ((Int, [ScoreValue], [ShotBiomechanics]) -> Void)?
    public var onSessionReceived: (([String: Any]) -> Void)?
    
    private var currentModelContext: ModelContext?
    private var sharedContainer: ModelContainer?
    private var pendingSyncWorkItem: DispatchWorkItem?
    
    public override init() {
        super.init()
        activateSession()
    }

    @MainActor
    public func configure(with container: ModelContainer) {
        self.sharedContainer = container
        self.currentModelContext = container.mainContext
        syncInventoryAndLocations(from: container.mainContext, immediate: true)
    }
    
    @MainActor
    private func getContext() -> ModelContext? {
        if let current = currentModelContext {
            return current
        }
        if let container = sharedContainer {
            currentModelContext = container.mainContext
            return container.mainContext
        }
        return nil
    }
    
    public func activateSession() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        checkStatus()
    }
    
    public func checkStatus() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            self.isReachable = session.isReachable
            
            if session.isReachable, let ctx = self.getContext() {
                self.syncInventoryAndLocations(from: ctx)
            }
        }
    }
    
    // MARK: - Data Synchronization
    @MainActor
    public func generateDefaultsPayload(from modelContext: ModelContext) -> [String: Any] {
        let bowDescriptor = FetchDescriptor<BowEquipment>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        let arrowDescriptor = FetchDescriptor<ArrowSet>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        let locDescriptor = FetchDescriptor<ArcheryLocation>(sortBy: [SortDescriptor(\.name)])
        let activePredicate = #Predicate<TrainingSession> { session in
            (session.isCompleted ?? false) == false && (session.isArchived ?? false) == false
        }
        var activeSessionDescriptor = FetchDescriptor<TrainingSession>(
            predicate: activePredicate,
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        activeSessionDescriptor.fetchLimit = 5
        
        let bows = (try? modelContext.fetch(bowDescriptor)) ?? []
        let arrows = (try? modelContext.fetch(arrowDescriptor)) ?? []
        let locations = (try? modelContext.fetch(locDescriptor)) ?? []
        let activeSessions = (try? modelContext.fetch(activeSessionDescriptor)) ?? []
        
        let defaultBow = bows.first(where: { $0.isDefault }) ?? bows.first
        let defaultArrow = arrows.first(where: { $0.isDefault }) ?? arrows.first
        let defaultLocation = locations.first(where: { $0.isFavorite }) ?? locations.first
        
        let hasSetup = (defaultBow != nil && defaultArrow != nil && defaultLocation != nil)
        let isIndoor = defaultLocation?.venueType == .indoor
        
        // Strip rawRecordings from background sync payload to stay strictly below 64 KB WCSession limit
        let bowsList: [[String: Any]] = bows.map { bow in
            let compactCalJson: String = {
                guard let cal = bow.calibration?.strippedForSync(),
                      let data = try? JSONEncoder().encode(cal),
                      let str = String(data: data, encoding: .utf8) else {
                    return ""
                }
                return str
            }()
            return [
                "id": bow.id.uuidString,
                "name": bow.name,
                "division": bow.division.rawValue,
                "drawWeightLbs": bow.drawWeightLbs,
                "isDefault": bow.isDefault,
                "isCalibrated": bow.calibration != nil,
                "calibrationJson": compactCalJson,
                "recoilThresholdG": bow.recoilThresholdG,
                "calibrationTolerancePercent": bow.calibrationTolerancePercent
            ]
        }
        
        let arrowsList: [[String: Any]] = arrows.map { [
            "id": $0.id.uuidString,
            "name": $0.name,
            "spine": $0.spine ?? 0,
            "diameterMm": $0.diameterMm,
            "isDefault": $0.isDefault
        ] }
        
        let locationsList: [[String: Any]] = locations.map { [
            "id": $0.id.uuidString,
            "name": $0.name,
            "isIndoor": $0.venueType == .indoor,
            "isFavorite": $0.isFavorite
        ] }
        
        // Active (Incomplete) Training Sessions (cap at 5 most recent to bound payload size)
        let activeSessionsList: [[String: Any]] = activeSessions.prefix(5).map { s in
            let sortedEnds = s.endsList.sorted(by: { $0.endNumber < $1.endNumber })
            
            var completedEndsList: [[String]] = []
            var completedDetailedEnds: [[ArrowHit]] = []
            var currentHitsList: [String] = []
            var currentDetailedHits: [ArrowHit] = []
            var curEndNum = 1
            
            if let lastEnd = sortedEnds.last {
                let lastSortedHits = lastEnd.hitsList.sorted(by: { $0.orderIndex < $1.orderIndex })
                if lastSortedHits.count < s.arrowsPerEnd {
                    currentHitsList = lastSortedHits.map { $0.scoreRaw }
                    currentDetailedHits = lastSortedHits.map { $0.toDomainHit() }
                    curEndNum = lastEnd.endNumber
                    for end in sortedEnds.dropLast() {
                        let sortedH = end.hitsList.sorted(by: { $0.orderIndex < $1.orderIndex })
                        completedEndsList.append(sortedH.map { $0.scoreRaw })
                        completedDetailedEnds.append(sortedH.map { $0.toDomainHit() })
                    }
                } else {
                    for end in sortedEnds {
                        let sortedH = end.hitsList.sorted(by: { $0.orderIndex < $1.orderIndex })
                        completedEndsList.append(sortedH.map { $0.scoreRaw })
                        completedDetailedEnds.append(sortedH.map { $0.toDomainHit() })
                    }
                    curEndNum = sortedEnds.count + 1
                }
            }

            var dict: [String: Any] = [
                "id": s.id.uuidString,
                "title": s.title,
                "date": s.date.timeIntervalSince1970,
                "bowId": s.bow?.id.uuidString ?? "",
                "bowName": s.bow?.name ?? s.bowNameSnapshot ?? "",
                "arrowSetId": s.arrowSet?.id.uuidString ?? "",
                "arrowSetName": s.arrowSet?.name ?? s.arrowSetNameSnapshot ?? "",
                "locationId": s.location?.id.uuidString ?? "",
                "locationName": s.location?.name ?? s.locationNameSnapshot ?? "",
                "division": s.division.rawValue,
                "isIndoor": s.isIndoor,
                "targetFace": s.targetFace.rawValue,
                "distanceMeters": s.distanceMeters,
                "arrowsPerEnd": s.arrowsPerEnd,
                "totalScore": s.totalScore,
                "totalArrows": s.totalArrowsCount,
                "currentEndNumber": curEndNum,
                "currentEndHits": currentHitsList,
                "completedEnds": completedEndsList
            ]
            if let curData = try? JSONEncoder().encode(currentDetailedHits) {
                dict["currentEndDetailedHitsData"] = curData
            }
            if let compData = try? JSONEncoder().encode(completedDetailedEnds) {
                dict["completedDetailedEndsData"] = compData
            }
            return dict
        }
        
        return [
            "type": "sync_inventory_defaults",
            "hasSetup": hasSetup,
            "bowId": defaultBow?.id.uuidString ?? "",
            "bowName": defaultBow?.name ?? "",
            "division": defaultBow?.division.rawValue ?? BowDivision.recurve.rawValue,
            "arrowSetId": defaultArrow?.id.uuidString ?? "",
            "arrowSetName": defaultArrow?.name ?? "",
            "arrowDiameterMm": defaultArrow?.diameterMm ?? 5.5,
            "locationId": defaultLocation?.id.uuidString ?? "",
            "locationName": defaultLocation?.name ?? "",
            "isIndoor": isIndoor,
            "distanceMeters": isIndoor ? 18.0 : 70.0,
            "targetFace": isIndoor ? TargetFace.wa40_triple_vertical.rawValue : TargetFace.wa122.rawValue,
            "arrowsPerEnd": isIndoor ? 3 : 6,
            "bowsList": bowsList,
            "arrowsList": arrowsList,
            "locationsList": locationsList,
            "activeSessions": activeSessionsList
        ]
    }
    
    public func syncInventoryAndLocations(from modelContext: ModelContext, immediate: Bool = false) {
        self.currentModelContext = modelContext
        guard WCSession.isSupported() else { return }

        pendingSyncWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                let session = WCSession.default
                guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
                let payload = self.generateDefaultsPayload(from: modelContext)
                try? session.updateApplicationContext(payload)
                if session.isReachable {
                    session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
                }
            }
        }
        pendingSyncWorkItem = work
        if immediate {
            DispatchQueue.main.async(execute: work)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }
    }
    
    public func deleteBowCalibration(bowId: UUID? = nil, bowName: String) {
        Task { @MainActor in
            if let ctx = self.getContext() {
                let bows = (try? ctx.fetch(FetchDescriptor<BowEquipment>())) ?? []
                let targetBow = bows.first(where: { bowId != nil && $0.id == bowId })
                    ?? bows.first(where: { $0.name == bowName })
                if let targetBow {
                    targetBow.calibrationJson = nil
                    try? ctx.save()
                }
                self.syncInventoryAndLocations(from: ctx, immediate: true)
            }
        }
        
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        let msg: [String: Any] = [
            "type": "delete_bow_calibration",
            "bowId": bowId?.uuidString ?? "",
            "bowName": bowName
        ]
        if session.activationState == .activated && session.isPaired && session.isWatchAppInstalled {
            if session.isReachable {
                session.sendMessage(msg, replyHandler: nil) { _ in
                    session.transferUserInfo(msg)
                }
            } else {
                session.transferUserInfo(msg)
            }
        }
    }
    
    public func finishSessionOnWatch(sessionId: UUID) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        
        let message: [String: Any] = [
            "type": "session_completed_from_phone",
            "sessionId": sessionId.uuidString
        ]
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { _ in
                session.transferUserInfo(message)
            }
        } else {
            session.transferUserInfo(message)
        }
    }
    
    // MARK: - WCSessionDelegate
    public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            self.isReachable = session.isReachable
            
            if let ctx = self.getContext() {
                self.syncInventoryAndLocations(from: ctx, immediate: true)
            }
        }
    }
    
    public func sessionDidBecomeInactive(_ session: WCSession) {
        checkStatus()
    }
    
    public func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
    
    public func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
            if session.isReachable, let ctx = self.getContext() {
                self.syncInventoryAndLocations(from: ctx, immediate: true)
            }
        }
    }
    
    public func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            if session.isPaired, let ctx = self.getContext() {
                self.syncInventoryAndLocations(from: ctx, immediate: true)
            }
        }
    }
    
    public func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        if let type = message["type"] as? String, type == "request_inventory_defaults" {
            Task { @MainActor in
                if let ctx = self.getContext() {
                    self.syncInventoryAndLocations(from: ctx, immediate: true)
                }
            }
            return
        }
        processIncoming(message)
    }
    
    public func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        if let type = message["type"] as? String, type == "request_inventory_defaults" {
            Task { @MainActor in
                if let ctx = self.getContext() {
                    let payload = self.generateDefaultsPayload(from: ctx)
                    replyHandler(payload)
                } else {
                    replyHandler(["status": "no_context"])
                }
            }
            return
        }
        processIncoming(message)
        replyHandler(["status": "ok"])
    }
    
    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        processIncoming(userInfo)
    }

    @MainActor
    private func findOrCreateWatchSession(from data: [String: Any], in ctx: ModelContext) -> TrainingSession {
        let sessionIdStr = data["sessionId"] as? String ?? UUID().uuidString
        let sessionId = UUID(uuidString: sessionIdStr) ?? UUID()

        if let existing = (try? ctx.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == sessionId })))?.first {
            return existing
        }

        let title = data["title"] as? String ?? L10n.tr("Тренировка с Apple Watch", "Apple Watch Workout")
        let bowId = (data["bowId"] as? String).flatMap(UUID.init(uuidString:))
        let arrowId = (data["arrowSetId"] as? String).flatMap(UUID.init(uuidString:))
        let locId = (data["locationId"] as? String).flatMap(UUID.init(uuidString:))
        let bowName = data["bowName"] as? String ?? ""
        let arrowSetName = data["arrowSetName"] as? String ?? ""
        let locName = data["locationName"] as? String ?? ""
        let divRaw = data["division"] as? String ?? BowDivision.recurve.rawValue
        let division = BowDivision(rawValue: divRaw) ?? .recurve
        let isIndoor = data["isIndoor"] as? Bool ?? true
        let distance = data["distanceMeters"] as? Double ?? 18.0
        let arrowsPerEnd = data["arrowsPerEnd"] as? Int ?? 3
        let targetFaceRaw = data["targetFace"] as? String ?? TargetFace.wa40_triple_vertical.rawValue
        let targetFace = TargetFace(rawValue: targetFaceRaw) ?? .wa40_triple_vertical
        let startTs = data["startTimestamp"] as? Double ?? data["timestamp"] as? Double
        let sessionDate = startTs.map { Date(timeIntervalSince1970: $0) } ?? Date()

        let bows = (try? ctx.fetch(FetchDescriptor<BowEquipment>())) ?? []
        let arrows = (try? ctx.fetch(FetchDescriptor<ArrowSet>())) ?? []
        let locs = (try? ctx.fetch(FetchDescriptor<ArcheryLocation>())) ?? []

        let matchedBow = bows.first(where: { bowId != nil && $0.id == bowId })
            ?? (!bowName.isEmpty ? bows.first(where: { $0.name == bowName }) : nil)
            ?? bows.first(where: { $0.isDefault })
            ?? bows.first
        let matchedArrow = arrows.first(where: { arrowId != nil && $0.id == arrowId })
            ?? (!arrowSetName.isEmpty ? arrows.first(where: { $0.name == arrowSetName }) : nil)
            ?? arrows.first(where: { $0.isDefault })
            ?? arrows.first
        let matchedLoc = locs.first(where: { locId != nil && $0.id == locId })
            ?? (!locName.isEmpty ? locs.first(where: { $0.name == locName }) : nil)
            ?? locs.first(where: { $0.isFavorite })
            ?? locs.first

        let newSession = TrainingSession(
            id: sessionId,
            date: sessionDate,
            title: title,
            division: matchedBow?.division ?? division,
            targetFace: targetFace,
            distanceMeters: distance,
            isIndoor: isIndoor,
            arrowsPerEnd: arrowsPerEnd,
            isCompleted: false,
            bow: matchedBow,
            arrowSet: matchedArrow,
            location: matchedLoc
        )
        if newSession.bowNameSnapshot == nil && !bowName.isEmpty { newSession.bowNameSnapshot = bowName }
        if newSession.arrowSetNameSnapshot == nil && !arrowSetName.isEmpty { newSession.arrowSetNameSnapshot = arrowSetName }
        if newSession.locationNameSnapshot == nil && !locName.isEmpty { newSession.locationNameSnapshot = locName }
        ctx.insert(newSession)
        return newSession
    }

    @MainActor
    private func persistBiomechanics(_ shots: [ShotBiomechanics], into session: TrainingSession, ctx: ModelContext) {
        guard !shots.isEmpty else { return }
        let existingIds = Set(session.biomechanicsShotsList.map { $0.id })
        for shot in shots where !existingIds.contains(shot.id) {
            let persisted = PersistedShotBiomechanics(from: shot, session: session)
            if session.biomechanicsShots == nil { session.biomechanicsShots = [] }
            session.biomechanicsShots?.append(persisted)
            ctx.insert(persisted)
        }
    }
    
    private func processIncoming(_ data: [String: Any]) {
        guard let type = data["type"] as? String else { return }
        
        Task { @MainActor in
            guard let ctx = self.getContext() else { return }
            
            switch type {
            case "start_session_from_watch":
                _ = self.findOrCreateWatchSession(from: data, in: ctx)
                try? ctx.save()
                self.syncInventoryAndLocations(from: ctx)
                
            case "end_completed":
                let endNum = data["endNumber"] as? Int ?? 1
                let hitStrings = data["hits"] as? [String] ?? []
                let scoreValues = hitStrings.compactMap { ScoreValue(rawValue: $0) }
                
                var detailedHits: [ArrowHit] = []
                if let hitsData = data["detailedHitsData"] as? Data,
                   let decoded = try? JSONDecoder().decode([ArrowHit].self, from: hitsData) {
                    detailedHits = decoded
                }
                
                var shots: [ShotBiomechanics] = []
                if let shotsData = data["shotsData"] as? Data,
                   let decoded = try? JSONDecoder().decode([ShotBiomechanics].self, from: shotsData) {
                    shots = decoded
                }
                
                let session = self.findOrCreateWatchSession(from: data, in: ctx)
                self.upsertEnd(endNumber: endNum, scoreValues: scoreValues, detailedHits: detailedHits, into: session, ctx: ctx)
                self.persistBiomechanics(shots, into: session, ctx: ctx)
                try? ctx.save()
                self.syncInventoryAndLocations(from: ctx)
                
                self.receivedEnds.append(WatchReceivedEnd(endNumber: endNum, hits: scoreValues, shots: shots))
                let hitsText = scoreValues.map { $0.displayString }.joined(separator: ", ")
                let total = scoreValues.reduce(0) { $0 + $1.points }
                self.lastSyncMessage = "⌚ Apple Watch: \(L10n.end) #\(endNum) [\(hitsText)] — \(total) \(L10n.points)"
                self.onEndReceived?(endNum, scoreValues, shots)
                
            case "session_completed":
                let session = self.findOrCreateWatchSession(from: data, in: ctx)

                // Reconcile full ends & coordinates so offline / out-of-order Watch workouts never lose data
                let rawEnds = data["ends"] as? [[String]] ?? []
                var structuredDetailedEnds: [[ArrowHit]] = []
                if let detailedEndsData = data["detailedEndsData"] as? Data,
                   let decodedEnds = try? JSONDecoder().decode([[ArrowHit]].self, from: detailedEndsData) {
                    structuredDetailedEnds = decodedEnds
                } else if let flatDetailedData = data["detailedHitsData"] as? Data,
                          let flatDecoded = try? JSONDecoder().decode([ArrowHit].self, from: flatDetailedData) {
                    // Split flat array according to rawEnds counts
                    var cursor = 0
                    for endRaw in rawEnds {
                        let sliceEnd = min(flatDecoded.count, cursor + endRaw.count)
                        if cursor < sliceEnd {
                            structuredDetailedEnds.append(Array(flatDecoded[cursor..<sliceEnd]))
                        } else {
                            structuredDetailedEnds.append([])
                        }
                        cursor = sliceEnd
                    }
                }

                for (idx, rawEnd) in rawEnds.enumerated() {
                    let endNumber = idx + 1
                    let scores = rawEnd.compactMap { ScoreValue(rawValue: $0) }
                    let detailed = structuredDetailedEnds.indices.contains(idx) ? structuredDetailedEnds[idx] : []
                    let existingEnd = session.endsList.first(where: { $0.endNumber == endNumber })
                    let existingHasCoords = existingEnd?.hitsList.contains(where: { $0.normalizedX != nil }) ?? false
                    let incomingHasCoords = detailed.contains(where: { $0.normalizedX != nil })
                    if existingEnd == nil || (existingEnd?.hitsList.count ?? 0) < scores.count || (!existingHasCoords && incomingHasCoords) {
                        self.upsertEnd(endNumber: endNumber, scoreValues: scores, detailedHits: detailed, into: session, ctx: ctx)
                    }
                }

                if let shotsData = data["shotsData"] as? Data,
                   let allShots = try? JSONDecoder().decode([ShotBiomechanics].self, from: shotsData) {
                    self.persistBiomechanics(allShots, into: session, ctx: ctx)
                }

                if let elapsed = data["elapsedTime"] as? Double, elapsed > 0 {
                    session.elapsedDurationSeconds = elapsed
                }
                if let walkDist = data["walkingDistanceMeters"] as? Double, walkDist > 0 {
                    session.walkingDistanceMeters = walkDist
                }
                if let savedHK = data["savedToHealthKit"] as? Bool, savedHK {
                    session.hasHealthKitRecord = true
                }
                
                let emptyEnds = session.endsList.filter { $0.hitsList.isEmpty }
                for emptyEnd in emptyEnds {
                    ctx.delete(emptyEnd)
                }
                session.ends?.removeAll(where: { $0.hitsList.isEmpty })
                
                if session.totalArrowsCount == 0 || session.endsList.isEmpty {
                    let deletedId = session.id
                    ctx.delete(session)
                    try? ctx.save()
                    NotificationCenter.default.post(name: .sessionDeletedFromWatch, object: deletedId)
                } else {
                    if let lastEnd = session.endsList.sorted(by: { $0.endNumber < $1.endNumber }).last,
                       lastEnd.hitsList.count < session.arrowsPerEnd {
                        let missingCount = session.arrowsPerEnd - lastEnd.hitsList.count
                        for _ in 0..<missingCount {
                            let order = lastEnd.hitsList.count
                            let spotIdx: Int? = session.targetFace.isMultiSpot ? min(order, 2) : nil
                            let missHit = PersistedArrowHit(
                                scoreValue: .miss,
                                spotIndex: spotIdx,
                                orderIndex: order,
                                end: lastEnd
                            )
                            if lastEnd.hits == nil { lastEnd.hits = [] }
                            lastEnd.hits?.append(missHit)
                            ctx.insert(missHit)
                        }
                    }
                    
                    session.isSessionCompleted = true
                    session.completedAt = Date()
                    try? ctx.save()
                    NotificationCenter.default.post(name: .sessionCompletedFromWatch, object: session.id)

                    let score = session.totalScore
                    let arrows = session.totalArrowsCount
                    self.lastSyncMessage = "⌚ \(L10n.completed) \(session.title): \(arrows) \(L10n.shots.lowercased()), \(score) \(L10n.points)"
                }
                self.syncInventoryAndLocations(from: ctx, immediate: true)
                self.onSessionReceived?(data)
                
            case "save_bow_calibration":
                let bowId = (data["bowId"] as? String).flatMap(UUID.init(uuidString:))
                let bowName = data["bowName"] as? String ?? ""
                let calJson = data["calibrationJson"] as? String ?? ""
                guard !calJson.isEmpty else { break }
                let bows = (try? ctx.fetch(FetchDescriptor<BowEquipment>())) ?? []
                let targetBow = bows.first(where: { bowId != nil && $0.id == bowId })
                    ?? (!bowName.isEmpty ? bows.first(where: { $0.name == bowName }) : nil)
                if let targetBow {
                    targetBow.calibrationJson = calJson
                    if let decoded = targetBow.calibration {
                        targetBow.recoilThresholdG = decoded.effectiveMinG
                        targetBow.calibrationTolerancePercent = decoded.tolerancePercent
                    }
                    try? ctx.save()
                    self.syncInventoryAndLocations(from: ctx, immediate: true)
                }
                
            default:
                break
            }
        }
    }

    @MainActor
    private func upsertEnd(
        endNumber: Int,
        scoreValues: [ScoreValue],
        detailedHits: [ArrowHit],
        into session: TrainingSession,
        ctx: ModelContext
    ) {
        let emptyEnds = session.endsList.filter { $0.hitsList.isEmpty && $0.endNumber != endNumber }
        for emptyEnd in emptyEnds {
            ctx.delete(emptyEnd)
        }
        session.ends?.removeAll(where: { $0.hitsList.isEmpty && $0.endNumber != endNumber })

        let targetEnd: SessionEnd
        if let existingEnd = session.endsList.first(where: { $0.endNumber == endNumber }) {
            for h in existingEnd.hitsList {
                ctx.delete(h)
            }
            existingEnd.hits?.removeAll()
            targetEnd = existingEnd
        } else {
            let newEnd = SessionEnd(endNumber: endNumber, session: session)
            if session.ends == nil { session.ends = [] }
            session.ends?.append(newEnd)
            ctx.insert(newEnd)
            targetEnd = newEnd
        }

        let count = max(scoreValues.count, detailedHits.count)
        for idx in 0..<count {
            let detailed = detailedHits.indices.contains(idx) ? detailedHits[idx] : nil
            let fallbackScore = scoreValues.indices.contains(idx) ? scoreValues[idx] : .miss
            let hit = PersistedArrowHit(
                id: detailed?.id ?? UUID(),
                scoreValue: detailed?.score ?? fallbackScore,
                normalizedX: detailed?.normalizedX,
                normalizedY: detailed?.normalizedY,
                distanceToCenterMm: detailed?.distanceToCenterMm,
                spotIndex: detailed?.spotIndex,
                arrowNumber: detailed?.arrowNumber,
                isInnerTen: detailed?.isInnerTen ?? false,
                specialFlag: detailed?.specialFlag,
                orderIndex: idx,
                end: targetEnd
            )
            if targetEnd.hits == nil { targetEnd.hits = [] }
            targetEnd.hits?.append(hit)
            ctx.insert(hit)
        }
    }
}

// MARK: - HealthKit Service for Apple Health Integration
@Observable
public final class HealthKitService: NSObject {
    public static let shared = HealthKitService()
    
    public let healthStore = HKHealthStore()
    public var isAuthorized: Bool = false
    public var weeklyArcheryDurationSeconds: TimeInterval = 0
    public var weeklyActiveCalories: Double = 0
    public var averageHeartRate: Double = 0
    public var latestHRVMs: Double? = nil
    public var latestRestingHRBpm: Double? = nil
    public var userBodyMassKg: Double = 74.0
    public var lastSyncedDate: Date? = nil

    /// Индекс готовности ЦНС лучника (0..100%) на основе вариабельности сердечного ритма (HRV SDNN) и пульса покоя
    public var cnsReadinessScore: Int? {
        guard latestHRVMs != nil || latestRestingHRBpm != nil else { return nil }
        let hrvPart: Double = {
            guard let hrv = latestHRVMs else { return 78.0 }
            // SDNN 20мс -> ~45%, 50мс -> ~80%, 80+мс -> ~96%
            return max(30.0, min(99.0, 32.0 + hrv * 0.85))
        }()
        let rhrPart: Double = {
            guard let rhr = latestRestingHRBpm else { return 80.0 }
            // Пульс покоя 52 bpm -> ~94%, 68 bpm -> ~78%, 85 bpm -> ~55%
            return max(35.0, min(98.0, 132.0 - rhr * 0.82))
        }()
        return Int(round(hrvPart * 0.62 + rhrPart * 0.38))
    }
    
    public override init() {
        super.init()
        checkAuthorizationStatus()
    }
    
    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }
    
    public func checkAuthorizationStatus() {
        guard isAvailable else { return }
        
        let workoutType = HKQuantityType.workoutType()
        let status = healthStore.authorizationStatus(for: workoutType)
        DispatchQueue.main.async {
            self.isAuthorized = (status == .sharingAuthorized)
        }
    }
    
    public func requestAuthorization(completion: @escaping (Bool) -> Void) {
        guard isAvailable else {
            completion(false)
            return
        }
        
        var typesToRead: Set<HKObjectType> = [
            HKQuantityType.workoutType()
        ]
        if let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            typesToRead.insert(hrType)
        }
        if let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            typesToRead.insert(calType)
        }
        if let hrvType = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) {
            typesToRead.insert(hrvType)
        }
        if let rhrType = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) {
            typesToRead.insert(rhrType)
        }
        if let massType = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            typesToRead.insert(massType)
        }
        
        var typesToShare: Set<HKSampleType> = [
            HKQuantityType.workoutType()
        ]
        if let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            typesToShare.insert(calType)
        }
        if let distType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
            typesToShare.insert(distType)
        }
        
        healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) { [weak self] success, _ in
            DispatchQueue.main.async {
                self?.checkAuthorizationStatus()
                if success {
                    self?.fetchWeeklyHealthStats()
                    self?.fetchReadinessAndBiometrics()
                }
                completion(success)
            }
        }
    }
    
    /// Сохранение завершенной на iPhone тренировки по стрельбе из лука в Apple Health (без дублей с Watch и без многосуточных простоев)
    public func saveArcheryWorkout(
        for session: TrainingSession,
        completion: ((Bool, Error?) -> Void)? = nil
    ) {
        guard !session.hasHealthKitRecord else {
            completion?(true, nil)
            return
        }
        guard isAvailable, isAuthorized else {
            completion?(false, nil)
            return
        }
        guard let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            completion?(false, nil)
            return
        }
        
        let endDate = session.completedAt ?? Date()
        let activeDuration = min(6 * 3600.0, max(60.0, session.estimatedActiveDurationSeconds))
        let effectiveStart = max(session.date, endDate.addingTimeInterval(-activeDuration))
        let finalDuration = max(60.0, endDate.timeIntervalSince(effectiveStart))
        let finalStart = endDate.addingTimeInterval(-finalDuration)

        // Персонализированный расход энергии: постуральная база (3.2 MET по массе тела) + механическая работа натяжения лука + поход к щитам
        let massKg = max(42.0, min(140.0, userBodyMassKg))
        let drawLbs = session.bow?.drawWeightLbs ?? 36.0
        let totalArrows = session.totalArrowsCount
        let posturalKcal = (finalDuration / 3600.0) * 3.1 * massKg
        // Механическая энергия растяжки 1 выстрела (~0.5 * F * dX) при мышечном КПД ~21%
        let drawForceN = drawLbs * 4.44822
        let mechanicalJoulesPerShot = 0.58 * drawForceN * 0.52
        let shootingWorkKcal = (Double(totalArrows) * mechanicalJoulesPerShot) / (4184.0 * 0.21)
        let walkKm = session.effectiveWalkingDistanceMeters / 1000.0
        let walkingKcal = walkKm * massKg * 0.65
        let estimatedKcal = max(6.0, posturalKcal + shootingWorkKcal + walkingKcal)
        let energyBurned = HKQuantity(unit: .kilocalorie(), doubleValue: estimatedKcal)
        
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .archery
        configuration.locationType = session.isIndoor ? .indoor : .outdoor
        
        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: configuration, device: .local())
        let totalScore = session.totalScore
        let isIndoor = session.isIndoor
        
        builder.beginCollection(withStart: finalStart) { success, error in
            guard success else {
                completion?(false, error)
                return
            }
            
            let metadata: [String: Any] = [
                HKMetadataKeyIndoorWorkout: isIndoor,
                "ArcheryTotalArrows": totalArrows,
                "ArcheryTotalScore": totalScore,
                "ArcheryAppName": "ArcheryPro"
            ]
            
            builder.addMetadata(metadata) { _, _ in
                let calSample = HKCumulativeQuantitySample(
                    type: calType,
                    quantity: energyBurned,
                    start: finalStart,
                    end: endDate
                )
                
                builder.add([calSample]) { _, _ in
                    builder.endCollection(withEnd: endDate) { success, error in
                        guard success else {
                            completion?(false, error)
                            return
                        }
                        
                        builder.finishWorkout { workout, error in
                            DispatchQueue.main.async {
                                if workout != nil {
                                    session.hasHealthKitRecord = true
                                    self.lastSyncedDate = Date()
                                    self.fetchWeeklyHealthStats()
                                    completion?(true, nil)
                                } else {
                                    completion?(false, error)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    
    /// Загрузка агрегированных данных тренировок Archery из Apple Health за последние 7 дней
    public func fetchWeeklyHealthStats() {
        guard isAvailable && isAuthorized else { return }
        
        let calendar = Calendar.current
        let now = Date()
        guard let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) else { return }
        
        let predicate = HKQuery.predicateForSamples(withStart: sevenDaysAgo, end: now, options: .strictStartDate)
        let workoutPredicate = HKQuery.predicateForWorkouts(with: .archery)
        let compoundPredicate = NSCompoundPredicate(andPredicateWithSubpredicates: [predicate, workoutPredicate])
        
        let query = HKSampleQuery(
            sampleType: .workoutType(),
            predicate: compoundPredicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
        ) { [weak self] _, samples, _ in
            guard let workouts = samples as? [HKWorkout] else { return }
            
            var totalDuration: TimeInterval = 0
            var totalKcal: Double = 0
            
            for w in workouts {
                totalDuration += w.duration
                if let calType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
                   let stats = w.statistics(for: calType),
                   let sum = stats.sumQuantity()?.doubleValue(for: .kilocalorie()) {
                    totalKcal += sum
                } else if let legacy = w.totalEnergyBurned?.doubleValue(for: .kilocalorie()) {
                    totalKcal += legacy
                }
            }
            
            DispatchQueue.main.async {
                self?.weeklyArcheryDurationSeconds = totalDuration
                self?.weeklyActiveCalories = totalKcal
            }
        }
        
        healthStore.execute(query)
        fetchReadinessAndBiometrics()
    }

    /// Чтение ВСР (HRV SDNN), пульса покоя и массы тела для индекса готовности ЦНС и точной биоэнергетики
    public func fetchReadinessAndBiometrics() {
        guard isAvailable else { return }
        let sortLatest = [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]

        if let hrvType = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) {
            let q = HKSampleQuery(sampleType: hrvType, predicate: nil, limit: 1, sortDescriptors: sortLatest) { [weak self] _, samples, _ in
                if let sample = samples?.first as? HKQuantitySample {
                    let ms = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
                    DispatchQueue.main.async { self?.latestHRVMs = ms }
                }
            }
            healthStore.execute(q)
        }

        if let rhrType = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) {
            let q = HKSampleQuery(sampleType: rhrType, predicate: nil, limit: 1, sortDescriptors: sortLatest) { [weak self] _, samples, _ in
                if let sample = samples?.first as? HKQuantitySample {
                    let bpm = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
                    DispatchQueue.main.async { self?.latestRestingHRBpm = bpm }
                }
            }
            healthStore.execute(q)
        }

        if let massType = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            let q = HKSampleQuery(sampleType: massType, predicate: nil, limit: 1, sortDescriptors: sortLatest) { [weak self] _, samples, _ in
                if let sample = samples?.first as? HKQuantitySample {
                    let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                    if kg > 25 {
                        DispatchQueue.main.async { self?.userBodyMassKg = kg }
                    }
                }
            }
            healthStore.execute(q)
        }
    }
}
