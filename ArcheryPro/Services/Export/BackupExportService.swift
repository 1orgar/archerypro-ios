import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit
import ArcheryCore

// MARK: - Portable Offline JSON Backup Document (.json / .archerybackup)
public struct ArcheryBackupFileDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }

    public var data: Data

    public init(data: Data = Data()) {
        self.data = data
    }

    public init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

public enum BackupExportService {

    // MARK: - DTO Schema for 100% Lossless Offline Backup & Restore
    public struct BackupArchiveDTO: Codable {
        public var schemaVersion: Int = 2
        public var exportedAt: Date = Date()
        public var locations: [LocationDTO]
        public var arrowSets: [ArrowSetDTO]
        public var bows: [BowDTO]
        public var sessions: [SessionDTO]
    }

    public struct LocationDTO: Codable {
        public var id: UUID
        public var name: String
        public var address: String?
        public var venueTypeRaw: String
        public var latitude: Double
        public var longitude: Double
        public var notes: String?
        public var isFavorite: Bool
    }

    public struct ArrowSetDTO: Codable {
        public var id: UUID
        public var name: String
        public var shaftModel: String?
        public var spine: Int?
        public var lengthInches: Double?
        public var pointWeightGrains: Double?
        public var shaftWeightGpi: Double?
        public var rearComponentsGrains: Double?
        public var balancePointFromTipMm: Double?
        public var fletchingDescription: String?
        public var diameterMm: Double
        public var quantity: Int
        public var notes: String
        public var isDefault: Bool
    }

    public struct SightMarkDTO: Codable {
        public var id: UUID
        public var distanceMeters: Double
        public var verticalElevation: Double
        public var horizontalWindage: Double
        public var notes: String?
        public var dateRecorded: Date
    }

    public struct BowDTO: Codable {
        public var id: UUID
        public var name: String
        public var divisionRaw: String
        public var drawWeightLbs: Double
        public var bowLengthInches: Double?
        public var riserModel: String?
        public var limbsModel: String?
        public var sightModel: String?
        public var stabilizerModel: String?
        public var notes: String
        public var isDefault: Bool
        public var calibrationJson: String?
        public var recoilThresholdG: Double
        public var calibrationTolerancePercent: Double
        public var braceHeightMm: Double?
        public var upperTillerMm: Double?
        public var lowerTillerMm: Double?
        public var nockingPointMm: Double?
        public var plungerTension: String?
        public var sightExtensionMm: Double?
        public var sightClickMm: Double?
        public var stringResetAtShotCount: Int?
        public var stringMaxRecommendedShots: Int?
        public var sightMarks: [SightMarkDTO]
    }

    public struct EndDTO: Codable {
        public var id: UUID
        public var endNumber: Int
        public var timestamp: Date
        public var hits: [ArrowHit]
    }

    public struct SessionDTO: Codable {
        public var id: UUID
        public var date: Date
        public var title: String
        public var notes: String
        public var divisionRaw: String
        public var targetFaceRaw: String
        public var roundTypeRaw: String?
        public var scoringRulesetRaw: String?
        public var trackInnerXInIndoor: Bool?
        public var distanceMeters: Double
        public var isIndoor: Bool
        public var arrowsPerEnd: Int
        public var weatherConditions: String?
        public var isCompleted: Bool
        public var completedAt: Date?
        public var isArchived: Bool
        public var elapsedDurationSeconds: Double?
        public var walkingDistanceMeters: Double?
        public var bowId: UUID?
        public var arrowSetId: UUID?
        public var locationId: UUID?
        public var bowNameSnapshot: String?
        public var arrowSetNameSnapshot: String?
        public var locationNameSnapshot: String?
        public var ends: [EndDTO]
        public var biomechanicsShots: [ShotBiomechanics]
    }

