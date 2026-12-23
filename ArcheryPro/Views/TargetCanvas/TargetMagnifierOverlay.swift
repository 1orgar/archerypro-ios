import SwiftUI
import ArcheryCore

public struct TargetMagnifierOverlay: View {
    public let targetFace: TargetFace
    public let division: BowDivision
    public let isIndoor: Bool
    public let arrowDiameterMm: Double
    public let existingHits: [ArrowHit]
    public let excludingHitId: UUID?
    public let isLineCutter: Bool
    public let highContrast: Bool
    public let touchLocation: CGPoint
    public let score: ScoreValue
    public let distanceMm: Double
    public let canvasCenter: CGPoint
    public let canvasSize: CGSize
    public let radius: CGFloat
    
    private let magnifierSize: CGFloat = 128.0
    private var zoomScale: CGFloat {
        targetFace.iosLoupeZoomScale
    }
    
    public init(
        targetFace: TargetFace = .wa122,
        division: BowDivision = .recurve,
        isIndoor: Bool = false,
        arrowDiameterMm: Double = 5.5,
        existingHits: [ArrowHit] = [],
        excludingHitId: UUID? = nil,
        isLineCutter: Bool = false,
        highContrast: Bool = false,
        touchLocation: CGPoint,
        score: ScoreValue,
        distanceMm: Double,
        canvasCenter: CGPoint,
        canvasSize: CGSize = CGSize(width: 340, height: 340),
        radius: CGFloat
    ) {
        self.targetFace = targetFace
        self.division = division
        self.isIndoor = isIndoor
        self.arrowDiameterMm = arrowDiameterMm
        self.existingHits = existingHits
        self.excludingHitId = excludingHitId
        self.isLineCutter = isLineCutter
        self.highContrast = highContrast
        self.touchLocation = touchLocation
        self.score = score
        self.distanceMm = distanceMm
        self.canvasCenter = canvasCenter
        self.canvasSize = canvasSize
        self.radius = radius
    }
    
