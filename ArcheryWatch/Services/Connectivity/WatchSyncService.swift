import Foundation
import WatchConnectivity
import ArcheryCore

public final class WatchSyncService: NSObject, WCSessionDelegate {
    public static let shared = WatchSyncService()
    
    public var activeWorkoutState: WatchWorkoutState?
    
    public var isReachable: Bool {
        WCSession.isSupported() && WCSession.default.isReachable
    }
    
    public override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    /// Надежная отправка: при ошибке интерактивного `sendMessage` гарантированно ставит пакет в фоновую очередь `transferUserInfo`
    private func sendReliably(_ message: [String: Any]) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { _ in
                session.transferUserInfo(message)
            }
        } else {
            session.transferUserInfo(message)
        }
    }
    
    public func requestDefaultsFromPhone() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        let message: [String: Any] = ["type": "request_inventory_defaults"]
        
        if session.isReachable {
            session.sendMessage(message, replyHandler: { [weak self] reply in
                self?.processIncoming(reply)
            }, errorHandler: { [weak self] _ in
                if !session.receivedApplicationContext.isEmpty {
                    self?.processIncoming(session.receivedApplicationContext)
                }
            })
        } else if !session.receivedApplicationContext.isEmpty {
            processIncoming(session.receivedApplicationContext)
        }
    }
    
    public func startSessionOnPhone(state: WatchWorkoutState) {
        guard WCSession.isSupported(), state.isScoreTrackingEnabled else { return }
        
        let message: [String: Any] = [
            "type": "start_session_from_watch",
            "sessionId": state.sessionId.uuidString,
            "title": state.sessionTitle,
            "locationId": state.locationId?.uuidString ?? "",
            "locationName": state.locationName,
            "bowId": state.bowId?.uuidString ?? "",
            "bowName": state.bowName,
            "arrowSetId": state.arrowSetId?.uuidString ?? "",
            "arrowSetName": state.arrowSetName,
            "division": state.bowDivision.rawValue,
            "isIndoor": state.isIndoor,
            "targetFace": state.targetFace.rawValue,
            "distanceMeters": state.distanceMeters,
            "arrowsPerEnd": state.arrowsPerEnd,
            "startTimestamp": state.sessionStartedAt.timeIntervalSince1970,
            "timestamp": Date().timeIntervalSince1970
        ]
        
        sendReliably(message)
    }
    
    public func sendCompletedEnd(
        state: WatchWorkoutState,
        endNumber: Int,
        hits: [ScoreValue],
        detailedHits: [ArrowHit] = [],
        shots: [ShotBiomechanics] = []
    ) {
        guard WCSession.isSupported() else { return }
        
        let hitStrings = hits.map { $0.rawValue }
        let shotsData = try? JSONEncoder().encode(shots)
        let detailedHitsData = try? JSONEncoder().encode(detailedHits)
        
        var message: [String: Any] = [
            "type": "end_completed",
            "sessionId": state.sessionId.uuidString,
            "title": state.sessionTitle,
            "locationId": state.locationId?.uuidString ?? "",
            "locationName": state.locationName,
            "bowId": state.bowId?.uuidString ?? "",
            "bowName": state.bowName,
            "arrowSetId": state.arrowSetId?.uuidString ?? "",
            "arrowSetName": state.arrowSetName,
            "division": state.bowDivision.rawValue,
            "isIndoor": state.isIndoor,
            "targetFace": state.targetFace.rawValue,
            "distanceMeters": state.distanceMeters,
            "arrowsPerEnd": state.arrowsPerEnd,
            "startTimestamp": state.sessionStartedAt.timeIntervalSince1970,
            "endNumber": endNumber,
            "hits": hitStrings,
            "timestamp": Date().timeIntervalSince1970
        ]
        if let data = detailedHitsData {
            message["detailedHitsData"] = data
        }
        if let data = shotsData {
            message["shotsData"] = data
        }
        
        sendReliably(message)
    }
    
    public func sendCompletedSession(state: WatchWorkoutState, savedToHealthKit: Bool = false) {
        guard WCSession.isSupported(), state.isScoreTrackingEnabled else { return }
        
        state.finalizeIncompleteEndWithMisses()
        
        let allShotsData = try? JSONEncoder().encode(state.allSessionShots)
        let endsData = state.completedEnds.map { $0.map { $0.rawValue } }
        let detailedEndsData = try? JSONEncoder().encode(state.completedDetailedEnds)
        let allDetailedHits = state.completedDetailedEnds.flatMap { $0 }
        let detailedHitsData = try? JSONEncoder().encode(allDetailedHits)
        
        var message: [String: Any] = [
            "type": "session_completed",
            "sessionId": state.sessionId.uuidString,
            "title": state.sessionTitle,
            "locationId": state.locationId?.uuidString ?? "",
            "locationName": state.locationName,
            "bowId": state.bowId?.uuidString ?? "",
            "bowName": state.bowName,
            "arrowSetId": state.arrowSetId?.uuidString ?? "",
            "arrowSetName": state.arrowSetName,
            "division": state.bowDivision.rawValue,
            "isIndoor": state.isIndoor,
            "targetFace": state.targetFace.rawValue,
            "distanceMeters": state.distanceMeters,
            "arrowsPerEnd": state.arrowsPerEnd,
            "totalScore": state.totalScore,
            "totalArrows": state.totalArrowsShot,
            "ends": endsData,
            "averageStability": state.averageStabilityScore,
            "averageAimDuration": state.averageAimDuration,
            "elapsedTime": state.elapsedTime,
            "walkingDistanceMeters": state.walkingDistanceMeters,
            "savedToHealthKit": savedToHealthKit,
            "startTimestamp": state.sessionStartedAt.timeIntervalSince1970,
            "timestamp": Date().timeIntervalSince1970
        ]
        if let data = detailedEndsData {
            message["detailedEndsData"] = data
        }
        if let data = detailedHitsData {
            message["detailedHitsData"] = data
        }
        if let data = allShotsData {
            message["shotsData"] = data
        }
        
        sendReliably(message)
    }
    
    public func saveBowCalibrationToPhone(bowId: UUID? = nil, bowName: String, calibration: BowCalibration) {
        guard WCSession.isSupported() else { return }
        guard let encoded = try? JSONEncoder().encode(calibration),
              let jsonStr = String(data: encoded, encoding: .utf8) else { return }
        
        let message: [String: Any] = [
            "type": "save_bow_calibration",
            "bowId": bowId?.uuidString ?? "",
            "bowName": bowName,
            "calibrationJson": jsonStr
        ]
        
        sendReliably(message)
    }
    
    // MARK: - WCSessionDelegate
    public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if activationState == .activated {
            if !session.receivedApplicationContext.isEmpty {
                processIncoming(session.receivedApplicationContext)
            }
            requestDefaultsFromPhone()
        }
    }
    
    public func sessionReachabilityDidChange(_ session: WCSession) {
        if session.isReachable {
            requestDefaultsFromPhone()
        }
    }
    
    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        processIncoming(applicationContext)
    }
    
    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        processIncoming(userInfo)
    }
    
    public func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        processIncoming(message)
    }
    
    private func processIncoming(_ data: [String: Any]) {
        guard let type = data["type"] as? String else { return }
        
        DispatchQueue.main.async {
            var settings = MotionShotDetector.shared.settings
            
            if type == "sync_inventory_defaults" {
                if let hasSetup = data["hasSetup"] as? Bool {
                    settings.hasPhoneSetup = hasSetup
                }
                if let locIdStr = data["locationId"] as? String, let locId = UUID(uuidString: locIdStr), settings.locationName.isEmpty {
                    settings.locationId = locId
                }
                if let loc = data["locationName"] as? String, !loc.isEmpty, settings.locationName.isEmpty {
                    settings.locationName = loc
                }
                if let bowIdStr = data["bowId"] as? String, let bowId = UUID(uuidString: bowIdStr), settings.bowName.isEmpty {
                    settings.bowId = bowId
                }
                if let bow = data["bowName"] as? String, !bow.isEmpty, settings.bowName.isEmpty {
                    settings.bowName = bow
                }
                if let arrowIdStr = data["arrowSetId"] as? String, let arrowId = UUID(uuidString: arrowIdStr), settings.arrowSetName.isEmpty {
                    settings.arrowSetId = arrowId
                }
                if let arrow = data["arrowSetName"] as? String, !arrow.isEmpty, settings.arrowSetName.isEmpty {
                    settings.arrowSetName = arrow
                }
                if let arrowDiam = data["arrowDiameterMm"] as? Double {
                    settings.arrowDiameterMm = arrowDiam
                }
                if let divRaw = data["division"] as? String, let div = BowDivision(rawValue: divRaw), settings.availableBows.isEmpty {
                    settings.bowDivision = div
                }
                if let isIndoor = data["isIndoor"] as? Bool, settings.availableLocations.isEmpty {
                    settings.isIndoor = isIndoor
                }
                if let dist = data["distanceMeters"] as? Double, settings.availableLocations.isEmpty {
                    settings.distanceMeters = dist
                }
                if let targetFaceRaw = data["targetFace"] as? String, let tf = TargetFace(rawValue: targetFaceRaw), settings.availableLocations.isEmpty {
                    settings.targetFace = tf
                }
                if let ape = data["arrowsPerEnd"] as? Int, settings.availableLocations.isEmpty {
                    settings.arrowsPerEnd = ape
                }
                
                // Parse Bows List & Existing Calibrations
                if let rawBows = data["bowsList"] as? [[String: Any]] {
                    var bows: [SyncedBowInfo] = []
                    for dict in rawBows {
                        guard let idStr = dict["id"] as? String, let id = UUID(uuidString: idStr) else { continue }
                        let name = dict["name"] as? String ?? ""
                        let divRaw = dict["division"] as? String ?? BowDivision.recurve.rawValue
                        let div = BowDivision(rawValue: divRaw) ?? .recurve
                        let weight = dict["drawWeightLbs"] as? Double ?? 38.0
                        let isDef = dict["isDefault"] as? Bool ?? false
                        let isCal = dict["isCalibrated"] as? Bool ?? false
                        let recoilG = dict["recoilThresholdG"] as? Double ?? 2.2
                        let tolPercent = dict["calibrationTolerancePercent"] as? Double ?? 25.0
                        
                        if let calJson = dict["calibrationJson"] as? String,
                           !calJson.isEmpty,
                           let calData = calJson.data(using: .utf8),
                           let decoded = try? JSONDecoder().decode(BowCalibration.self, from: calData) {
                            settings.bowCalibrations[id.uuidString] = decoded
                            settings.bowCalibrations[name] = decoded
                        }
                        
                        bows.append(SyncedBowInfo(
                            id: id,
                            name: name,
                            division: div,
                            drawWeightLbs: weight,
                            isDefault: isDef,
                            isCalibrated: isCal,
                            recoilThresholdG: recoilG,
                            calibrationTolerancePercent: tolPercent
                        ))
                    }
                    settings.availableBows = bows
                    if let matched = bows.first(where: { settings.bowId != nil && $0.id == settings.bowId })
                        ?? bows.first(where: { $0.name == settings.bowName }) {
                        settings.bowId = matched.id
                        settings.bowName = matched.name
                        settings.bowDivision = matched.division
                    } else if let defBow = bows.first(where: { $0.isDefault }) ?? bows.first {
                        settings.bowId = defBow.id
                        settings.bowName = defBow.name
                        settings.bowDivision = defBow.division
                    }
                }
                
                // Parse Arrows List
                if let rawArrows = data["arrowsList"] as? [[String: Any]] {
                    var arrows: [SyncedArrowInfo] = []
                    for dict in rawArrows {
                        guard let idStr = dict["id"] as? String, let id = UUID(uuidString: idStr) else { continue }
                        let name = dict["name"] as? String ?? ""
                        let spine = dict["spine"] as? Int
                        let diam = dict["diameterMm"] as? Double ?? 5.5
                        let isDef = dict["isDefault"] as? Bool ?? false
                        arrows.append(SyncedArrowInfo(id: id, name: name, spine: spine, diameterMm: diam, isDefault: isDef))
                    }
                    settings.availableArrowSets = arrows
                    if let matched = arrows.first(where: { settings.arrowSetId != nil && $0.id == settings.arrowSetId })
                        ?? arrows.first(where: { $0.name == settings.arrowSetName }) {
                        settings.arrowSetId = matched.id
                        settings.arrowSetName = matched.name
                        settings.arrowDiameterMm = matched.diameterMm
                    } else if let defArrow = arrows.first(where: { $0.isDefault }) ?? arrows.first {
                        settings.arrowSetId = defArrow.id
                        settings.arrowSetName = defArrow.name
                        settings.arrowDiameterMm = defArrow.diameterMm
                    }
                }
                
                // Parse Locations List
                if let rawLocs = data["locationsList"] as? [[String: Any]] {
                    var locations: [SyncedLocationInfo] = []
                    for dict in rawLocs {
                        guard let idStr = dict["id"] as? String, let id = UUID(uuidString: idStr) else { continue }
                        let name = dict["name"] as? String ?? ""
                        let isIndoor = dict["isIndoor"] as? Bool ?? true
                        let isFav = dict["isFavorite"] as? Bool ?? false
                        locations.append(SyncedLocationInfo(id: id, name: name, isIndoor: isIndoor, isFavorite: isFav))
                    }
                    settings.availableLocations = locations
                    if let matched = locations.first(where: { settings.locationId != nil && $0.id == settings.locationId })
                        ?? locations.first(where: { $0.name == settings.locationName }) {
                        settings.locationId = matched.id
                        settings.locationName = matched.name
                    } else if let defLoc = locations.first(where: { $0.isFavorite }) ?? locations.first {
                        settings.locationId = defLoc.id
                        settings.locationName = defLoc.name
                        settings.isIndoor = defLoc.isIndoor
                        settings.distanceMeters = defLoc.isIndoor ? 18.0 : 70.0
                        settings.targetFace = defLoc.isIndoor ? .wa40_triple_vertical : .wa122
                        settings.arrowsPerEnd = defLoc.isIndoor ? 3 : 6
                    }
                }
                
                // Parse Active Sessions List (including detailed hit coordinates)
                if let rawActive = data["activeSessions"] as? [[String: Any]] {
                    var activeList: [SyncedActiveSessionInfo] = []
                    for dict in rawActive {
                        guard let idStr = dict["id"] as? String, let id = UUID(uuidString: idStr) else { continue }
                        let title = dict["title"] as? String ?? ""
                        let dateTs = dict["date"] as? Double ?? Date().timeIntervalSince1970
                        let date = Date(timeIntervalSince1970: dateTs)
                        let bowId = (dict["bowId"] as? String).flatMap(UUID.init(uuidString:))
                        let bowName = dict["bowName"] as? String ?? ""
                        let arrowSetId = (dict["arrowSetId"] as? String).flatMap(UUID.init(uuidString:))
                        let arrowSetName = dict["arrowSetName"] as? String ?? ""
                        let locationId = (dict["locationId"] as? String).flatMap(UUID.init(uuidString:))
                        let locationName = dict["locationName"] as? String ?? ""
                        let divisionRaw = dict["division"] as? String ?? BowDivision.recurve.rawValue
                        let division = BowDivision(rawValue: divisionRaw) ?? .recurve
                        let isIndoor = dict["isIndoor"] as? Bool ?? true
                        let targetFaceRaw = dict["targetFace"] as? String ?? TargetFace.wa40_triple_vertical.rawValue
                        let targetFace = TargetFace(rawValue: targetFaceRaw) ?? .wa40_triple_vertical
                        let distanceMeters = dict["distanceMeters"] as? Double ?? 18.0
                        let arrowsPerEnd = dict["arrowsPerEnd"] as? Int ?? 3
                        let totalScore = dict["totalScore"] as? Int ?? 0
                        let totalArrows = dict["totalArrows"] as? Int ?? 0
                        let currentEndNumber = dict["currentEndNumber"] as? Int ?? 1
                        let currentEndHitsRaw = dict["currentEndHits"] as? [String] ?? []
                        let currentEndHits = currentEndHitsRaw.compactMap { ScoreValue(rawValue: $0) }
                        let completedEndsRaw = dict["completedEnds"] as? [[String]] ?? []
                        let completedEnds = completedEndsRaw.map { end in end.compactMap { ScoreValue(rawValue: $0) } }

                        var curDetailed: [ArrowHit] = []
                        if let curData = dict["currentEndDetailedHitsData"] as? Data,
                           let decoded = try? JSONDecoder().decode([ArrowHit].self, from: curData) {
                            curDetailed = decoded
                        }
                        var compDetailed: [[ArrowHit]] = []
                        if let compData = dict["completedDetailedEndsData"] as? Data,
                           let decoded = try? JSONDecoder().decode([[ArrowHit]].self, from: compData) {
                            compDetailed = decoded
                        }
                        
                        activeList.append(SyncedActiveSessionInfo(
                            id: id,
                            title: title,
                            date: date,
                            bowId: bowId,
                            bowName: bowName,
                            arrowSetId: arrowSetId,
                            arrowSetName: arrowSetName,
                            locationId: locationId,
                            locationName: locationName,
                            division: division,
                            isIndoor: isIndoor,
                            targetFace: targetFace,
                            distanceMeters: distanceMeters,
                            arrowsPerEnd: arrowsPerEnd,
                            totalScore: totalScore,
                            totalArrows: totalArrows,
                            currentEndNumber: currentEndNumber,
                            currentEndHits: currentEndHits,
                            completedEnds: completedEnds,
                            currentEndDetailedHits: curDetailed,
                            completedDetailedEnds: compDetailed
                        ))
                    }
                    settings.activeSessions = activeList
                    
                    if let state = self.activeWorkoutState, state.isWorkoutActive,
                       let matched = activeList.first(where: { $0.id == state.sessionId }) {
                        state.updateFromSynced(matched)
                    }
                }
                
                MotionShotDetector.shared.settings = settings
                MotionShotDetector.shared.saveSettings()
                
            } else if type == "delete_bow_calibration" {
                if let bowIdStr = data["bowId"] as? String, !bowIdStr.isEmpty {
                    settings.bowCalibrations.removeValue(forKey: bowIdStr)
                }
                if let bowName = data["bowName"] as? String, !bowName.isEmpty {
                    settings.bowCalibrations.removeValue(forKey: bowName)
                }
                MotionShotDetector.shared.settings = settings
                MotionShotDetector.shared.saveSettings()
            } else if type == "session_completed_from_phone" {
                let sessionIdStr = data["sessionId"] as? String ?? ""
                let sessionId = UUID(uuidString: sessionIdStr)
                
                if let state = self.activeWorkoutState, state.isWorkoutActive {
                    if sessionId == nil || state.sessionId == sessionId {
                        MotionShotDetector.shared.stopDetection()
                        WorkoutManager.shared.endWorkout(discardSession: true)
                        self.activeWorkoutState = nil
                        state.isWorkoutActive = false
                        state.reset()
                    }
                }
            }
        }
    }
}
