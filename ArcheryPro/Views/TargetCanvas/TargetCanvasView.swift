import SwiftUI
import ArcheryCore

/// Режим визуализации пробоин на векторной мишени
public enum TargetVisualizationMode: String, CaseIterable, Identifiable {
    case standard = "standard"
    case heatmap = "heatmap"
    case fatigueDrift = "fatigue"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: return L10n.tr("Пробоины", "Arrows")
        case .heatmap: return L10n.tr("Тепловая карта", "Heatmap")
        case .fatigueDrift: return L10n.tr("Начало vs Конец", "Early vs Late")
        }
    }
}

public struct TargetCanvasView: View {
    public let targetFace: TargetFace
    public let division: BowDivision
    public let isIndoor: Bool
    public var arrowDiameterMm: Double
    public var ruleset: ScoringRuleset
    public var hits: [ArrowHit]
    public var selectedHitId: UUID?
    public var activeArrowNumber: Int?
    public var showAnalysis: Bool
    public var isInteractive: Bool
    public var allowPinchZoom: Bool
    public var highContrast: Bool
    public var visualizationMode: TargetVisualizationMode
    public var onHitAdded: ((ArrowHit) -> Void)?
    public var onHitSelected: ((ArrowHit) -> Void)?
    public var onHitMoved: ((ArrowHit) -> Void)?
    
    @State private var dragLocation: CGPoint?
    @State private var isDragging = false
    @State private var draggingExistingHitId: UUID? = nil
    @State private var currentMagnifierHit: ArrowHit?
    @State private var zoomScale: CGFloat = 1.0
    @State private var baseZoomScale: CGFloat = 1.0
    
    public init(
        targetFace: TargetFace = .wa122,
        division: BowDivision = .recurve,
        isIndoor: Bool = false,
        arrowDiameterMm: Double = 5.5,
        ruleset: ScoringRuleset = .waStandard,
        hits: [ArrowHit] = [],
        selectedHitId: UUID? = nil,
        activeArrowNumber: Int? = nil,
        showAnalysis: Bool = true,
        isInteractive: Bool = true,
        allowPinchZoom: Bool = false,
        highContrast: Bool = false,
        visualizationMode: TargetVisualizationMode = .standard,
        onHitAdded: ((ArrowHit) -> Void)? = nil,
        onHitSelected: ((ArrowHit) -> Void)? = nil,
        onHitMoved: ((ArrowHit) -> Void)? = nil
    ) {
        self.targetFace = targetFace
        self.division = division
        self.isIndoor = isIndoor
        self.arrowDiameterMm = arrowDiameterMm
        self.ruleset = ruleset
        self.hits = hits
        self.selectedHitId = selectedHitId
        self.activeArrowNumber = activeArrowNumber
        self.showAnalysis = showAnalysis
        self.isInteractive = isInteractive
        self.allowPinchZoom = allowPinchZoom
        self.highContrast = highContrast
        self.visualizationMode = visualizationMode
        self.onHitAdded = onHitAdded
        self.onHitSelected = onHitSelected
        self.onHitMoved = onHitMoved
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let radius = size / 2 * 0.95
            
            ZStack {
                // Target Backdrop
                Circle()
                    .fill(highContrast ? Color.black : TargetRingColors.targetBackdrop)
                    .frame(width: size, height: size)
                    .position(x: center.x, y: center.y)
                    .shadow(color: .black.opacity(highContrast ? 0.35 : 0.15), radius: 8, x: 0, y: 4)
                    .scaleEffect(zoomScale)
                
                if isInteractive && (onHitAdded != nil || onHitMoved != nil) {
                    canvasLayer(center: center, radius: radius, frameSize: geometry.size)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    handleDragChanged(value: value, center: center, radius: radius)
                                }
                                .onEnded { value in
                                    handleDragEnded(value: value, center: center, radius: radius)
                                }
                        )
                } else {
                    canvasLayer(center: center, radius: radius, frameSize: geometry.size)
                        .scaleEffect(zoomScale)
                        .gesture(
                            MagnifyGesture()
                                .onChanged { val in
                                    guard allowPinchZoom else { return }
                                    zoomScale = max(1.0, min(4.5, baseZoomScale * val.magnification))
                                }
                                .onEnded { _ in
                                    baseZoomScale = zoomScale
                                }
                        )
                        .onTapGesture(count: 2) {
                            if allowPinchZoom {
                                withAnimation(.spring(response: 0.3)) {
                                    zoomScale = zoomScale > 1.2 ? 1.0 : 2.4
                                    baseZoomScale = zoomScale
                                }
                            }
                        }
                }
                