    // MARK: - 1. Export Full SwiftData Store to JSON Data
    @MainActor
    public static func exportBackupData(from context: ModelContext) throws -> Data {
        let locs = (try? context.fetch(FetchDescriptor<ArcheryLocation>())) ?? []
        let arrows = (try? context.fetch(FetchDescriptor<ArrowSet>())) ?? []
        let bows = (try? context.fetch(FetchDescriptor<BowEquipment>())) ?? []
        let sessions = (try? context.fetch(FetchDescriptor<TrainingSession>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []

        let locDTOs = locs.map {
            LocationDTO(
                id: $0.id, name: $0.name, address: $0.address,
                venueTypeRaw: $0.venueTypeRaw, latitude: $0.latitude,
                longitude: $0.longitude, notes: $0.notes, isFavorite: $0.isFavorite
            )
        }

        let arrowDTOs = arrows.map {
            ArrowSetDTO(
                id: $0.id, name: $0.name, shaftModel: $0.shaftModel,
                spine: $0.spine, lengthInches: $0.lengthInches,
                pointWeightGrains: $0.pointWeightGrains, shaftWeightGpi: $0.shaftWeightGpi,
                rearComponentsGrains: $0.rearComponentsGrains, balancePointFromTipMm: $0.balancePointFromTipMm,
                fletchingDescription: $0.fletchingDescription, diameterMm: $0.diameterMm,
                quantity: $0.quantity, notes: $0.notes, isDefault: $0.isDefault
            )
        }

        let bowDTOs = bows.map { b in
            let marks = b.sightMarksList.map {
                SightMarkDTO(
                    id: $0.id, distanceMeters: $0.distanceMeters,
                    verticalElevation: $0.verticalElevation, horizontalWindage: $0.horizontalWindage,
                    notes: $0.notes, dateRecorded: $0.dateRecorded
                )
            }
            return BowDTO(
                id: b.id, name: b.name, divisionRaw: b.divisionRaw,
                drawWeightLbs: b.drawWeightLbs, bowLengthInches: b.bowLengthInches,
                riserModel: b.riserModel, limbsModel: b.limbsModel,
                sightModel: b.sightModel, stabilizerModel: b.stabilizerModel,
                notes: b.notes, isDefault: b.isDefault, calibrationJson: b.calibrationJson,
                recoilThresholdG: b.recoilThresholdG, calibrationTolerancePercent: b.calibrationTolerancePercent,
                braceHeightMm: b.braceHeightMm, upperTillerMm: b.upperTillerMm,
                lowerTillerMm: b.lowerTillerMm, nockingPointMm: b.nockingPointMm,
                plungerTension: b.plungerTension, sightExtensionMm: b.sightExtensionMm,
                sightClickMm: b.sightClickMm, stringResetAtShotCount: b.stringResetAtShotCount,
                stringMaxRecommendedShots: b.stringMaxRecommendedShots, sightMarks: marks
            )
        }

        let sessionDTOs = sessions.map { s in
            let endDTOs = s.endsList.sorted { $0.endNumber < $1.endNumber }.map { e in
                EndDTO(
                    id: e.id, endNumber: e.endNumber, timestamp: e.timestamp,
                    hits: e.hitsList.sorted { $0.orderIndex < $1.orderIndex }.map { $0.toDomainHit() }
                )
            }
            return SessionDTO(
                id: s.id, date: s.date, title: s.title, notes: s.notes,
                divisionRaw: s.divisionRaw, targetFaceRaw: s.targetFaceRaw,
                roundTypeRaw: s.roundTypeRaw, scoringRulesetRaw: s.scoringRulesetRaw,
                trackInnerXInIndoor: s.trackInnerXInIndoor, distanceMeters: s.distanceMeters,
                isIndoor: s.isIndoor, arrowsPerEnd: s.arrowsPerEnd,
                weatherConditions: s.weatherConditions, isCompleted: s.isSessionCompleted,
                completedAt: s.completedAt, isArchived: s.isSessionArchived,
                elapsedDurationSeconds: s.elapsedDurationSeconds, walkingDistanceMeters: s.walkingDistanceMeters,
                bowId: s.bow?.id, arrowSetId: s.arrowSet?.id, locationId: s.location?.id,
                bowNameSnapshot: s.bowNameSnapshot, arrowSetNameSnapshot: s.arrowSetNameSnapshot,
                locationNameSnapshot: s.locationNameSnapshot,
                ends: endDTOs, biomechanicsShots: s.biomechanicsShotsList.map { $0.toDomain() }
            )
        }

        let archive = BackupArchiveDTO(
            locations: locDTOs,
            arrowSets: arrowDTOs,
            bows: bowDTOs,
            sessions: sessionDTOs
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(archive)
    }

    // MARK: - 2. Restore / Merge Backup Data into SwiftData (Idempotent by UUID)
    @MainActor
    @discardableResult
    public static func importBackupData(_ data: Data, into context: ModelContext) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(BackupArchiveDTO.self, from: data)

        var locMap: [UUID: ArcheryLocation] = Dictionary(uniqueKeysWithValues: ((try? context.fetch(FetchDescriptor<ArcheryLocation>())) ?? []).map { ($0.id, $0) })
        var arrowMap: [UUID: ArrowSet] = Dictionary(uniqueKeysWithValues: ((try? context.fetch(FetchDescriptor<ArrowSet>())) ?? []).map { ($0.id, $0) })
        var bowMap: [UUID: BowEquipment] = Dictionary(uniqueKeysWithValues: ((try? context.fetch(FetchDescriptor<BowEquipment>())) ?? []).map { ($0.id, $0) })
        let existingSessionIds = Set(((try? context.fetch(FetchDescriptor<TrainingSession>())) ?? []).map { $0.id })

        for l in archive.locations where locMap[l.id] == nil {
            let newLoc = ArcheryLocation(
                id: l.id,
                name: l.name,
                venueType: ArcheryVenueType(rawValue: l.venueTypeRaw) ?? .indoor,
                latitude: l.latitude,
                longitude: l.longitude,
                address: l.address,
                notes: l.notes,
                isFavorite: l.isFavorite
            )
            context.insert(newLoc)
            locMap[l.id] = newLoc
        }

        for a in archive.arrowSets where arrowMap[a.id] == nil {
            let newArr = ArrowSet(
                id: a.id, name: a.name, shaftModel: a.shaftModel,
                spine: a.spine, lengthInches: a.lengthInches,
                pointWeightGrains: a.pointWeightGrains, shaftWeightGpi: a.shaftWeightGpi,
                rearComponentsGrains: a.rearComponentsGrains, balancePointFromTipMm: a.balancePointFromTipMm,
                fletchingDescription: a.fletchingDescription, diameterMm: a.diameterMm,
                quantity: a.quantity, notes: a.notes, isDefault: a.isDefault
            )
            context.insert(newArr)
            arrowMap[a.id] = newArr
        }

        for b in archive.bows where bowMap[b.id] == nil {
            let newBow = BowEquipment(
                id: b.id, name: b.name, division: BowDivision(rawValue: b.divisionRaw) ?? .recurve,
                drawWeightLbs: b.drawWeightLbs, bowLengthInches: b.bowLengthInches,
                riserModel: b.riserModel, limbsModel: b.limbsModel,
                sightModel: b.sightModel, stabilizerModel: b.stabilizerModel,
                notes: b.notes, isDefault: b.isDefault
            )
            newBow.calibrationJson = b.calibrationJson
            newBow.recoilThresholdG = b.recoilThresholdG
            newBow.calibrationTolerancePercent = b.calibrationTolerancePercent
            newBow.braceHeightMm = b.braceHeightMm
            newBow.upperTillerMm = b.upperTillerMm
            newBow.lowerTillerMm = b.lowerTillerMm
            newBow.nockingPointMm = b.nockingPointMm
            newBow.plungerTension = b.plungerTension
            newBow.sightExtensionMm = b.sightExtensionMm
            newBow.sightClickMm = b.sightClickMm
            newBow.stringResetAtShotCount = b.stringResetAtShotCount
            newBow.stringMaxRecommendedShots = b.stringMaxRecommendedShots
            context.insert(newBow)
            for m in b.sightMarks {
                let sm = SightMark(
                    id: m.id, distanceMeters: m.distanceMeters,
                    verticalElevation: m.verticalElevation, horizontalWindage: m.horizontalWindage,
                    notes: m.notes, dateRecorded: m.dateRecorded, bow: newBow
                )
                if newBow.sightMarks == nil { newBow.sightMarks = [] }
                newBow.sightMarks?.append(sm)
                context.insert(sm)
            }
            bowMap[b.id] = newBow
        }

        var importedSessions = 0
        for s in archive.sessions where !existingSessionIds.contains(s.id) {
            let session = TrainingSession(
                id: s.id, date: s.date, title: s.title, notes: s.notes,
                division: BowDivision(rawValue: s.divisionRaw) ?? .recurve,
                targetFace: TargetFace(rawValue: s.targetFaceRaw) ?? .wa122,
                roundType: s.roundTypeRaw.flatMap(RoundType.init(rawValue:)) ?? .customPractice,
                scoringRuleset: s.scoringRulesetRaw.flatMap(ScoringRuleset.init(rawValue:)) ?? .waStandard,
                trackInnerXInIndoor: s.trackInnerXInIndoor ?? true,
                distanceMeters: s.distanceMeters, isIndoor: s.isIndoor,
                arrowsPerEnd: s.arrowsPerEnd, weatherConditions: s.weatherConditions,
                isCompleted: s.isCompleted, completedAt: s.completedAt,
                elapsedDurationSeconds: s.elapsedDurationSeconds,
                walkingDistanceMeters: s.walkingDistanceMeters,
                bow: s.bowId.flatMap { bowMap[$0] },
                arrowSet: s.arrowSetId.flatMap { arrowMap[$0] },
                location: s.locationId.flatMap { locMap[$0] }
            )
            session.isSessionArchived = s.isArchived
            if session.bowNameSnapshot == nil { session.bowNameSnapshot = s.bowNameSnapshot }
            if session.arrowSetNameSnapshot == nil { session.arrowSetNameSnapshot = s.arrowSetNameSnapshot }
            if session.locationNameSnapshot == nil { session.locationNameSnapshot = s.locationNameSnapshot }
            context.insert(session)

            for e in s.ends {
                let newEnd = SessionEnd(id: e.id, endNumber: e.endNumber, timestamp: e.timestamp, session: session)
                if session.ends == nil { session.ends = [] }
                session.ends?.append(newEnd)
                context.insert(newEnd)
                for (idx, h) in e.hits.enumerated() {
                    let ph = PersistedArrowHit(
                        id: h.id, scoreValue: h.score,
                        normalizedX: h.normalizedX, normalizedY: h.normalizedY,
                        distanceToCenterMm: h.distanceToCenterMm, spotIndex: h.spotIndex,
                        arrowNumber: h.arrowNumber, isInnerTen: h.isInnerTen,
                        specialFlag: h.specialFlag, orderIndex: idx, end: newEnd
                    )
                    if newEnd.hits == nil { newEnd.hits = [] }
                    newEnd.hits?.append(ph)
                    context.insert(ph)
                }
            }

            for shot in s.biomechanicsShots {
                let ps = PersistedShotBiomechanics(from: shot, session: session)
                if session.biomechanicsShots == nil { session.biomechanicsShots = [] }
                session.biomechanicsShots?.append(ps)
                context.insert(ps)
            }
            importedSessions += 1
        }

        try context.save()
        return importedSessions
    }

    // MARK: - 3. CSV Scorecard Export
    public static func generateSessionCSV(session: TrainingSession) -> URL? {
        var lines: [String] = []
        lines.append("End,ArrowOrder,ShaftNumber,Score,Points,Inner10,DistanceToCenterMm,NormX,NormY")
        let ruleset = session.scoringRuleset
        for end in session.endsList.sorted(by: { $0.endNumber < $1.endNumber }) {
            for item in end.effectiveHits {
                let h = item.hit
                let shaft = h.arrowNumber.map(String.init) ?? ""
                let pts = ruleset.points(for: item.score)
                let dist = h.distanceToCenterMm.map { String(format: "%.1f", $0) } ?? ""
                let nx = h.normalizedX.map { String(format: "%.4f", $0) } ?? ""
                let ny = h.normalizedY.map { String(format: "%.4f", $0) } ?? ""
                let inner = (h.isInnerTen == true) ? "1" : "0"
                lines.append("\(end.endNumber),\(h.orderIndex + 1),\(shaft),\(item.score.displayString),\(pts),\(inner),\(dist),\(nx),\(ny)")
            }
        }
        let csv = lines.joined(separator: "\n")
        let safeName = session.title.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName)_Scorecard.csv")
        try? csv.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }

    // MARK: - 4. Official World Archery Printable A4 PDF Scorecard
    public static func generateOfficialWAPDFScorecard(session: TrainingSession) -> URL? {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 @ 72 DPI
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let pdfData = renderer.pdfData { ctx in
            ctx.beginPage()
            let cg = ctx.cgContext

            let titleFont = UIFont.systemFont(ofSize: 18, weight: .black)
            let subFont = UIFont.systemFont(ofSize: 10.5, weight: .semibold)
            let tableHeaderFont = UIFont.systemFont(ofSize: 9.5, weight: .bold)
            let cellFont = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
            let boldCellFont = UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)

            // Header Banner
            let headerRect = CGRect(x: 32, y: 28, width: 531, height: 64)
            cg.setFillColor(UIColor(red: 0.08, green: 0.11, blue: 0.18, alpha: 1.0).cgColor)
            UIBezierPath(roundedRect: headerRect, cornerRadius: 10).fill()

            let mainTitle = "ARCHERYPRO — WORLD ARCHERY OFFICIAL SCORECARD"
            mainTitle.draw(at: CGPoint(x: 46, y: 40), withAttributes: [
                .font: titleFont,
                .foregroundColor: UIColor(red: 1.0, green: 0.80, blue: 0.0, alpha: 1.0)
            ])

            let metaLine = "\(session.title)  •  \(session.roundType.displayName)  •  \(session.date.formatted(date: .abbreviated, time: .shortened))"
            metaLine.draw(at: CGPoint(x: 46, y: 66), withAttributes: [
                .font: subFont,
                .foregroundColor: UIColor.white
            ])

            // Metadata Info Row
            let bowTitle = session.bow?.name ?? session.bowNameSnapshot ?? "—"
            let arrTitle = session.arrowSet?.name ?? session.arrowSetNameSnapshot ?? "—"
            let locTitle = session.location?.name ?? session.locationNameSnapshot ?? "—"
            let infoStr = "\(L10n.division): \(session.division.displayName)   |   \(L10n.distance): \(Int(session.distanceMeters))m   |   \(L10n.targetFace): \(session.targetFace.displayName)\n\(L10n.bow): \(bowTitle)   |   \(L10n.arrows): \(arrTitle)   |   \(L10n.location): \(locTitle)"
            infoStr.draw(in: CGRect(x: 36, y: 102, width: 525, height: 34), withAttributes: [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
                .foregroundColor: UIColor.darkGray
            ])

            // Scorecard Table
            var y: CGFloat = 146
            let colX: [CGFloat] = [34, 72, 290, 355, 425, 480, 525]
            let headers = [
                L10n.tr("Серия", "End"),
                L10n.tr("Стрелы (по убыванию WA)", "Arrows (WA Descending)"),
                L10n.tr("Сумма", "End Sum"),
                L10n.tr("Итог", "Running"),
                "10+X",
                "X"
            ]

            cg.setFillColor(UIColor(white: 0.92, alpha: 1.0).cgColor)
            cg.fill(CGRect(x: 34, y: y, width: 527, height: 20))
            for i in 0..<headers.count {
                headers[i].draw(at: CGPoint(x: colX[i] + 6, y: y + 4), withAttributes: [
                    .font: tableHeaderFont,
                    .foregroundColor: UIColor.black
                ])
            }
            y += 20

            let sortedEnds = session.endsList.sorted { $0.endNumber < $1.endNumber }
            var runningTotal = 0
            var running10s = 0
            var runningXs = 0

            for end in sortedEnds {
                if y > 710 {
                    ctx.beginPage()
                    y = 40
                }
                let sortedScores = end.effectiveHits.map { $0.score }.sorted(by: >)
                let arrowsStr = sortedScores.map { $0.displayString }.joined(separator: "   ")
                let endPts = end.totalScore
                let end10 = end.tensCount
                let endX = end.xCount
                runningTotal += endPts
                running10s += end10
                runningXs += endX

                if end.endNumber % 2 == 0 {
                    cg.setFillColor(UIColor(white: 0.97, alpha: 1.0).cgColor)
                    cg.fill(CGRect(x: 34, y: y, width: 527, height: 18))
                }
                cg.setStrokeColor(UIColor(white: 0.85, alpha: 1.0).cgColor)
                cg.stroke(CGRect(x: 34, y: y, width: 527, height: 18))

                "\(end.endNumber)".draw(at: CGPoint(x: colX[0] + 8, y: y + 3), withAttributes: [.font: boldCellFont])
                arrowsStr.draw(at: CGPoint(x: colX[1] + 8, y: y + 3), withAttributes: [.font: cellFont])
                "\(endPts)".draw(at: CGPoint(x: colX[2] + 8, y: y + 3), withAttributes: [.font: boldCellFont])
                "\(runningTotal)".draw(at: CGPoint(x: colX[3] + 8, y: y + 3), withAttributes: [.font: boldCellFont])
                "\(end10)".draw(at: CGPoint(x: colX[4] + 8, y: y + 3), withAttributes: [.font: cellFont])
                "\(endX)".draw(at: CGPoint(x: colX[5] + 8, y: y + 3), withAttributes: [.font: cellFont])
                y += 18
            }

            // Grand Total Row
            y += 6
            cg.setFillColor(UIColor(red: 1.0, green: 0.95, blue: 0.78, alpha: 1.0).cgColor)
            cg.fill(CGRect(x: 34, y: y, width: 527, height: 24))
            let totalLine = String(
                format: "%@: %d / %d   •   %@: %.2f   •   10+X: %d   •   X / Inner-10: %d",
                L10n.total.uppercased(),
                session.totalScore,
                session.totalArrowsCount * session.maxPossibleScorePerArrow,
                L10n.average,
                session.averageArrowScore,
                running10s,
                max(runningXs, session.innerTenCount)
            )
            totalLine.draw(at: CGPoint(x: 44, y: y + 6), withAttributes: [.font: boldCellFont, .foregroundColor: UIColor.black])
            y += 34

            // Classification & Ballistics Summary
            if let cls = session.classificationEvaluation, cls.achievedRank != .unranked {
                let rankLine = L10n.tr("Выполнен норматив: ", "Classification Achieved: ") + cls.achievedRank.fullTitle + (cls.waTargetAwardPin.map { "  •  \($0)" } ?? "")
                rankLine.draw(at: CGPoint(x: 36, y: y), withAttributes: [.font: subFont, .foregroundColor: UIColor(red: 0.05, green: 0.45, blue: 0.2, alpha: 1.0)])
                y += 18
            }

            if let group = BallisticsAnalytics.analyzeGroup(hits: session.effectiveAllHits, targetFace: session.targetFace) {
                let balLine = String(format: "MPI: X %+.1f mm, Y %+.1f mm   |   R50: %.1f mm   |   R95: %.1f mm", group.centerOfImpactMm.x, group.centerOfImpactMm.y, group.r50Mm, group.r95Mm)
                balLine.draw(at: CGPoint(x: 36, y: y), withAttributes: [.font: cellFont, .foregroundColor: UIColor.darkGray])
                y += 24
            }

            // Official WA Archer & Target Judge Signature Boxes
            let sigY = max(y + 18, 765)
            cg.setStrokeColor(UIColor.gray.cgColor)
            cg.setLineWidth(0.8)
            cg.move(to: CGPoint(x: 36, y: sigY))
            cg.addLine(to: CGPoint(x: 250, y: sigY))
            cg.move(to: CGPoint(x: 320, y: sigY))
            cg.addLine(to: CGPoint(x: 555, y: sigY))
            cg.strokePath()

            L10n.tr("Подпись спортсмена (Archer Signature)", "Archer Signature").draw(at: CGPoint(x: 36, y: sigY + 4), withAttributes: [.font: UIFont.systemFont(ofSize: 8.5), .foregroundColor: UIColor.gray])
            L10n.tr("Подпись судьи / секретаря щита (Scorer / Judge)", "Scorer / Target Judge Signature").draw(at: CGPoint(x: 320, y: sigY + 4), withAttributes: [.font: UIFont.systemFont(ofSize: 8.5), .foregroundColor: UIColor.gray])
        }

        let safeName = session.title.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName)_WA_Scorecard.pdf")
        try? pdfData.write(to: url, options: .atomic)
        return url
    }
}
