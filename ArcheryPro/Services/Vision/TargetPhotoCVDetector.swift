import UIKit
import Vision
import SwiftUI
import ArcheryCore

/// Ассистент компьютерного зрения (Vision + цветовая сегментация колец WA) для быстрого переноса пробоин с фото мишени на векторный канвас
public enum TargetPhotoCVDetector {

    public struct DetectionResult: Sendable {
        public let suggestedHits: [ArrowHit]
        public let targetConfidence: Double
    }

    /// Анализирует фотографию мишени, находит центр золотого яблока и темные центроиды пробоин / втулок стрел
    public static func detectArrowHits(
        in image: UIImage,
        targetFace: TargetFace,
        division: BowDivision,
        isIndoor: Bool,
        arrowDiameterMm: Double = 5.5,
        ruleset: ScoringRuleset = .waStandard,
        maxArrows: Int = 6
    ) async -> DetectionResult {
        guard let cgImage = image.cgImage else {
            return DetectionResult(suggestedHits: [], targetConfidence: 0.0)
        }

        // Downsample to 240x240 RGB grid for fast, deterministic, zero-ML-model-download CV analysis
        let gridSize = 240
        var pixels = [UInt8](repeating: 0, count: gridSize * gridSize * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: gridSize,
            height: gridSize,
            bitsPerComponent: 8,
            bytesPerRow: gridSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return DetectionResult(suggestedHits: [], targetConfidence: 0.0)
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: gridSize, height: gridSize))

        // 1. Locate Yellow/Gold Bullseye centroid & Colored Target Outer Radius
        var goldSumX = 0.0, goldSumY = 0.0, goldWeight = 0.0
        var coloredPoints: [(x: Double, y: Double)] = []

        for y in 12..<(gridSize - 12) {
            for x in 12..<(gridSize - 12) {
                let offset = (y * gridSize + x) * 4
                let r = Double(pixels[offset]) / 255.0
                let g = Double(pixels[offset + 1]) / 255.0
                let b = Double(pixels[offset + 2]) / 255.0

                // WA Gold / Yellow: high R, high G, low B
                if r > 0.68 && g > 0.50 && b < 0.36 && (r - b) > 0.35 {
                    let w = (r + g) - b
                    goldSumX += Double(x) * w
                    goldSumY += Double(y) * w
                    goldWeight += w
                    coloredPoints.append((Double(x), Double(y)))
                } else if (r > 0.65 && g < 0.32 && b < 0.35) || (b > 0.58 && r < 0.32 && g > 0.35) {
                    // WA Red or WA Blue rings
                    coloredPoints.append((Double(x), Double(y)))
                }
            }
        }

        let centerX = goldWeight > 15 ? (goldSumX / goldWeight) : Double(gridSize) * 0.5
        let centerY = goldWeight > 15 ? (goldSumY / goldWeight) : Double(gridSize) * 0.5

        // Estimate outer target radius from 96th percentile of colored ring pixels
        let estRadius: Double = {
            guard coloredPoints.count > 60 else { return Double(gridSize) * 0.42 }
            let dists = coloredPoints.map { hypot($0.x - centerX, $0.y - centerY) }.sorted()
            let p95 = dists[min(dists.count - 1, Int(Double(dists.count) * 0.95))]
            // Adjust for 10-zone white/black outer rings when gold/red/blue ends at 0.6 of full radius
            let colorFraction: Double = (targetFace == .wa122 || targetFace == .wa80_10ring || targetFace == .wa60 || targetFace == .wa40_single) ? 0.62 : 0.96
            return max(45.0, min(Double(gridSize) * 0.48, p95 / colorFraction))
        }()

        // 2. Detect dark high-contrast local minima (arrow holes / carbon shaft entry points) inside gold/red/blue zones
        struct Candidate {
            var x: Double
            var y: Double
            var contrast: Double
        }
        var candidates: [Candidate] = []
        let searchR = estRadius * 0.92

        for y in stride(from: 16, to: gridSize - 16, by: 2) {
            for x in stride(from: 16, to: gridSize - 16, by: 2) {
                let dx = Double(x) - centerX
                let dy = Double(y) - centerY
                let dist = hypot(dx, dy)
                guard dist <= searchR else { continue }

                let idx = (y * gridSize + x) * 4
                let lumCenter = (0.299 * Double(pixels[idx]) + 0.587 * Double(pixels[idx + 1]) + 0.114 * Double(pixels[idx + 2])) / 255.0
                guard lumCenter < 0.24 else { continue }

                // Compare against 6px surround ring to reject black 3/4 scoring zone background
                var surroundSum = 0.0
                let ringOffsets = [(-6, 0), (6, 0), (0, -6), (0, 6), (-5, -5), (5, 5), (-5, 5), (5, -5)]
                for (ox, oy) in ringOffsets {
                    let sIdx = ((y + oy) * gridSize + (x + ox)) * 4
                    surroundSum += (0.299 * Double(pixels[sIdx]) + 0.587 * Double(pixels[sIdx + 1]) + 0.114 * Double(pixels[sIdx + 2])) / 255.0
                }
                let surroundMean = surroundSum / Double(ringOffsets.count)
                let contrast = surroundMean - lumCenter
                if contrast > 0.26 {
                    candidates.append(Candidate(x: Double(x), y: Double(y), contrast: contrast))
                }
            }
        }

