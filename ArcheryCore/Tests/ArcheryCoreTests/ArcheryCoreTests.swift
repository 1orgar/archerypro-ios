import Testing
import Foundation
@testable import ArcheryCore

struct ArcheryCoreTests {

    // MARK: - 1. Scoring & Rules Tests
    @Test("World Archery 122cm Scoring Tests")
    func testScoringWA122() {
        let scoreX = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 10.0,
            targetFace: .wa122,
            division: .recurve,
            isIndoor: false
        )
        #expect(scoreX == .x)

        let score10 = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 50.0,
            targetFace: .wa122,
            division: .recurve,
            isIndoor: false
        )
        #expect(score10 == .ten)

        let score9 = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 100.0,
            targetFace: .wa122,
            division: .recurve,
            isIndoor: false
        )
        #expect(score9 == .nine)

        let scoreMiss = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 700.0,
            targetFace: .wa122,
            division: .recurve,
            isIndoor: false
        )
        #expect(scoreMiss == .miss)
    }

    @Test("Compound Indoor Inner 10 Rule on WA40 and WA60 (18m & 25m)")
    func testCompoundIndoorInner10Rule() {
        let innerX = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 5.0,
            targetFace: .wa40_triple_vertical,
            division: .compound,
            isIndoor: true
        )
        #expect(innerX == .ten)

        let outer10 = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 18.0,
            targetFace: .wa40_triple_vertical,
            division: .compound,
            isIndoor: true
        )
        #expect(outer10 == .nine)

        // WA 25m Indoor on WA60: inner 10 radius is 15mm, outer 10 radius is 30mm
        let outer10OnWA60 = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: 26.0,
            targetFace: .wa60,
            division: .compound,
            isIndoor: true
        )
        #expect(outer10OnWA60 == .nine)
    }

    @Test("WA Rule 14.2.2: Multiple arrows in same spot on 3-spot face")
    func testMultiSpotMultipleArrowsPenaltyRule() {
        let hit1InSpot0 = ArrowHit(score: .ten, spotIndex: 0)
        let hit2InSpot0 = ArrowHit(score: .nine, spotIndex: 0)
        let hitInSpot1 = ArrowHit(score: .ten, spotIndex: 1)

        let results = ArcheryRulesEngine.applyMultiSpotRule(
            hits: [hit1InSpot0, hit2InSpot0, hitInSpot1],
            targetFace: .wa40_triple_vertical
        )

        #expect(results.count == 3)
        let res1 = results.first(where: { $0.hit.id == hit1InSpot0.id })
        #expect(res1?.effectiveScore == .miss)
        #expect(res1?.isPenalized == true)

        let res2 = results.first(where: { $0.hit.id == hit2InSpot0.id })
        #expect(res2?.effectiveScore == .nine)
        #expect(res2?.isPenalized == false)

        let res3 = results.first(where: { $0.hit.id == hitInSpot1.id })
        #expect(res3?.effectiveScore == .ten)
        #expect(res3?.isPenalized == false)
    }

    // MARK: - 2. Qualification Ranking Tests
    @Test("Qualification Tie-Breaker Outdoor & Indoor + Equal Rank")
    func testQualificationTieBreakers() {
        let p1 = ArcherParticipant(bibNumber: "1", firstName: "Ivan", lastName: "Ivanov", division: .recurve, gender: .men)
        let p2 = ArcherParticipant(bibNumber: "2", firstName: "Petr", lastName: "Petrov", division: .recurve, gender: .men)
        let p3 = ArcherParticipant(bibNumber: "3", firstName: "Alex", lastName: "Sidorov", division: .recurve, gender: .men)
        let p4 = ArcherParticipant(bibNumber: "4", firstName: "Oleg", lastName: "Smirnov", division: .recurve, gender: .men)

        let r1 = ArcheryRulesEngine.QualificationResult(participant: p1, totalScore: 650, tensAndXCount: 20, xCount: 5)
        let r2 = ArcheryRulesEngine.QualificationResult(participant: p2, totalScore: 650, tensAndXCount: 25, xCount: 2)
        let r3 = ArcheryRulesEngine.QualificationResult(participant: p3, totalScore: 660, tensAndXCount: 15, xCount: 3)
        let r4 = ArcheryRulesEngine.QualificationResult(participant: p4, totalScore: 650, tensAndXCount: 20, xCount: 5)

        let ranked = ArcheryRulesEngine.rankQualification(results: [r1, r2, r3, r4])
        #expect(ranked[0].participant.id == p3.id)
        #expect(ranked[0].rank == 1)
        #expect(ranked[1].participant.id == p2.id)
        #expect(ranked[1].rank == 2)
        #expect(ranked[2].rank == 3)
        #expect(ranked[3].rank == 3) // Identical tie-breakers share rank 3

        // Indoor tie-breaker uses 9s
        let ind1 = ArcheryRulesEngine.QualificationResult(participant: p1, totalScore: 580, tensAndXCount: 40, xCount: 0, ninesCount: 18, isIndoor: true)
        let ind2 = ArcheryRulesEngine.QualificationResult(participant: p2, totalScore: 580, tensAndXCount: 40, xCount: 0, ninesCount: 20, isIndoor: true)
        let rankedIndoor = ArcheryRulesEngine.rankQualification(results: [ind1, ind2])
        #expect(rankedIndoor[0].participant.id == p2.id)
    }

    // MARK: - 3. Set System & Shoot-off Tests
    @Test("Set System Evaluation & Match Completion")
    func testSetSystemEvaluation() {
        let set1 = SetSystemEngine.evaluateSet(setNumber: 1, score1: 29, score2: 27)
        #expect(set1.setPoints1 == 2)
        #expect(set1.setPoints2 == 0)

        let set2 = SetSystemEngine.evaluateSet(setNumber: 2, score1: 28, score2: 28)
        #expect(set2.setPoints1 == 1)
        #expect(set2.setPoints2 == 1)

        let matchStatus = SetSystemEngine.isMatchFinishedSetSystem(
            totalSetPoints1: 6,
            totalSetPoints2: 2,
            targetPointsToWin: 6,
            setsPlayed: 4
        )
        #expect(matchStatus.isFinished == true)
        #expect(matchStatus.winnerIndex == 1)
        #expect(matchStatus.needsShootOff == false)
    }

    @Test("Shoot-off Resolution by Distance")
    func testShootOffResolutionByDistance() {
        let arrow1 = SetSystemEngine.ShootOffArrow(score: .ten, distanceToCenterMm: 8.5)
        let arrow2 = SetSystemEngine.ShootOffArrow(score: .ten, distanceToCenterMm: 14.2)

        let winner = SetSystemEngine.resolveShootOff(arrow1: arrow1, arrow2: arrow2)
        #expect(winner == 1)
    }

    // MARK: - 4. Olympic Bracket Generator Tests
    @Test("Olympic Bracket Generation with BYEs and Full Tree")
    func testBracketGenerationWithByes() {
        let archers = (1...12).map {
            ArcherParticipant(bibNumber: "\($0)", firstName: "Archer", lastName: "\($0)", division: .recurve, gender: .men)
        }

        let matches = BracketGenerator.generateBracket(rankedParticipants: archers, division: .recurve)
        #expect(matches.count == 8)
        let match1 = matches[0]
        #expect(match1.seed1 == 1)
        #expect(match1.seed2 == 16)
        #expect(match1.isBye == true)
        #expect(match1.winner?.id == archers[0].id)

        // Full tree for 16-bracket: 8 (1/8) + 4 (1/4) + 2 (1/2) + 1 (Bronze) + 1 (Gold) = 16 matches
        let fullTree = BracketGenerator.generateFullBracketTree(rankedParticipants: archers, division: .recurve)
        #expect(fullTree.count == 16)
        #expect(fullTree.contains(where: { $0.round == .bronzeFinal }))
        #expect(fullTree.contains(where: { $0.round == .goldFinal }))
    }

    // MARK: - 5. Ballistics Analytics Tests
    @Test("Ballistics Analytics Grouping, 3-Spot Normalization, WA80 6-Ring Scale & Sight Clicks")
    func testBallisticsGrouping() {
        let hits = [
            ArrowHit(score: .ten, normalizedX: 0.05, normalizedY: 0.05),
            ArrowHit(score: .ten, normalizedX: -0.05, normalizedY: -0.05),
            ArrowHit(score: .nine, normalizedX: 0.0, normalizedY: 0.0)
        ]

        let analysis = BallisticsAnalytics.analyzeGroup(hits: hits, targetFace: .wa122)
        #expect(analysis != nil)
        if let analysis {
            #expect(abs(analysis.centerOfImpactMm.x) < 0.001)
            #expect(abs(analysis.centerOfImpactMm.y) < 0.001)
            #expect(analysis.arrowCount == 3)
            #expect(analysis.groupRadiusMm > 0)
            #expect(analysis.r50Mm > 0)
            #expect(analysis.r95Mm > analysis.r50Mm)
        }

        // 3 dead-center hits on 3-spot vertical target must have 0.0mm spread!
        let tripleHits = [
            ArrowHit(score: .ten, normalizedX: 0.0, normalizedY: -0.65, spotIndex: 0),
            ArrowHit(score: .ten, normalizedX: 0.0, normalizedY: 0.0, spotIndex: 1),
            ArrowHit(score: .ten, normalizedX: 0.0, normalizedY: 0.65, spotIndex: 2)
        ]
        let tripleAnalysis = BallisticsAnalytics.analyzeGroup(hits: tripleHits, targetFace: .wa40_triple_vertical)
        #expect(tripleAnalysis != nil)
        if let tripleAnalysis {
            #expect(abs(tripleAnalysis.extremeSpreadMm) < 0.001)
            #expect(abs(tripleAnalysis.groupRadiusMm) < 0.001)
        }

        // WA80 6-ring outer canvas radius is 240mm (not 400mm!)
        let wa80Hits = [
            ArrowHit(score: .five, normalizedX: 1.0, normalizedY: 0.0),
            ArrowHit(score: .five, normalizedX: 0.5, normalizedY: 0.0)
        ]
        let wa80Analysis = BallisticsAnalytics.analyzeGroup(hits: wa80Hits, targetFace: .wa80_6ring)
        #expect(wa80Analysis != nil)
        if let wa80Analysis {
            #expect(abs(wa80Analysis.centerOfImpactMm.x - 180.0) < 0.001)
            let clicks = wa80Analysis.sightAdjustment(distanceMeters: 50.0)
            #expect(clicks.moveRight == true) // Follow the arrow: right group -> move sight right
            #expect(clicks.horizontalClicks > 0)
        }
    }

    // MARK: - 6. Bow Calibration & Time Series Tests
    @Test("Bow Calibration Envelope, Threshold Setter and Sync Stripping")
    func testBowCalibrationProfile() throws {
        let sample1 = TimeSeriesSample(relativeTime: 0.0, accelMagnitude: 1.0, gyroMagnitude: 0.2, minAccelG: 0.8, maxAccelG: 1.2)
        let sample2 = TimeSeriesSample(relativeTime: 0.3, accelMagnitude: 3.2, gyroMagnitude: 4.1, minAccelG: 2.8, maxAccelG: 3.6)
        let rawRec = ShotCalibrationRecording(
            shotNumber: 1,
            points: [CalibrationPoint(time: 0.3, accelMagnitude: 3.2, gyroMagnitude: 4.1)],
            selectedPeakTime: 0.3,
            peakAccelG: 3.2,
            gyroAtPeak: 4.1
        )
        
        var cal = BowCalibration(
            minRecoilG: 2.0,
            maxRecoilG: 4.0,
            avgRecoilG: 3.0,
            minGyroRadS: 2.0,
            maxGyroRadS: 5.0,
            avgGyroRadS: 3.5,
            tolerancePercent: 20.0,
            calibratedShotsCount: 3,
            lastCalibratedAt: Date(),
            timeSeriesCurve: [sample1, sample2],
            rawRecordings: [rawRec]
        )
        
        #expect(cal.hasTimeSeriesTemplate == true)
        #expect(cal.timeSeriesCurve.count == 2)
        #expect(abs(cal.effectiveMinG - 1.6) < 0.001)
        #expect(abs(cal.effectiveMaxG - 4.8) < 0.001)

        // Setting recoilThresholdG must update effectiveMinG consistently
        cal.recoilThresholdG = 2.4
        #expect(abs(cal.recoilThresholdG - 2.4) < 0.001)

        let stripped = cal.strippedForSync()
        #expect(stripped.rawRecordings.isEmpty)
        #expect(stripped.timeSeriesCurve.count == 2)
        
        let data = try JSONEncoder().encode(cal)
        let decoded = try JSONDecoder().decode(BowCalibration.self, from: data)
        #expect(decoded.calibratedShotsCount == 3)
        #expect(decoded.timeSeriesCurve.count == 2)
    }

    // MARK: - 7. Localization Tests
    @Test("Bilingual Localization Keys Exist")
    func testLocalizationKeys() {
        #expect(!L10n.workoutArchive.isEmpty)
        #expect(!L10n.moveToArchive.isEmpty)
        #expect(!L10n.restoreFromArchive.isEmpty)
        #expect(!L10n.cannotDeleteActiveEquipmentTitle.isEmpty)
        #expect(!L10n.cannotDeleteActiveEquipmentMsg.isEmpty)
        #expect(!L10n.cannotDeleteActiveLocationTitle.isEmpty)
        #expect(!L10n.cannotDeleteActiveLocationMsg.isEmpty)
        #expect(!L10n.selectRequiredItemsPrompt.isEmpty)
        #expect(!L10n.shareWorkout.isEmpty)
        #expect(!L10n.saveImage.isEmpty)
        #expect(!L10n.photoAccessDenied.isEmpty)
    }

    // MARK: - 8. FITA / WA Official Rounds, Vegas 300, WA Field & Line-Cutter Tests
    @Test("FITA 1440 Stages, WA 25m 60cm, Vegas 300, WA Field & Line-Cutter Evaluation")
    func testOfficialRoundsAndRulesets() {
        // FITA 1440 Men: 4 stages (90m, 70m, 50m, 30m), 24 ends = 144 arrows
        let fita = RoundType.wa1440_men
        #expect(fita.totalArrows == 144)
        #expect(fita.totalEnds == 24)
        #expect(fita.stage(forEndNumber: 1)?.distanceMeters == 90)
        #expect(fita.stage(forEndNumber: 6)?.targetFace == .wa122)
        #expect(fita.stage(forEndNumber: 7)?.distanceMeters == 70)
        #expect(fita.stage(forEndNumber: 13)?.distanceMeters == 50)
        #expect(fita.stage(forEndNumber: 13)?.targetFace == .wa80_6ring)
        #expect(fita.stage(forEndNumber: 24)?.distanceMeters == 30)

        // Indoor 25m uses 60cm face and is included in indoorFaces
        #expect(TargetFace.indoorFaces.contains(.wa60))
        #expect(TargetFace.indoorFaces.contains(.wa60_triple_vertical))
        let recCompound = TargetFace.recommendedSetup(for: .compound, isIndoor: false)
        #expect(recCompound.distance == 50.0)
        #expect(recCompound.face == .wa80_6ring)
        let recBarebow = TargetFace.recommendedSetup(for: .barebow, isIndoor: false)
        #expect(recBarebow.distance == 50.0)
        #expect(recBarebow.face == .wa122)

        // Vegas 300 scores outer gold (18mm on WA40) as 10 even for Compound, and inner 10mm as X
        let vegasOuter = ArcheryRulesEngine.evaluateHitDetailed(
            distanceFromCenterMm: 17.0,
            targetFace: .wa40_triple_triangular,
            division: .compound,
            isIndoor: true,
            arrowDiameterMm: 9.0,
            ruleset: .vegas300
        )
        #expect(vegasOuter.score == .ten)

        // Line-cutter detection: center at 21.5mm (> 20mm 10-ring), shaft diameter 5.5mm (radius 2.75mm -> edge at 18.75mm <= 20mm)
        let lineCutter = ArcheryRulesEngine.evaluateHitDetailed(
            distanceFromCenterMm: 21.5,
            targetFace: .wa40_single,
            division: .recurve,
            isIndoor: true,
            arrowDiameterMm: 5.5
        )
        #expect(lineCutter.score == .ten)
        #expect(lineCutter.isLineCutter == true)

        // WA Field face scores 6 for inner yellow, 5 for outer yellow, 4..1 for black
        let field6 = ArcheryRulesEngine.evaluateScore(distanceFromCenterMm: 15.0, targetFace: .waField, division: .barebow, isIndoor: false, ruleset: .waField)
        let field5 = ArcheryRulesEngine.evaluateScore(distanceFromCenterMm: 50.0, targetFace: .waField, division: .barebow, isIndoor: false, ruleset: .waField)
        let field4 = ArcheryRulesEngine.evaluateScore(distanceFromCenterMm: 100.0, targetFace: .waField, division: .barebow, isIndoor: false, ruleset: .waField)
        #expect(field6 == .six)
        #expect(field5 == .five)
        #expect(field4 == .four)
    }

    // MARK: - 9. Official WA Shooting Line Timer & EVSK Classification Tests
    @Test("WA Line Timer State Machine & EVSK Sports Classifications")
    func testWALineTimerAndClassifications() {
        var timer = WALineTimerState(preset: .matchAlternating20s)
        let startSig = timer.startCycle()
        #expect(startSig == .twoWhistlesStartPrep)
        #expect(timer.phase == .preparationRed)
        #expect(timer.remainingSeconds == 10)

        var shootSig: WAWhistleSignal? = nil
        for _ in 0..<10 {
            if let s = timer.tickOneSecond() { shootSig = s }
        }
        #expect(shootSig == .oneWhistleStartShoot)
        #expect(timer.phase == .shootingGreen)
        #expect(timer.remainingSeconds == 20)

        var yellowSig: WAWhistleSignal? = nil
        for _ in 0..<15 {
            if let s = timer.tickOneSecond() { yellowSig = s }
        }
        #expect(yellowSig == .yellowWarningAlert)
        #expect(timer.phase == .warningYellow)
        #expect(timer.remainingSeconds == 5)

        var stopSig: WAWhistleSignal? = nil
        for _ in 0..<5 {
            if let s = timer.tickOneSecond() { stopSig = s }
        }
        #expect(stopSig == .threeWhistlesStop)
        #expect(timer.phase == .stopRed)
        #expect(timer.remainingSeconds == 0)

        // EVSK Classification: Recurve Men WA 720 70m score 655 -> MS (Master of Sport) + WA Gold Star
        let eval = SportsClassificationEngine.evaluate(
            roundType: .wa720_70m,
            division: .recurve,
            gender: .men,
            totalScore: 655,
            arrowsShot: 72
        )
        #expect(eval?.achievedRank == .ms)
        #expect(eval?.nextRank == .msmk)
        #expect(eval?.waTargetAwardPin != nil)
    }

    // MARK: - 10. Physics Sight Ballistics, Arrow FOC/KE & Rogue Shaft Outlier Tests
    @Test("Parabolic Sight Ballistics, Arrow FOC/KE & Rogue Arrow #4 Detection")
    func testPhysicsBallisticsAndRogueShafts() {
        let marks = [
            SightBallisticsSolver.CalibrationMark(distanceMeters: 18.0, elevationMark: 2.10),
            SightBallisticsSolver.CalibrationMark(distanceMeters: 30.0, elevationMark: 3.15)
        ]
        let linearPred70 = 2.10 + ((3.15 - 2.10) / (30.0 - 18.0)) * (70.0 - 18.0) // 6.65
        let ballisticPred70 = SightBallisticsSolver.estimateMark(for: 70.0, marks: marks) ?? 0.0
        // Aerodynamic drag causes steeper drop at 70m than a naive straight line from 18m-30m
        #expect(ballisticPred70 > linearPred70)

        let tape = SightBallisticsSolver.generateSightTape(marks: marks)
        #expect(tape.count == 11)
        #expect(tape.first!.barebowCrawlMm > tape.last!.barebowCrawlMm)

        let arrowPassport = ArrowPhysicsCalculator.compute(
            lengthInches: 28.5,
            shaftGpi: 7.4,
            pointWeightGrains: 110.0,
            bowDrawWeightLbs: 40.0,
            division: .recurve
        )
        #expect(arrowPassport.totalWeightGrains > 340.0)
        #expect(arrowPassport.focPercent > 8.0 && arrowPassport.focPercent < 20.0)
        #expect(arrowPassport.kineticEnergyJoules > 28.0 && arrowPassport.kineticEnergyJoules < 50.0)

        let compoundPassport = ArrowPhysicsCalculator.compute(
            lengthInches: 28.0,
            shaftGpi: 8.2,
            pointWeightGrains: 120.0,
            bowDrawWeightLbs: 60.0,
            division: .compound
        )
        #expect(compoundPassport.kineticEnergyJoules > 65.0)

        // Rogue arrow #4 consistently grouping far low-left while #1, #2, #3 group tightly in center
        var numberedHits: [ArrowHit] = []
        for _ in 0..<4 {
            numberedHits.append(ArrowHit(score: .ten, normalizedX: 0.01, normalizedY: 0.01, arrowNumber: 1))
            numberedHits.append(ArrowHit(score: .ten, normalizedX: -0.01, normalizedY: 0.00, arrowNumber: 2))
            numberedHits.append(ArrowHit(score: .ten, normalizedX: 0.00, normalizedY: -0.01, arrowNumber: 3))
            numberedHits.append(ArrowHit(score: .seven, normalizedX: -0.36, normalizedY: 0.34, arrowNumber: 4))
        }
        let shaftStats = BallisticsAnalytics.analyzeShaftConsistency(hits: numberedHits, targetFace: .wa122)
        let rogue4 = shaftStats.first(where: { $0.arrowNumber == 4 })
        let clean1 = shaftStats.first(where: { $0.arrowNumber == 1 })
        #expect(rogue4?.isOutlierRogue == true)
        #expect(clean1?.isOutlierRogue == false)
    }

    // MARK: - 11. Biomechanics DSP (SCATT-lite Aim Trace, Flinch, Cant & Tremor Spectrum)
    @Test("Biomechanics DSP Aim Trace, Bow-Arm Drop Flinch & Clicker CV%")
    func testBiomechanicsDSP() {
        // Construct 90 samples at 60 Hz (1.5s) with calm hold followed by pre-release pitch drop in [-100ms..-30ms]
        var samples: [BiomechanicsDSP.IMUSample] = []
        for i in 0..<90 {
            let t = Double(i) / 60.0
            let isPreReleaseDrop = (t >= 1.38 && t <= 1.47)
            let gyroY = isPreReleaseDrop ? 1.85 : (0.04 * sin(2.0 * .pi * 1.5 * t))
            let gyroZ = 0.03 * cos(2.0 * .pi * 1.2 * t)
            samples.append(
                BiomechanicsDSP.IMUSample(
                    timestamp: t,
                    userAccX: 0.02, userAccY: 0.01, userAccZ: 0.01,
                    gravX: 0.12, gravY: 0.05, gravZ: -0.98,
                    gyroX: 0.02, gyroY: gyroY, gyroZ: gyroZ
                )
            )
        }
        #expect(BiomechanicsDSP.isBowArmRaised(gravX: 0.12, gravY: 0.05, gravZ: -0.98) == true)
        #expect(BiomechanicsDSP.isBowArmRaised(gravX: -0.95, gravY: 0.05, gravZ: -0.10) == false)

        let analysis = BiomechanicsDSP.analyzeAimWindow(samples: samples, aimDuration: 2.3)
        #expect(!analysis.aimTrace.isEmpty)
        #expect(analysis.aimTrace.count <= 24)
        #expect(analysis.preReleaseFlinchScore > 2.35)
        #expect(analysis.techniqueTag == .bowArmDrop)

        let shots = [
            ShotBiomechanics(shotNumber: 1, aimDuration: 2.4, stabilityScore: 91, heartRateBpm: 102, score: .ten, techniqueTag: .cleanRelease, heartRateDeltaBpm: -4),
            ShotBiomechanics(shotNumber: 2, aimDuration: 2.5, stabilityScore: 89, heartRateBpm: 105, score: .x, techniqueTag: .cleanRelease, heartRateDeltaBpm: -5),
            ShotBiomechanics(shotNumber: 3, aimDuration: 2.3, stabilityScore: 92, heartRateBpm: 100, score: .ten, techniqueTag: .cleanRelease, heartRateDeltaBpm: -3),
            ShotBiomechanics(shotNumber: 4, aimDuration: 2.6, stabilityScore: 68, heartRateBpm: 129, score: .eight, techniqueTag: .bowArmDrop, heartRateDeltaBpm: 4)
        ]
        let insights = BiomechanicsDSP.analyzeSessionInsights(shots: shots)
        #expect(insights != nil)
        #expect((insights?.aimConsistencyCVPercent ?? 100) < 10.0)
        #expect(insights?.optimalHeartRateRangeBpm != nil)
        #expect(insights?.cleanReleasePercent == 75.0)
    }
}
