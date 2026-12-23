#if DEBUG
import SwiftUI
import SwiftData
import ArcheryCore

/// Генератор реалистичных демо-данных и маршрутизатор экранов для автоматической съемки App Store скриншотов в симуляторах iPhone и iPad
@MainActor
public enum MarketingDemoSeeder {

    public static var isMarketingDemoActive: Bool {
        ProcessInfo.processInfo.arguments.contains("--MarketingDemo")
    }

    public static var requestedRoute: String {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--ScreenshotRoute"), idx + 1 < args.count {
            return args[idx + 1]
        }
        return "diary"
    }

    public struct SeededEntities {
        public let active70mSession: TrainingSession
        public let completed720Session: TrainingSession
        public let primaryBow: BowEquipment
    }

    @discardableResult
    public static func seedIfNeeded(into context: ModelContext) -> SeededEntities {
        // Populate realistic Apple Health HRV / CNS Readiness & Weekly stats
        let hk = HealthKitService.shared
        hk.isAuthorized = true
        hk.latestHRVMs = 66.0
        hk.latestRestingHRBpm = 53.0
        hk.userBodyMassKg = 74.0
        hk.weeklyArcheryDurationSeconds = 4 * 3600 + 25 * 60
        hk.weeklyActiveCalories = 1340
        hk.averageHeartRate = 109
        hk.lastSyncedDate = Date()

        // 1. Locations
        let outdoorLoc = ArcheryLocation(
            name: L10n.tr("Олимпийский Лукодром 70м", "Olympic Archery Center 70m"),
            venueType: .outdoor,
            latitude: 55.7158,
            longitude: 37.5537,
            address: L10n.tr("Лужники, сектор А • 18–90м", "Olympic Park, Sector A • 18–90m"),
            notes: L10n.tr("Штиль 1.5 м/с, +21°C", "Light breeze 1.5 m/s, 21°C"),
            isFavorite: true
        )
        let indoorLoc = ArcheryLocation(
            name: L10n.tr("Крытый стрелковый манеж 18м", "National Indoor Archery Hall 18m"),
            venueType: .indoor,
            latitude: 55.7887,
            longitude: 37.5601,
            address: L10n.tr("Зал WA 18м / 25м (32 щита)", "WA 18m / 25m Hall (32 targets)"),
            isFavorite: true
        )
        context.insert(outdoorLoc)
        context.insert(indoorLoc)

        // 2. Bows with Full Tuning Passport & Ballistic Sight Marks
        let hoytBow = BowEquipment(
            name: "Hoyt Formula XD 68\"",
            division: .recurve,
            drawWeightLbs: 42.0,
            bowLengthInches: 68.0,
            riserModel: "Hoyt Formula XD 25\"",
            limbsModel: "Hoyt Axia Carbon 42#",
            sightModel: "Shibuya Ultima RC III",
            stabilizerModel: "RamRods Ultra V4 30\"",
            notes: L10n.tr("Боевой комплект WA 70м", "Competition 70m WA setup"),
            isDefault: true
        )
        hoytBow.braceHeightMm = 224.0
        hoytBow.upperTillerMm = 178.0
        hoytBow.lowerTillerMm = 174.0
        hoytBow.nockingPointMm = 3.5
        hoytBow.plungerTension = "Beiter 1.75 • #5.5"
        hoytBow.sightExtensionMm = 860.0
        hoytBow.sightClickMm = 0.20
        hoytBow.stringResetAtShotCount = 0
        hoytBow.stringMaxRecommendedShots = 5000
        context.insert(hoytBow)

        let anchorMarks: [(Double, Double, Double, String)] = [
            (18.0, 1.45, 0.0, L10n.tr("Зал WA 18м", "WA 18m Indoor")),
            (30.0, 2.38, 0.0, "FITA 30m"),
            (50.0, 4.72, -0.2, "FITA 50m"),
            (70.0, 7.64, -0.4, L10n.tr("Олимпийский раунд 70м", "Olympic 70m")),
            (90.0, 11.18, -0.6, "FITA 90m")
        ]
        for (dist, vert, wind, note) in anchorMarks {
            let sm = SightMark(
                distanceMeters: dist,
                verticalElevation: vert,
                horizontalWindage: wind,
                notes: note,
                bow: hoytBow
            )
            if hoytBow.sightMarks == nil { hoytBow.sightMarks = [] }
            hoytBow.sightMarks?.append(sm)
            context.insert(sm)
        }

        let mathewsBow = BowEquipment(
            name: "Mathews Title 38",
            division: .compound,
            drawWeightLbs: 58.0,
            bowLengthInches: 38.0,
            riserModel: "Mathews Title 38",
            limbsModel: "SwitchWeight 58#",
            sightModel: "Axcel Achieve XP 0.019\"",
            stabilizerModel: "Shrewd Onyx 33\"/15\"",
            isDefault: false
        )
        mathewsBow.braceHeightMm = 178.0
        mathewsBow.sightExtensionMm = 790.0
        mathewsBow.sightClickMm = 0.04
        context.insert(mathewsBow)

        // 3. Arrow Sets with FOC & Ballistic Physics
        let x10Arrows = ArrowSet(
            name: "Easton X10 450",
            shaftModel: "Easton X10 Carbon/Alu",
            spine: 450,
            lengthInches: 29.0,
            pointWeightGrains: 120.0,
            shaftWeightGpi: 8.1,
            rearComponentsGrains: 22.0,
            balancePointFromTipMm: 478.0,
            fletchingDescription: "Spider Vanes 1.8\" White",
            diameterMm: 5.2,
            quantity: 12,
            notes: L10n.tr("Нумерация #1..#12 проверена по спайну", "Numbered #1..#12 spine-matched"),
            isDefault: true
        )
        let indoorArrows = ArrowSet(
            name: "Easton RX7-23 420",
            shaftModel: "Easton SuperDrive / RX7",
            spine: 420,
            lengthInches: 29.5,
            pointWeightGrains: 140.0,
            shaftWeightGpi: 8.9,
            rearComponentsGrains: 24.0,
            balancePointFromTipMm: 492.0,
            fletchingDescription: "XS Wings 60mm",
            diameterMm: 9.1,
            quantity: 12,
            isDefault: false
        )
        context.insert(x10Arrows)
        context.insert(indoorArrows)

        // 4. Active Live Session (End 6 of 12 on WA 720 70m) — for Target & Loupe screenshot
        let activeSession = TrainingSession(
            date: Date().addingTimeInterval(-1920),
            title: L10n.tr("WA 720 • Квалификация 70м", "WA 720 • 70m Qualification"),
            notes: L10n.tr("Контрольная пристрелка перед Кубком", "Pre-tournament 70m qualification check"),
            division: .recurve,
            targetFace: .wa122,
            roundType: .wa720_70m,
            scoringRuleset: .waStandard,
            distanceMeters: 70.0,
            isIndoor: false,
            arrowsPerEnd: 6,
            weatherConditions: L10n.tr("☀️ +21°C • Штиль 1.5 м/с", "☀️ 21°C • Light breeze 1.5 m/s"),
            isCompleted: false,
            bow: hoytBow,
            arrowSet: x10Arrows,
            location: outdoorLoc
        )
        context.insert(activeSession)

        let prevCoords: [[(Double, Double, Int)]] = [
            [(0.02, -0.01, 1), (-0.05, 0.03, 2), (0.07, 0.02, 3), (-0.08, -0.06, 4), (0.11, 0.04, 5), (-0.13, 0.07, 6)],
            [(0.01, 0.02, 1), (0.04, -0.03, 2), (-0.06, 0.04, 3), (0.09, -0.05, 4), (-0.11, -0.03, 5), (0.15, 0.06, 6)],
            [(-0.02, 0.01, 1), (0.03, 0.03, 2), (-0.05, -0.04, 3), (0.08, 0.04, 4), (-0.09, 0.08, 5), (0.12, -0.07, 6)],
            [(0.03, -0.02, 1), (-0.04, 0.02, 2), (0.06, -0.03, 3), (-0.07, 0.05, 4), (0.09, 0.06, 5), (-0.14, -0.05, 6)],
            [(0.01, -0.01, 1), (-0.03, 0.02, 2), (0.04, 0.04, 3), (0.07, -0.04, 4), (-0.08, 0.05, 5), (0.11, 0.03, 6)]
        ]
        for (eIdx, coords) in prevCoords.enumerated() {
            let end = SessionEnd(endNumber: eIdx + 1, timestamp: Date().addingTimeInterval(Double(-1800 + eIdx * 300)), session: activeSession)
            if activeSession.ends == nil { activeSession.ends = [] }
            activeSession.ends?.append(end)
            context.insert(end)
            for (hIdx, (nx, ny, shaft)) in coords.enumerated() {
                addHit(to: end, session: activeSession, nx: nx, ny: ny, shaft: shaft, order: hIdx, context: context)
            }
        }
        // Current End #6 with 4 arrows placed (ready for 5th arrow under the 2.8x optical loupe!)
        let end6 = SessionEnd(endNumber: 6, timestamp: Date().addingTimeInterval(-90), session: activeSession)
        activeSession.ends?.append(end6)
        context.insert(end6)
        let currentEndCoords: [(Double, Double, Int)] = [
            (0.018, -0.014, 1),
            (-0.046, 0.028, 2),
            (0.062, 0.031, 3),
            (-0.118, -0.052, 4)
        ]
        for (hIdx, (nx, ny, shaft)) in currentEndCoords.enumerated() {
            addHit(to: end6, session: activeSession, nx: nx, ny: ny, shaft: shaft, order: hIdx, context: context)
        }

        // 5. Completed WA 720 Qualification (72 arrows, ~672/720 — Master of Sport + SCATT-lite + Rogue Shaft #7)
        let completed720 = TrainingSession(
            date: Date().addingTimeInterval(-86400),
            title: L10n.tr("Кубок Федерации • WA 720 (70м)", "National Cup • WA 720 (70m)"),
            notes: L10n.tr("Выполнен норматив МС. Отследить стрелу #7 (отрыв вправо-вверх).", "Master of Sport achieved. Check shaft #7 (consistent high-right flyer)."),
            division: .recurve,
            targetFace: .wa122,
            roundType: .wa720_70m,
            scoringRuleset: .waStandard,
            distanceMeters: 70.0,
            isIndoor: false,
            arrowsPerEnd: 6,
            weatherConditions: L10n.tr("⛅️ +19°C • Ветер 2.0 м/с", "⛅️ 19°C • Wind 2.0 m/s"),
            isCompleted: true,
            completedAt: Date().addingTimeInterval(-86400 + 6120),
            elapsedDurationSeconds: 6120,
            walkingDistanceMeters: 1680,
            bow: hoytBow,
            arrowSet: x10Arrows,
            location: outdoorLoc
        )
        completed720.hasHealthKitRecord = true
        context.insert(completed720)

        let baseOffsets: [(Double, Double)] = [
            (0.015, -0.012), (-0.032, 0.018), (0.045, -0.028),
            (-0.052, -0.036), (0.068, 0.041), (-0.075, 0.052)
        ]
        var shotNum = 1
        for endNum in 1...12 {
            let end = SessionEnd(endNumber: endNum, timestamp: Date().addingTimeInterval(-86400 + Double(endNum * 480)), session: completed720)
            if completed720.ends == nil { completed720.ends = [] }
            completed720.ends?.append(end)
            context.insert(end)

            for hIdx in 0..<6 {
                let shaft = ((endNum % 2 == 1) ? (hIdx + 1) : (hIdx + 7))
                let jitterX = Double((endNum * 7 + hIdx * 13) % 11 - 5) * 0.006
                let jitterY = Double((endNum * 5 + hIdx * 17) % 11 - 5) * 0.006
                // Shaft #7 intentionally flies +0.165 right, -0.135 high (rogue shaft detector!)
                let rogueDX = (shaft == 7) ? 0.155 : 0.012
                let rogueDY = (shaft == 7) ? -0.125 : -0.008
                let nx = baseOffsets[hIdx].0 + jitterX + rogueDX
                let ny = baseOffsets[hIdx].1 + jitterY + rogueDY
                let hitScore = addHit(to: end, session: completed720, nx: nx, ny: ny, shaft: shaft, order: hIdx, context: context)

                // Paired SCATT-lite 200 Hz Watch Biomechanics
                var tracePts: [AimTracePoint] = []
                for k in 0..<24 {
                    let t = Double(k) / 23.0
                    let damp = 1.0 - 0.55 * t
                    let yaw = sin(t * 7.2 + Double(hIdx)) * 11.5 * damp + (shaft == 7 ? 6.0 : 1.2)
                    let pitch = cos(t * 5.6 + Double(endNum)) * 9.2 * damp
                    tracePts.append(AimTracePoint(relativeTime: -1.2 + t * 1.2, yawMoa: yaw, pitchMoa: pitch))
                }
                let stab = (shaft == 7) ? 84.5 : min(98.5, 92.8 + Double((endNum + hIdx) % 6))
                let shotBio = ShotBiomechanics(
                    shotNumber: shotNum,
                    endNumber: endNum,
                    timestamp: end.timestamp.addingTimeInterval(Double(hIdx * 24)),
                    setupDuration: 1.4,
                    drawDuration: 1.8,
                    aimDuration: 2.3 + Double((hIdx % 3)) * 0.12,
                    followThroughDuration: 1.15,
                    stabilityScore: stab,
                    tremorVariance: 0.022,
                    releaseRecoilPeakG: 2.85,
                    heartRateBpm: 106 + Double((endNum + hIdx) % 8),
                    score: hitScore,
                    aimAngularRMSMoa: (shaft == 7) ? 18.4 : 10.8,
                    cantAngleDeg: 0.4,
                    preReleaseFlinchScore: (shaft == 7) ? 0.42 : 0.08,
                    techniqueTag: (shaft == 7) ? .lateralPluck : .cleanRelease,
                    posturalSwayRatio: 0.68,
                    aimTracePoints: tracePts,
                    heartRateDeltaBpm: -5.4
                )
                let ps = PersistedShotBiomechanics(from: shotBio, session: completed720)
                if completed720.biomechanicsShots == nil { completed720.biomechanicsShots = [] }
                completed720.biomechanicsShots?.append(ps)
                context.insert(ps)
                shotNum += 1
            }
        }

        // 6. Additional Completed Sessions for rich Diary & Analytics charts (WA 18m & Vegas 300)
        seedCompactCompletedSession(
            title: L10n.tr("WA 18м • Тройник (60 стрел)", "WA 18m • 3-Spot (60 Arrows)"),
            daysAgo: 3,
            division: .recurve,
            face: .wa40_triple_vertical,
            round: .wa18m_60arrows,
            ruleset: .waStandard,
            distance: 18.0,
            indoor: true,
            endsCount: 20,
            arrowsPerEnd: 3,
            spread: 0.085,
            bow: hoytBow,
            arrows: indoorArrows,
            location: indoorLoc,
            context: context
        )

        seedCompactCompletedSession(
            title: L10n.tr("Vegas 300 • Треугольник 18м", "Vegas 300 • Triangle 3-Spot"),
            daysAgo: 6,
            division: .compound,
            face: .wa40_triple_triangular,
            round: .vegas300,
            ruleset: .vegas300,
            distance: 18.0,
            indoor: true,
            endsCount: 10,
            arrowsPerEnd: 3,
            spread: 0.038,
            bow: mathewsBow,
            arrows: indoorArrows,
            location: indoorLoc,
            context: context
        )

        seedCompactCompletedSession(
            title: L10n.tr("WA 720 • Тренировка 70м", "WA 720 • 70m Practice"),
            daysAgo: 9,
            division: .recurve,
            face: .wa122,
            round: .wa720_70m,
            ruleset: .waStandard,
            distance: 70.0,
            indoor: false,
            endsCount: 12,
            arrowsPerEnd: 6,
            spread: 0.105,
            bow: hoytBow,
            arrows: x10Arrows,
            location: outdoorLoc,
            context: context
        )

        try? context.save()
        return SeededEntities(active70mSession: activeSession, completed720Session: completed720, primaryBow: hoytBow)
    }

    @discardableResult
    private static func addHit(
        to end: SessionEnd,
        session: TrainingSession,
        nx: Double,
        ny: Double,
        shaft: Int,
        order: Int,
        spotIndex: Int? = nil,
        context: ModelContext
    ) -> ScoreValue {
        let distMm = hypot(nx, ny) * session.targetFace.canvasOuterRingRadiusMillimeters
        let eval = ArcheryRulesEngine.evaluateHitDetailed(
            distanceFromCenterMm: distMm,
            targetFace: session.targetFace,
            division: session.division,
            isIndoor: session.isIndoor,
            arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.2,
            ruleset: session.scoringRuleset
        )
        let finalScore: ScoreValue = (session.isIndoor && session.scoringRuleset == .waStandard && eval.score == .x) ? .ten : eval.score
        let ph = PersistedArrowHit(
            scoreValue: finalScore,
            normalizedX: nx,
            normalizedY: ny,
            distanceToCenterMm: distMm,
            spotIndex: spotIndex,
            arrowNumber: shaft,
            isInnerTen: eval.isInnerTen,
            specialFlag: eval.isLineCutter ? .lineCutter : nil,
            orderIndex: order,
            end: end
        )
        if end.hits == nil { end.hits = [] }
        end.hits?.append(ph)
        context.insert(ph)
        return finalScore
    }

    private static func seedCompactCompletedSession(
        title: String,
        daysAgo: Int,
        division: BowDivision,
        face: TargetFace,
        round: RoundType,
        ruleset: ScoringRuleset,
        distance: Double,
        indoor: Bool,
        endsCount: Int,
        arrowsPerEnd: Int,
        spread: Double,
        bow: BowEquipment,
        arrows: ArrowSet,
        location: ArcheryLocation,
        context: ModelContext
    ) {
        let baseDate = Date().addingTimeInterval(-Double(daysAgo) * 86400)
        let s = TrainingSession(
            date: baseDate,
            title: title,
            division: division,
            targetFace: face,
            roundType: round,
            scoringRuleset: ruleset,
            distanceMeters: distance,
            isIndoor: indoor,
            arrowsPerEnd: arrowsPerEnd,
            isCompleted: true,
            completedAt: baseDate.addingTimeInterval(4200),
            elapsedDurationSeconds: 4200,
            walkingDistanceMeters: Double(endsCount) * distance * 2.0,
            bow: bow,
            arrowSet: arrows,
            location: location
        )
        s.hasHealthKitRecord = true
        context.insert(s)

        for eIdx in 1...endsCount {
            let end = SessionEnd(endNumber: eIdx, timestamp: baseDate.addingTimeInterval(Double(eIdx * 180)), session: s)
            if s.ends == nil { s.ends = [] }
            s.ends?.append(end)
            context.insert(end)
            for aIdx in 0..<arrowsPerEnd {
                let angle = Double(eIdx * 3 + aIdx * 5) * 1.15
                let r = spread * (0.28 + Double((eIdx + aIdx) % 5) * 0.16)
                let nx = cos(angle) * r
                let ny = sin(angle) * r
                let spot = face.isMultiSpot ? (aIdx % 3) : nil
                addHit(to: end, session: s, nx: nx, ny: ny, shaft: aIdx + 1, order: aIdx, spotIndex: spot, context: context)
            }
        }
    }
}