        // Non-maximum suppression (minimum 9px separation between distinct arrow shafts)
        let sortedCandidates = candidates.sorted { $0.contrast > $1.contrast }
        var kept: [Candidate] = []
        for cand in sortedCandidates {
            if kept.count >= maxArrows { break }
            let tooClose = kept.contains { hypot($0.x - cand.x, $0.y - cand.y) < 9.5 }
            if !tooClose {
                kept.append(cand)
            }
        }

        let hits: [ArrowHit] = kept.map { pt in
            let normX = max(-0.98, min(0.98, (pt.x - centerX) / estRadius))
            let normY = max(-0.98, min(0.98, (pt.y - centerY) / estRadius))
            let distMm = hypot(normX, normY) * targetFace.canvasOuterRingRadiusMillimeters
            let eval = ArcheryRulesEngine.evaluateHitDetailed(
                distanceFromCenterMm: distMm,
                targetFace: targetFace,
                division: division,
                isIndoor: isIndoor,
                arrowDiameterMm: arrowDiameterMm,
                ruleset: ruleset
            )
            return ArrowHit(
                score: eval.score,
                normalizedX: normX,
                normalizedY: normY,
                distanceToCenterMm: distMm,
                spotIndex: targetFace.isMultiSpot ? 0 : nil,
                isInnerTen: eval.isInnerTen,
                isLineCutter: eval.isLineCutter
            )
        }

        let conf = goldWeight > 25 ? min(0.95, 0.55 + Double(hits.count) * 0.08) : 0.35
        return DetectionResult(suggestedHits: hits, targetConfidence: conf)
    }
}

/// Интерактивный лист подтверждения и ручной доводки распознанных по фотографии пробоин
public struct TargetPhotoCVReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let photo: UIImage
    public let session: TrainingSession
    public let onConfirmHits: ([ArrowHit]) -> Void

    @State private var detectedHits: [ArrowHit] = []
    @State private var selectedHitId: UUID? = nil
    @State private var isProcessing = true
    @State private var confidence: Double = 0.0

    public init(photo: UIImage, session: TrainingSession, onConfirmHits: @escaping ([ArrowHit]) -> Void) {
        self.photo = photo
        self.session = session
        self.onConfirmHits = onConfirmHits
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(uiImage: photo)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 68, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(isProcessing
                             ? L10n.tr("Анализ колец и древков...", "Detecting rings & shafts...")
                             : L10n.tr("Найдено пробоин: \(detectedHits.count)", "Detected arrows: \(detectedHits.count)"))
                            .font(.subheadline.bold())
                        Text(L10n.tr("Вы можете перетащить любую стрелу пальцем или добавить недостающие касанием мишени.", "Drag any detected arrow to fine-tune or tap the target to add missing arrows."))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal)

                TargetCanvasView(
                    targetFace: session.targetFace,
                    division: session.division,
                    isIndoor: session.isIndoor,
                    arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.5,
                    ruleset: session.scoringRuleset,
                    hits: detectedHits,
                    selectedHitId: selectedHitId,
                    showAnalysis: true,
                    onHitAdded: { newHit in
                        if detectedHits.count < session.arrowsPerEnd {
                            detectedHits.append(newHit)
                        }
                    },
                    onHitSelected: { hit in
                        selectedHitId = hit.id
                    },
                    onHitMoved: { updated in
                        if let idx = detectedHits.firstIndex(where: { $0.id == updated.id }) {
                            detectedHits[idx] = updated
                        }
                    }
                )
                .padding(.horizontal, 12)

                HStack(spacing: 12) {
                    Button(role: .destructive) {
                        if let sel = selectedHitId {
                            detectedHits.removeAll { $0.id == sel }
                            selectedHitId = nil
                        } else if !detectedHits.isEmpty {
                            detectedHits.removeLast()
                        }
                    } label: {
                        Label(L10n.tr("Удалить стрелу", "Remove Arrow"), systemImage: "trash")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.bordered)
                    .disabled(detectedHits.isEmpty)

                    Spacer()

                    Button {
                        onConfirmHits(detectedHits)
                        dismiss()
                    } label: {
                        Label(L10n.tr("Записать серию (\(detectedHits.count))", "Import End (\(detectedHits.count))"), systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(detectedHits.isEmpty)
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .navigationTitle(L10n.detectArrowsFromPhoto)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancel) { dismiss() }
                }
            }
            .task {
                let res = await TargetPhotoCVDetector.detectArrowHits(
                    in: photo,
                    targetFace: session.targetFace,
                    division: session.division,
                    isIndoor: session.isIndoor,
                    arrowDiameterMm: session.arrowSet?.diameterMm ?? 5.5,
                    ruleset: session.scoringRuleset,
                    maxArrows: session.arrowsPerEnd
                )
                detectedHits = res.suggestedHits
                confidence = res.targetConfidence
                isProcessing = false
            }
        }
    }
}