                // Magnifier Loupe Overlay (during interactive placement or drag-repositioning)
                if isInteractive, let loc = dragLocation, isDragging, let hit = currentMagnifierHit {
                    TargetMagnifierOverlay(
                        targetFace: targetFace,
                        division: division,
                        isIndoor: isIndoor,
                        arrowDiameterMm: arrowDiameterMm,
                        existingHits: hits,
                        excludingHitId: draggingExistingHitId,
                        isLineCutter: hit.isLineCutter,
                        highContrast: highContrast,
                        touchLocation: loc,
                        score: hit.score,
                        distanceMm: hit.distanceToCenterMm ?? 0.0,
                        canvasCenter: center,
                        canvasSize: geometry.size,
                        radius: radius
                    )
                } else {
                    #if DEBUG
                    if isInteractive && radius > 40 && ProcessInfo.processInfo.arguments.contains("--DemoLoupeActive") {
                        let nx = 0.048
                        let ny = -0.036
                        let demoLoc = CGPoint(x: center.x + radius * CGFloat(nx), y: center.y + radius * CGFloat(ny))
                        let distMm = hypot(nx, ny) * targetFace.canvasOuterRingRadiusMillimeters
                        let eval = ArcheryRulesEngine.evaluateHitDetailed(
                            distanceFromCenterMm: distMm,
                            targetFace: targetFace,
                            division: division,
                            isIndoor: isIndoor,
                            arrowDiameterMm: arrowDiameterMm,
                            ruleset: ruleset
                        )
                        TargetMagnifierOverlay(
                            targetFace: targetFace,
                            division: division,
                            isIndoor: isIndoor,
                            arrowDiameterMm: arrowDiameterMm,
                            existingHits: hits,
                            excludingHitId: nil,
                            isLineCutter: eval.isLineCutter,
                            highContrast: highContrast,
                            touchLocation: demoLoc,
                            score: eval.score,
                            distanceMm: distMm,
                            canvasCenter: center,
                            canvasSize: geometry.size,
                            radius: radius
                        )
                    }
                    #endif
                }