public struct MarketingScreenshotRootView: View {
    public let entities: MarketingDemoSeeder.SeededEntities
    private let route = MarketingDemoSeeder.requestedRoute

    public init(entities: MarketingDemoSeeder.SeededEntities) {
        self.entities = entities
    }

    public var body: some View {
        Group {
            switch route {
            case "target_loupe":
                NavigationStack {
                    SessionScoringView(session: entities.active70mSession)
                }
            case "session_summary":
                NavigationStack {
                    SessionScoringView(session: entities.completed720Session)
                }
            case "line_timer":
                WALineTimerSheet(
                    arrowsPerEnd: 6,
                    initialState: WALineTimerState(
                        preset: .qualification6Arrows240s,
                        phase: .shootingGreen,
                        remainingSeconds: 184,
                        isPaused: false,
                        shootingLineLabel: "AB"
                    )
                )
            case "match_play":
                MatchPlaySimulatorView()
            case "analytics":
                TabView(selection: .constant(1)) {
                    TrainingDiaryView()
                        .tabItem { Label(L10n.diary, systemImage: "book.pages.fill") }
                        .tag(0)
                    AnalyticsDashboardView()
                        .tabItem { Label(L10n.analytics, systemImage: "chart.xyaxis.line") }
                        .tag(1)
                    EquipmentListView()
                        .tabItem { Label(L10n.inventory, systemImage: "wrench.and.screwdriver.fill") }
                        .tag(2)
                    LocationsDashboardView()
                        .tabItem { Label(L10n.locations, systemImage: "mappin.and.ellipse") }
                        .tag(3)
                }
            case "equipment":
                TabView(selection: .constant(2)) {
                    TrainingDiaryView()
                        .tabItem { Label(L10n.diary, systemImage: "book.pages.fill") }
                        .tag(0)
                    AnalyticsDashboardView()
                        .tabItem { Label(L10n.analytics, systemImage: "chart.xyaxis.line") }
                        .tag(1)
                    EquipmentListView()
                        .tabItem { Label(L10n.inventory, systemImage: "wrench.and.screwdriver.fill") }
                        .tag(2)
                    LocationsDashboardView()
                        .tabItem { Label(L10n.locations, systemImage: "mappin.and.ellipse") }
                        .tag(3)
                }
            case "sight_tape":
                NavigationStack {
                    SightMarksCalculatorView(bow: entities.primaryBow)
                }
            case "locations":
                TabView(selection: .constant(3)) {
                    TrainingDiaryView()
                        .tabItem { Label(L10n.diary, systemImage: "book.pages.fill") }
                        .tag(0)
                    AnalyticsDashboardView()
                        .tabItem { Label(L10n.analytics, systemImage: "chart.xyaxis.line") }
                        .tag(1)
                    EquipmentListView()
                        .tabItem { Label(L10n.inventory, systemImage: "wrench.and.screwdriver.fill") }
                        .tag(2)
                    LocationsDashboardView()
                        .tabItem { Label(L10n.locations, systemImage: "mappin.and.ellipse") }
                        .tag(3)
                }
            default:
                ContentView()
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if UIDevice.current.userInterfaceIdiom == .pad {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
                    }
                }
            }
        }
    }
}
#endif