    public var body: some View {
        let loupePosition = calculateLoupePosition()
        let shaftDiameterPixelsInLoupe: CGFloat = {
            let outerMm = max(10.0, targetFace.canvasOuterRingRadiusMillimeters)
            let baseRadiusPx = CGFloat(arrowDiameterMm / 2.0 / outerMm) * radius
            return max(6.0, min(36.0, baseRadiusPx * 2.0 * zoomScale))
        }()
        
        ZStack {
            // Magnifier Loupe Container
            Circle()
                .fill(Color(uiColor: .systemBackground))
                .frame(width: magnifierSize, height: magnifierSize)
                .overlay(
                    Canvas { context, size in
                        let loupeCenter = CGPoint(x: size.width / 2, y: size.height / 2)
                        
                        context.translateBy(x: loupeCenter.x, y: loupeCenter.y)
                        context.scaleBy(x: zoomScale, y: zoomScale)
                        
                        let relativeX = touchLocation.x - canvasCenter.x
                        let relativeY = touchLocation.y - canvasCenter.y
                        context.translateBy(x: -relativeX, y: -relativeY)
                        
                        drawTargetRings(context: &context, center: .zero, radius: radius)
                        drawExistingHits(context: &context, center: .zero, radius: radius)
                    }
                    .clipShape(Circle())
                )
                .overlay(
                    // Reticle Crosshair + Physical Scaled Arrow Shaft Caliber Circle
                    ZStack {
                        Circle()
                            .stroke(isLineCutter ? Color.orange : Color.primary.opacity(0.85), lineWidth: 3.0)
                        
                        Path { path in
                            path.move(to: CGPoint(x: magnifierSize / 2 - 16, y: magnifierSize / 2))
                            path.addLine(to: CGPoint(x: magnifierSize / 2 + 16, y: magnifierSize / 2))
                            path.move(to: CGPoint(x: magnifierSize / 2, y: magnifierSize / 2 - 16))
                            path.addLine(to: CGPoint(x: magnifierSize / 2, y: magnifierSize / 2 + 16))
                        }
                        .stroke(Color.red.opacity(0.85), lineWidth: 1.2)
                        
                        // Physical arrow shaft outer wall for accurate line-cutter verification
                        Circle()
                            .fill(Color.green.opacity(0.18))
                            .frame(width: shaftDiameterPixelsInLoupe, height: shaftDiameterPixelsInLoupe)
                        Circle()
                            .stroke(isLineCutter ? Color.orange : Color.red, lineWidth: 1.5)
                            .frame(width: shaftDiameterPixelsInLoupe, height: shaftDiameterPixelsInLoupe)
                    }
                )
                .shadow(color: .black.opacity(0.38), radius: 10, x: 0, y: 6)
                .position(loupePosition)
            
            // Score, Line-Cutter & Millimeter Badge attached to Loupe
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Text(score.displayString)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(TargetRingColors.textColor(for: score))
                        .padding(.horizontal, 8)
                        .frame(minWidth: 32, minHeight: 24)
                        .background(TargetRingColors.color(for: score))
                        .clipShape(RoundedRectangle(cornerRadius: 6))

                    if isLineCutter {
                        Text(L10n.tr("ГАБАРИТ", "LINE"))
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .background(Color.orange)
                            .clipShape(Capsule())
                    }
                }
                .shadow(color: .black.opacity(0.25), radius: 2)
                
                Text(String(format: "%.1f %@", distanceMm, L10n.tr("мм", "mm")))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.78))
                    .clipShape(Capsule())
            }
            .position(x: loupePosition.x, y: max(20, loupePosition.y - (magnifierSize / 2 + 22)))
        }
        .allowsHitTesting(false)
    }
    
    /// Умное позиционирование лупы без обрезки за верхнюю кромку канваса (при приближении к верхнему споту тройника уходит диагонально влево/вправо от пальца)
    private func calculateLoupePosition() -> CGPoint {
        let half = magnifierSize / 2
        let topClearanceNeeded: CGFloat = half + 44.0
        var posX = touchLocation.x
        var posY = touchLocation.y - 102.0

        if posY < topClearanceNeeded {
            // Near top edge (e.g. Spot 1 on vertical 3-spot): shift diagonally away from finger so neither finger nor screen border obscures reticle
            let shiftSide: CGFloat = (touchLocation.x > canvasSize.width * 0.5) ? -88.0 : 88.0
            posX = touchLocation.x + shiftSide
            posY = max(topClearanceNeeded, touchLocation.y + 12.0)
        }

        let clampedX = max(half + 6.0, min(canvasSize.width - half - 6.0, posX))
        let clampedY = max(topClearanceNeeded, min(canvasSize.height - half - 6.0, posY))
        return CGPoint(x: clampedX, y: clampedY)
    }

    private func drawExistingHits(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let outerMm = max(10.0, targetFace.canvasOuterRingRadiusMillimeters)
        let shaftRadPx = max(2.2, CGFloat(arrowDiameterMm / 2.0 / outerMm) * radius)
        for hit in existingHits where hit.id != excludingHitId {
            guard let nx = hit.normalizedX, let ny = hit.normalizedY else { continue }
            let pt = CGPoint(x: center.x + CGFloat(nx) * radius, y: center.y + CGFloat(ny) * radius)
            let rect = CGRect(x: pt.x - shaftRadPx, y: pt.y - shaftRadPx, width: shaftRadPx * 2, height: shaftRadPx * 2)
            context.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.12, green: 0.78, blue: 0.28).opacity(0.88)))
            context.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: 0.8)
        }
    }
    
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

    private var strokeLineWidth: CGFloat { highContrast ? 1.35 : 0.75 }
    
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
        
        if isIndoor && (targetFace == .wa40_single || targetFace == .wa60) {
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
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: strokeLineWidth)
        }
        drawPinCross(context: &context, center: center)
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
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: strokeLineWidth)
        }
        drawPinCross(context: &context, center: center)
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
            context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: strokeLineWidth)
        }
        drawPinCross(context: &context, center: center)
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
        if isIndoor {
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
                context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: strokeLineWidth)
            }
            drawPinCross(context: &context, center: spotCenter)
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
        if isIndoor {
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
                context.stroke(Path(ellipseIn: rect), with: .color(TargetRingColors.line), lineWidth: strokeLineWidth)
            }
            drawPinCross(context: &context, center: spotCenter)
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
            context.stroke(Path(ellipseIn: rect), with: .color(ring.stroke), lineWidth: strokeLineWidth)
        }
        drawPinCross(context: &context, center: center)
    }

    private func drawPinCross(context: inout GraphicsContext, center: CGPoint) {
        var crossPath = Path()
        crossPath.move(to: CGPoint(x: center.x - 3.5, y: center.y))
        crossPath.addLine(to: CGPoint(x: center.x + 3.5, y: center.y))
        crossPath.move(to: CGPoint(x: center.x, y: center.y - 3.5))
        crossPath.addLine(to: CGPoint(x: center.x, y: center.y + 3.5))
        context.stroke(crossPath, with: .color(.black.opacity(0.8)), lineWidth: 0.9)
    }
}