                // Zoom Reset Pill when zoomed in read-only summary mode
                if allowPinchZoom && zoomScale > 1.05 {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                withAnimation(.spring(response: 0.25)) {
                                    zoomScale = 1.0
                                    baseZoomScale = 1.0
                                }
                            } label: {
                                Text(String(format: "%.1fx ↺", zoomScale))
                                    .font(.caption2.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.black.opacity(0.75))
                                    .clipShape(Capsule())
                            }
                            .padding(8)
                        }
                        Spacer()
                    }
                }
            }
            .clipped()
        }
        .aspectRatio(1.0, contentMode: .fit)
    }

    @ViewBuilder
    private func canvasLayer(center: CGPoint, radius: CGFloat, frameSize: CGSize) -> some View {
        Canvas { context, _ in
            drawTargetRings(context: &context, center: center, radius: radius)

            if visualizationMode == .heatmap {
                drawHeatmapOverlay(context: &context, center: center, radius: radius)
            }
            
            if showAnalysis && hits.count >= 2 {
                drawAnalysisOverlay(context: &context, center: center, radius: radius)
            }
            
            if visualizationMode != .heatmap {
                drawArrowHits(context: &context, center: center, radius: radius)
            }
        }
        .frame(width: frameSize.width, height: frameSize.height)
    }

    private var ringLineWidth: CGFloat { highContrast ? 1.45 : 0.75 }
    
    // MARK: - Drawing Target Rings
    private func drawTargetRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        switch targetFace {
        case .wa122, .wa80_10ring, .wa60, .wa40_single:
            drawStandard10ZoneRings(context: &context, center: center, radius: radius)
        case .wa80_6ring:
            draw6ZoneRings(context: &context, center: center, radius: radius)
        case .wa80_5ring:
            draw5ZoneRings(context: &context, center: center, radius: radius)
        case .wa40_triple_vertical, .wa60_triple_vertical:
            drawTripleVerticalRings(context: &context, center: center, radius: radius)
        case .wa40_triple_triangular:
            drawTripleTriangularRings(context: &context, center: center, radius: radius)
        case .waField:
            drawFieldRings(context: &context, center: center, radius: radius)
        }
    }
    
    private func drawStandard10ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, TargetRingColors.white),
            (0.9, TargetRingColors.white),
            (0.8, TargetRingColors.black),
            (0.7, TargetRingColors.black),
            (0.6, TargetRingColors.blue),
            (0.5, TargetRingColors.blue),
            (0.4, TargetRingColors.red),
            (0.3, TargetRingColors.red),
            (0.2, TargetRingColors.gold)
        ]
        
        if isIndoor && (targetFace == .wa40_single || targetFace == .wa60) && ruleset != .vegas300 {
            if division == .compound {
                ringFractions.append((0.05, TargetRingColors.goldInner))
            } else {
                ringFractions.append((0.1, TargetRingColors.gold))
            }
        } else {
            ringFractions.append((0.1, TargetRingColors.gold))
            ringFractions.append((0.05, TargetRingColors.goldInner))
        }
        
        for ring in ringFractions {
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: ringLineWidth)
        }
        drawCenterCross(context: &context, center: center)
    }
    
    private func draw6ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, TargetRingColors.blue),
            (5.0/6.0, TargetRingColors.blue),
            (4.0/6.0, TargetRingColors.red),
            (3.0/6.0, TargetRingColors.red),
            (2.0/6.0, TargetRingColors.gold),
            (1.0/6.0, TargetRingColors.gold),
            (0.5/6.0, TargetRingColors.goldInner)
        ]
        for ring in ringFractions {
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: ringLineWidth)
        }
        drawCenterCross(context: &context, center: center)
    }
    
    private func draw5ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, TargetRingColors.blue),
            (4.0/5.0, TargetRingColors.red),
            (3.0/5.0, TargetRingColors.red),
            (2.0/5.0, TargetRingColors.gold),
            (1.0/5.0, TargetRingColors.gold),
            (0.5/5.0, TargetRingColors.goldInner)
        ]
        for ring in ringFractions {
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: ringLineWidth)
        }
        drawCenterCross(context: &context, center: center)
    }
    
    private func drawTripleVerticalRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let spotRadius = radius * 0.31
        let offsets: [CGFloat] = [-radius * 0.65, 0, radius * 0.65]
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, TargetRingColors.blue),
            (4.0/5.0, TargetRingColors.red),
            (3.0/5.0, TargetRingColors.red),
            (2.0/5.0, TargetRingColors.gold)
        ]
        if isIndoor && ruleset != .vegas300 {
            if division == .compound {
                ringFractions.append((0.5/5.0, TargetRingColors.goldInner))
            } else {
                ringFractions.append((1.0/5.0, TargetRingColors.gold))
            }
        } else {
            ringFractions.append((1.0/5.0, TargetRingColors.gold))
            ringFractions.append((0.5/5.0, TargetRingColors.goldInner))
        }
        for yOffset in offsets {
            let spotCenter = CGPoint(x: center.x, y: center.y + yOffset)
            for ring in ringFractions {
                let r = spotRadius * ring.fraction
                let rect = CGRect(x: spotCenter.x - r, y: spotCenter.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ring.color))
                context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: ringLineWidth)
            }
            drawCenterCross(context: &context, center: spotCenter)
        }
    }
    
    private func drawTripleTriangularRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let spotRadius = radius * 0.34
        let spots: [CGPoint] = [
            CGPoint(x: center.x, y: center.y - radius * 0.46),
            CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.38),
            CGPoint(x: center.x + radius * 0.42, y: center.y + radius * 0.38)
        ]
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, TargetRingColors.blue),
            (4.0/5.0, TargetRingColors.red),
            (3.0/5.0, TargetRingColors.red),
            (2.0/5.0, TargetRingColors.gold)
        ]
        if isIndoor && ruleset != .vegas300 {
            if division == .compound {
                ringFractions.append((0.5/5.0, TargetRingColors.goldInner))
            } else {
                ringFractions.append((1.0/5.0, TargetRingColors.gold))
            }
        } else {
            ringFractions.append((1.0/5.0, TargetRingColors.gold))
            ringFractions.append((0.5/5.0, TargetRingColors.goldInner))
        }
        for spotCenter in spots {
            for ring in ringFractions {
                let r = spotRadius * ring.fraction
                let rect = CGRect(x: spotCenter.x - r, y: spotCenter.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ring.color))
                context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: ringLineWidth)
            }
            drawCenterCross(context: &context, center: spotCenter)
        }
    }

    private func drawFieldRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let charcoal = Color(red: 0.14, green: 0.15, blue: 0.17)
        let rings: [(fraction: CGFloat, fill: Color, stroke: Color)] = [
            (1.0, charcoal, .white.opacity(0.75)),
            (0.8, charcoal, .white.opacity(0.75)),
            (0.6, charcoal, .white.opacity(0.75)),
            (0.4, charcoal, .white.opacity(0.75)),
            (0.2, TargetRingColors.gold, .black),
            (0.1, TargetRingColors.goldInner, .black)
        ]
        for ring in rings {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.fill))
            context.stroke(Path(ellipseIn: rect), with: .color(ring.stroke), lineWidth: ringLineWidth)
        }
        drawCenterCross(context: &context, center: center)
    }

    private func drawCenterCross(context: inout GraphicsContext, center: CGPoint) {
        var crossPath = Path()
        crossPath.move(to: CGPoint(x: center.x - 4, y: center.y))
        crossPath.addLine(to: CGPoint(x: center.x + 4, y: center.y))
        crossPath.move(to: CGPoint(x: center.x, y: center.y - 4))
        crossPath.addLine(to: CGPoint(x: center.x, y: center.y + 4))
        context.stroke(crossPath, with: .color(.black.opacity(0.85)), lineWidth: 1.0)
    }

    // MARK: - KDE Density Heatmap Overlay
    private func drawHeatmapOverlay(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let outerMm = max(10.0, targetFace.canvasOuterRingRadiusMillimeters)
        let blobRadius = max(16.0, min(34.0, radius * CGFloat(35.0 / outerMm)))
        for hit in hits {
            guard let nx = hit.normalizedX, let ny = hit.normalizedY else { continue }
            let pos = CGPoint(x: center.x + CGFloat(nx) * radius, y: center.y + CGFloat(ny) * radius)
            let gradient = Gradient(colors: [
                Color(red: 1.0, green: 0.1, blue: 0.4).opacity(0.42),
                Color.orange.opacity(0.22),
                Color.cyan.opacity(0.0)
            ])
            let rect = CGRect(x: pos.x - blobRadius, y: pos.y - blobRadius, width: blobRadius * 2, height: blobRadius * 2)
            context.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(gradient, center: pos, startRadius: 1, endRadius: blobRadius)
            )
        }
    }
    
    // MARK: - Drawing Arrow Hits
    private func drawArrowHits(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let outerMm = max(10.0, targetFace.canvasOuterRingRadiusMillimeters)
        let physicalRadiusPx = CGFloat(arrowDiameterMm / 2.0 / outerMm) * radius
        // Scale down dot size smoothly when plotting 30+ arrows so grouping stays legible
        let baseDotRadius: CGFloat = hits.count > 18 ? max(4.2, min(6.2, physicalRadiusPx * 2.2)) : max(6.5, min(8.5, physicalRadiusPx * 2.5))
        let halfCount = max(1, hits.count / 2)

        for (index, hit) in hits.enumerated() {
            let effectiveHit = (draggingExistingHitId == hit.id && currentMagnifierHit != nil) ? currentMagnifierHit! : hit
            guard let normX = effectiveHit.normalizedX, let normY = effectiveHit.normalizedY else { continue }
            let hitPos = CGPoint(x: center.x + CGFloat(normX) * radius, y: center.y + CGFloat(normY) * radius)
            let isSelected = (hit.id == selectedHitId || hit.id == draggingExistingHitId)
            
            let shaftRadius: CGFloat = isSelected ? (baseDotRadius + 2.5) : baseDotRadius
            let shadowRect = CGRect(x: hitPos.x - shaftRadius + 1, y: hitPos.y - shaftRadius + 2, width: shaftRadius * 2, height: shaftRadius * 2)
            context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.35)))
            
            let hitRect = CGRect(x: hitPos.x - shaftRadius, y: hitPos.y - shaftRadius, width: shaftRadius * 2, height: shaftRadius * 2)
            let fillColor: Color = {
                if isSelected { return .orange }
                if visualizationMode == .fatigueDrift {
                    return index < halfCount ? Color.cyan : Color.purple
                }
                return Color(red: 0.14, green: 0.80, blue: 0.30)
            }()
            context.fill(Path(ellipseIn: hitRect), with: .color(fillColor))
            context.stroke(Path(ellipseIn: hitRect), with: .color(.white), lineWidth: isSelected ? 2.0 : 1.3)
            
            if hits.count <= 18 || isSelected {
                let labelStr = effectiveHit.arrowNumber.map { "#\($0)" } ?? "\(index + 1)"
                let text = Text(labelStr)
                    .font(.system(size: isSelected ? 9.5 : 8.0, weight: .bold))
                    .foregroundColor(.white)
                context.draw(text, at: hitPos, anchor: .center)
            }
        }
    }
    
    // MARK: - Drawing Analysis Overlay (CTP & Grouping)
    private func drawAnalysisOverlay(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        if targetFace.isMultiSpot {
            let spotConfigs: [(index: Int, center: CGPoint, spotRadius: CGFloat)]
            if targetFace == .wa40_triple_triangular {
                let spotRadius = radius * 0.34
                spotConfigs = [
                    (0, CGPoint(x: center.x, y: center.y - radius * 0.46), spotRadius),
                    (1, CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.38), spotRadius),
                    (2, CGPoint(x: center.x + radius * 0.42, y: center.y + radius * 0.38), spotRadius)
                ]
            } else {
                let spotRadius = radius * 0.31
                spotConfigs = [
                    (0, CGPoint(x: center.x, y: center.y - radius * 0.65), spotRadius),
                    (1, CGPoint(x: center.x, y: center.y), spotRadius),
                    (2, CGPoint(x: center.x, y: center.y + radius * 0.65), spotRadius)
                ]
            }
            
            for config in spotConfigs {
                let spotCenter = config.center
                let spotRadius = config.spotRadius
                
                let spotHits = hits.filter { hit in
                    if let sIdx = hit.spotIndex {
                        return sIdx == config.index
                    }
                    guard let normX = hit.normalizedX, let normY = hit.normalizedY else { return false }
                    let hitPos = CGPoint(x: center.x + CGFloat(normX) * radius, y: center.y + CGFloat(normY) * radius)
                    let dist = sqrt(pow(hitPos.x - spotCenter.x, 2) + pow(hitPos.y - spotCenter.y, 2))
                    return dist <= spotRadius * 1.4
                }
                
                let validPositions: [CGPoint] = spotHits.compactMap { hit in
                    if let normX = hit.normalizedX, let normY = hit.normalizedY {
                        return CGPoint(x: center.x + CGFloat(normX) * radius, y: center.y + CGFloat(normY) * radius)
                    }
                    return nil
                }
                guard !validPositions.isEmpty else { continue }
                
                let sumX = validPositions.reduce(0) { $0 + $1.x }
                let sumY = validPositions.reduce(0) { $0 + $1.y }
                let count = CGFloat(validPositions.count)
                let ctpPos = CGPoint(x: sumX / count, y: sumY / count)
                
                var maxDist: CGFloat = 0
                for hitPos in validPositions {
                    let d = sqrt(pow(hitPos.x - ctpPos.x, 2) + pow(hitPos.y - ctpPos.y, 2))
                    if d > maxDist { maxDist = d }
                }
                
                let groupRadius = max(maxDist, spotRadius * 0.16)
                let groupRect = CGRect(x: ctpPos.x - groupRadius, y: ctpPos.y - groupRadius, width: groupRadius * 2, height: groupRadius * 2)
                context.stroke(Path(ellipseIn: groupRect), with: .color(.purple.opacity(0.85)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                
                var ctpCross = Path()
                ctpCross.move(to: CGPoint(x: ctpPos.x - 7, y: ctpPos.y))
                ctpCross.addLine(to: CGPoint(x: ctpPos.x + 7, y: ctpPos.y))
                ctpCross.move(to: CGPoint(x: ctpPos.x, y: ctpPos.y - 7))
                ctpCross.addLine(to: CGPoint(x: ctpPos.x, y: ctpPos.y + 7))
                context.stroke(ctpCross, with: .color(.purple), lineWidth: 1.75)
            }
        } else {
            guard let analysis = BallisticsAnalytics.analyzeGroup(hits: hits, targetFace: targetFace) else { return }
            
            let ctpNormX = CGFloat(analysis.centerOfImpactNormalized.x)
            let ctpNormY = CGFloat(analysis.centerOfImpactNormalized.y)
            let ctpPos = CGPoint(x: center.x + ctpNormX * radius, y: center.y + ctpNormY * radius)
            
            let groupRadiusPixels = (CGFloat(analysis.groupRadiusMm) / CGFloat(targetFace.canvasOuterRingRadiusMillimeters)) * radius
            if groupRadiusPixels > 0 {
                let groupRect = CGRect(x: ctpPos.x - groupRadiusPixels, y: ctpPos.y - groupRadiusPixels, width: groupRadiusPixels * 2, height: groupRadiusPixels * 2)
                context.stroke(Path(ellipseIn: groupRect), with: .color(.purple.opacity(0.75)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
            
            var ctpCross = Path()
            ctpCross.move(to: CGPoint(x: ctpPos.x - 8, y: ctpPos.y))
            ctpCross.addLine(to: CGPoint(x: ctpPos.x + 8, y: ctpPos.y))
            ctpCross.move(to: CGPoint(x: ctpPos.x, y: ctpPos.y - 8))
            ctpCross.addLine(to: CGPoint(x: ctpPos.x, y: ctpPos.y + 8))
            context.stroke(ctpCross, with: .color(.purple), lineWidth: 2.0)
        }
    }
    
    // MARK: - Drag Gesture Handling (Supports both New Arrow & Drag-Repositioning Existing Arrow!)
    private func handleDragChanged(value: DragGesture.Value, center: CGPoint, radius: CGFloat) {
        if !isDragging {
            isDragging = true
            // Check if touch began on an existing placed arrow (within 20pt hit target) to select/reposition it!
            if onHitMoved != nil {
                if let selId = selectedHitId, let existingSel = hits.first(where: { $0.id == selId }) {
                    draggingExistingHitId = existingSel.id
                } else if let touchedHit = findNearestExistingHit(at: value.startLocation, center: center, radius: radius, maxDistancePt: 20.0) {
                    draggingExistingHitId = touchedHit.id
                    onHitSelected?(touchedHit)
                }
            }
        }
        dragLocation = value.location
        
        let normX = Double((value.location.x - center.x) / radius)
        let normY = Double((value.location.y - center.y) / radius)
        let effectiveIndoor = isIndoor || (targetFace == .wa40_triple_vertical || targetFace == .wa60_triple_vertical || targetFace == .wa40_triple_triangular || targetFace == .wa40_single)
        
        let distMm: Double
        var spotIdx: Int? = nil
        if targetFace == .wa40_triple_triangular {
            let spotRadius = radius * 0.34
            let spots: [(index: Int, center: CGPoint)] = [
                (0, CGPoint(x: center.x, y: center.y - radius * 0.46)),
                (1, CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.38)),
                (2, CGPoint(x: center.x + radius * 0.42, y: center.y + radius * 0.38))
            ]
            let closest = spots.min(by: {
                pow(value.location.x - $0.center.x, 2) + pow(value.location.y - $0.center.y, 2) <
                pow(value.location.x - $1.center.x, 2) + pow(value.location.y - $1.center.y, 2)
            }) ?? spots[0]
            spotIdx = closest.index
            let distFromSpot = hypot(value.location.x - closest.center.x, value.location.y - closest.center.y)
            distMm = (Double(distFromSpot) / Double(spotRadius)) * targetFace.canvasOuterRingRadiusMillimeters
        } else if targetFace == .wa40_triple_vertical || targetFace == .wa60_triple_vertical {
            let spotRadius = radius * 0.31
            let offsets: [CGFloat] = [-radius * 0.65, 0, radius * 0.65]
            let closestOffset = offsets.min(by: { abs((value.location.y - center.y) - $0) < abs((value.location.y - center.y) - $1) }) ?? 0
            if closestOffset < -0.1 { spotIdx = 0 }
            else if closestOffset > 0.1 { spotIdx = 2 }
            else { spotIdx = 1 }
            
            let spotCenter = CGPoint(x: center.x, y: center.y + closestOffset)
            let distFromSpot = hypot(value.location.x - spotCenter.x, value.location.y - spotCenter.y)
            distMm = (Double(distFromSpot) / Double(spotRadius)) * targetFace.canvasOuterRingRadiusMillimeters
        } else {
            let distFraction = sqrt(normX * normX + normY * normY)
            distMm = distFraction * targetFace.canvasOuterRingRadiusMillimeters
        }
        
        let evalDetail = ArcheryRulesEngine.evaluateHitDetailed(
            distanceFromCenterMm: distMm,
            targetFace: targetFace,
            division: division,
            isIndoor: effectiveIndoor,
            arrowDiameterMm: arrowDiameterMm,
            ruleset: ruleset
        )
        var score = evalDetail.score
        if effectiveIndoor && ruleset == .waStandard && score == .x {
            score = .ten
        }

        let existingTemplate = draggingExistingHitId.flatMap { id in hits.first(where: { $0.id == id }) }
        currentMagnifierHit = ArrowHit(
            id: existingTemplate?.id ?? UUID(),
            score: score,
            normalizedX: normX,
            normalizedY: normY,
            distanceToCenterMm: distMm,
            spotIndex: spotIdx,
            arrowNumber: existingTemplate?.arrowNumber ?? activeArrowNumber,
            isInnerTen: evalDetail.isInnerTen,
            isLineCutter: evalDetail.isLineCutter,
            specialFlag: evalDetail.isLineCutter ? .lineCutter : existingTemplate?.specialFlag
        )
    }
    
    private func handleDragEnded(value: DragGesture.Value, center: CGPoint, radius: CGFloat) {
        if let hit = currentMagnifierHit {
            if draggingExistingHitId != nil, let onHitMoved = onHitMoved {
                onHitMoved(hit)
            } else {
                onHitAdded?(hit)
            }
        }
        isDragging = false
        draggingExistingHitId = nil
        dragLocation = nil
        currentMagnifierHit = nil
    }

    private func findNearestExistingHit(at touch: CGPoint, center: CGPoint, radius: CGFloat, maxDistancePt: CGFloat) -> ArrowHit? {
        var best: (hit: ArrowHit, dist: CGFloat)? = nil
        for hit in hits {
            guard let nx = hit.normalizedX, let ny = hit.normalizedY else { continue }
            let pos = CGPoint(x: center.x + CGFloat(nx) * radius, y: center.y + CGFloat(ny) * radius)
            let d = hypot(touch.x - pos.x, touch.y - pos.y)
            if d <= maxDistancePt && (best == nil || d < best!.dist) {
                best = (hit, d)
            }
        }
        return best?.hit
    }
}
