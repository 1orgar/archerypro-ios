import SwiftUI
import WatchKit
import ArcheryCore

public struct WatchVisualTargetCanvasView: View {
    @Bindable public var state: WatchWorkoutState
    @State private var selectedSpotIndex: Int = 0
    @State private var dragLocation: CGPoint?
    @State private var isDragging: Bool = false
    @State private var previewScore: ScoreValue = .ten
    @State private var previewDistanceMm: Double = 0.0
    
    public init(state: WatchWorkoutState) {
        self.state = state
    }
    
    private var isMultiSpot: Bool {
        state.targetFace.isMultiSpot
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width
            let availableHeight = geometry.size.height
            // Side buttons width minimized so target canvas gets maximum diameter
            let sideButtonsWidth: CGFloat = isMultiSpot ? 32.0 : 0.0
            let canvasSize = min(availableWidth - sideButtonsWidth, availableHeight)
            let canvasCenter = CGPoint(x: canvasSize / 2, y: canvasSize / 2)
            let radius = canvasSize / 2 * 0.98
            
            let canvasOriginX = (availableWidth - canvasSize) / 2
            let canvasOriginY = (availableHeight - canvasSize) / 2
            
            ZStack {
                // MARK: - Horizontally Centered Layout: [ < ] [ Large Target Canvas ] [ > ]
                HStack(spacing: 2) {
                    // Left Chevron (Disabled on 1st / top spot)
                    if isMultiSpot {
                        Button(action: previousSpot) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .black))
                                .foregroundColor(.white)
                                .frame(width: 14, height: 60)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedSpotIndex <= 0 || state.isPaused || WorkoutManager.shared.isPaused)
                        .opacity((selectedSpotIndex <= 0 || state.isPaused || WorkoutManager.shared.isPaused) ? 0.12 : 0.95)
                    }
                    
                    // Main Interactive Target Canvas (Maximized)
                    ZStack {
                        // Background Target Shadow Circle
                        Circle()
                            .fill(Color(white: 0.12))
                            .frame(width: canvasSize, height: canvasSize)
                            .shadow(color: .black.opacity(0.6), radius: 4)
                        
                        Canvas { context, size in
                            let center = CGPoint(x: size.width / 2, y: size.height / 2)
                            let r = size.width / 2 * 0.98
                            
                            drawTargetFace(context: &context, center: center, radius: r)
                            drawCurrentHits(context: &context, center: center, radius: r)
                        }
                        .frame(width: canvasSize, height: canvasSize)
                        .opacity((state.isPaused || WorkoutManager.shared.isPaused) ? 0.35 : 1.0)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    handleDragChanged(value: value, center: canvasCenter, radius: radius)
                                }
                                .onEnded { value in
                                    handleDragEnded(value: value, center: canvasCenter, radius: radius)
                                }
                        )
                        
                        if state.isPaused || WorkoutManager.shared.isPaused {
                            VStack(spacing: 3) {
                                Image(systemName: "pause.circle.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(.yellow)
                                Text(L10n.isEnglish ? "Workout Paused" : "Тренировка на паузе")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(.yellow)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.yellow.opacity(0.5), lineWidth: 1)
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    
                    // Right Chevron (Disabled on 3rd / bottom spot or during pause)
                    if isMultiSpot {
                        Button(action: nextSpot) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .black))
                                .foregroundColor(.white)
                                .frame(width: 14, height: 60)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedSpotIndex >= 2 || state.isPaused || WorkoutManager.shared.isPaused)
                        .opacity((selectedSpotIndex >= 2 || state.isPaused || WorkoutManager.shared.isPaused) ? 0.12 : 0.95)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // MARK: - Floating Magnifier Loupe Overlay during Drag
                if isDragging, !state.isPaused, !WorkoutManager.shared.isPaused, let localTouch = dragLocation {
                    let screenTouch = CGPoint(x: canvasOriginX + localTouch.x, y: canvasOriginY + localTouch.y)
                    magnifierLoupe(screenTouch: screenTouch, localTouch: localTouch, canvasCenter: canvasCenter, radius: radius, containerSize: geometry.size)
                } else {
                    #if DEBUG
                    if radius > 20 && ProcessInfo.processInfo.arguments.contains("--DemoLoupeActive") {
                        let localTouch = CGPoint(x: canvasCenter.x + radius * 0.045, y: canvasCenter.y + radius * 0.035)
                        let screenTouch = CGPoint(x: canvasOriginX + localTouch.x, y: canvasOriginY + localTouch.y)
                        magnifierLoupe(screenTouch: screenTouch, localTouch: localTouch, canvasCenter: canvasCenter, radius: radius, containerSize: geometry.size)
                    }
                    #endif
                }
            }
        }
        .onAppear {
            if isMultiSpot {
                selectedSpotIndex = min(state.currentEndHits.count, 2)
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--DemoLoupeActive") {
                previewScore = state.isIndoor ? .ten : .x
                previewDistanceMm = 14.8
            }
            #endif
        }
        .onChange(of: state.currentEndHits.count) { _, newCount in
            if isMultiSpot {
                selectedSpotIndex = min(newCount, 2)
            }
        }
        .onChange(of: state.currentEndNumber) { _, _ in
            if isMultiSpot {
                selectedSpotIndex = 0
            }
        }
    }
    
    // MARK: - Spot Switching Actions (< > chevrons, strictly clamped 0...2, no loop)
    private func previousSpot() {
        guard selectedSpotIndex > 0 else { return }
        selectedSpotIndex -= 1
        WKInterfaceDevice.current().play(.click)
    }
    
    private func nextSpot() {
        guard selectedSpotIndex < 2 else { return }
        selectedSpotIndex += 1
        WKInterfaceDevice.current().play(.click)
    }
    
    // MARK: - Magnifier Loupe View (3.2x Zoom Reticle + Live Score Badge)
    @ViewBuilder
    private func magnifierLoupe(screenTouch: CGPoint, localTouch: CGPoint, canvasCenter: CGPoint, radius: CGFloat, containerSize: CGSize) -> some View {
        let loupeDiameter: CGFloat = 78.0
        let zoomFactor: CGFloat = state.targetFace.watchLoupeZoomScale
        
        // 1. Determine active wrist location directly from system global Watch settings or saved settings
        let isRightWrist = (WKInterfaceDevice.current().wristLocation == .right) || (MotionShotDetector.shared.settings.watchHand == .bowHandRight)
        
        // 2. Strict 45° diagonal angle offset from the finger's physical touch on the screen:
        // - Left wrist (часы на левой руке): лупа строго под 45° СЛЕВА ВВЕРХУ (dx = -58pt, dy = -58pt)
        // - Right wrist (часы на правой руке): лупа строго под 45° СПРАВА ВВЕРХУ (dx = +58pt, dy = -58pt)
        let diagonalOffset: CGFloat = 58.0
        let targetX = screenTouch.x + (isRightWrist ? diagonalOffset : -diagonalOffset)
        let loupeX = max(loupeDiameter / 2 + 2, min(targetX, containerSize.width - loupeDiameter / 2 - 2))
        
        let rawLoupeY = screenTouch.y - diagonalOffset
        let loupeY = max(loupeDiameter / 2 + 12, min(rawLoupeY, containerSize.height - loupeDiameter / 2 - 2))
        let loupeCenter = CGPoint(x: loupeX, y: loupeY)
        
        ZStack {
            // Shadow
            Circle()
                .fill(Color.black)
                .frame(width: loupeDiameter, height: loupeDiameter)
                .shadow(color: .black.opacity(0.85), radius: 8, y: 4)
            
            // Zoomed Vector Graphics Canvas
            Canvas { context, size in
                let loupeLocalCenter = CGPoint(x: size.width / 2, y: size.height / 2)
                
                context.clip(to: Path(ellipseIn: CGRect(origin: .zero, size: size)))
                
                context.translateBy(x: loupeLocalCenter.x, y: loupeLocalCenter.y)
                context.scaleBy(x: zoomFactor, y: zoomFactor)
                
                let targetOffset = CGPoint(x: canvasCenter.x - localTouch.x, y: canvasCenter.y - localTouch.y)
                context.translateBy(x: targetOffset.x, y: targetOffset.y)
                
                drawTargetFace(context: &context, center: .zero, radius: radius)
            }
            .frame(width: loupeDiameter, height: loupeDiameter)
            .clipShape(Circle())
            
            // Loupe Lens Border & High-contrast Crosshair
            Circle()
                .stroke(Color.white, lineWidth: 2.5)
                .frame(width: loupeDiameter, height: loupeDiameter)
            
            // Center Aiming Reticle (Crosshair)
            ZStack {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 1.5, height: 20)
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 20, height: 1.5)
                Circle()
                    .stroke(Color.red, lineWidth: 1.5)
                    .frame(width: 7, height: 7)
            }
            
            // Live Score Pill Badge (Floating at top of Loupe)
            VStack {
                HStack(spacing: 2) {
                    Text(previewScore.displayString)
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .foregroundColor(TargetRingColors.textColor(for: previewScore))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(TargetRingColors.color(for: previewScore))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.black.opacity(0.4), lineWidth: 0.5))
                }
                .shadow(color: .black.opacity(0.6), radius: 2)
                .offset(y: -loupeDiameter / 2 - 2)
                
                Spacer()
            }
            .frame(width: loupeDiameter, height: loupeDiameter)
        }
        .position(loupeCenter)
        .transition(.scale.combined(with: .opacity))
    }
    
    // MARK: - Target Vector Drawing
    private func drawTargetFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        switch state.targetFace {
        case .wa40_triple_vertical, .wa40_triple_triangular, .wa60_triple_vertical:
            drawSingleSpotFace(context: &context, center: center, radius: radius)
        case .wa80_6ring:
            draw6ZoneFace(context: &context, center: center, radius: radius)
        case .wa80_5ring:
            draw5ZoneFace(context: &context, center: center, radius: radius)
        case .waField:
            drawFieldFace(context: &context, center: center, radius: radius)
        case .wa122, .wa80_10ring, .wa60, .wa40_single:
            draw10ZoneFace(context: &context, center: center, radius: radius)
        }
    }

    private func drawFieldFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let darkCharcoal = Color(red: 0.14, green: 0.14, blue: 0.16)
        let fieldYellow = Color(red: 1.0, green: 0.84, blue: 0.0)
        let rings: [(fraction: CGFloat, fill: Color, stroke: Color)] = [
            (1.0, darkCharcoal, .white.opacity(0.6)),    // 1
            (0.8, darkCharcoal, .white.opacity(0.6)),    // 2
            (0.6, darkCharcoal, .white.opacity(0.6)),    // 3
            (0.4, darkCharcoal, .white.opacity(0.6)),    // 4
            (0.2, fieldYellow, .black.opacity(0.6)),     // 5
            (0.1, fieldYellow, .black.opacity(0.75))     // 6
        ]
        for ring in rings {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.fill))
            context.stroke(Path(ellipseIn: rect), with: .color(ring.stroke), lineWidth: 0.65)
        }
        drawCenterCross(context: &context, center: center, isSmall: true)
    }
    
    private func draw10ZoneFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color.white),                                // 1
            (0.9, Color.white),                                // 2
            (0.8, Color(red: 0.12, green: 0.12, blue: 0.14)), // 3
            (0.7, Color(red: 0.12, green: 0.12, blue: 0.14)), // 4
            (0.6, Color(red: 0.0, green: 0.65, blue: 0.95)),  // 5
            (0.5, Color(red: 0.0, green: 0.65, blue: 0.95)),  // 6
            (0.4, Color(red: 0.95, green: 0.15, blue: 0.2)),  // 7
            (0.3, Color(red: 0.95, green: 0.15, blue: 0.2)),  // 8
            (0.2, Color(red: 1.0, green: 0.85, blue: 0.0))    // 9
        ]
        
        if state.isIndoor && state.targetFace == .wa40_single {
            if state.bowDivision == .compound {
                // В зале для блочного лука: только блочная 10-ка (внутреннее кольцо)
                ringFractions.append((0.05, Color(red: 1.0, green: 0.85, blue: 0.0)))
            } else {
                // Для остальных луков: только стандартная 10-ка (40мм), без блочной 10-ки
                ringFractions.append((0.1, Color(red: 1.0, green: 0.85, blue: 0.0)))
            }
        } else {
            ringFractions.append((0.1, Color(red: 1.0, green: 0.85, blue: 0.0)))
            ringFractions.append((0.05, Color(red: 1.0, green: 0.85, blue: 0.0)))
        }
        
        for ring in ringFractions {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.6)
        }
        drawCenterCross(context: &context, center: center, isSmall: true)
    }
    
    private func draw6ZoneFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 5
            (5.0/6.0, Color(red: 0.0, green: 0.65, blue: 0.95)), // 6
            (4.0/6.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/6.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/6.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 9
            (1.0/6.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 10
            (0.5/6.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // X
        ]
        for ring in ringFractions {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.6)
        }
        drawCenterCross(context: &context, center: center, isSmall: false)
    }
    
    private func draw5ZoneFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 6 (одно синее кольцо)
            (4.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 9
            (1.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 10
            (0.5/5.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // X
        ]
        for ring in ringFractions {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.6)
        }
        drawCenterCross(context: &context, center: center, isSmall: false)
    }
    
    private func drawSingleSpotFace(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 6
            (4.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // 9
        ]
        
        if state.isIndoor {
            if state.bowDivision == .compound {
                // Для блочного лука: только блочная 10-ка (0.1)
                ringFractions.append((0.5/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)))
            } else {
                // Для остальных луков: только стандартная 10-ка (0.2)
                ringFractions.append((1.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)))
            }
        } else {
            ringFractions.append((1.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)))
            ringFractions.append((0.5/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)))
        }
        
        for ring in ringFractions {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.6)
        }
        drawCenterCross(context: &context, center: center, isSmall: false)
    }
    
    private func drawCenterCross(context: inout GraphicsContext, center: CGPoint, isSmall: Bool = false) {
        let size: CGFloat = isSmall ? 1.5 : 3.5
        let lw: CGFloat = isSmall ? 0.45 : 0.75
        var crossPath = Path()
        crossPath.move(to: CGPoint(x: center.x - size, y: center.y))
        crossPath.addLine(to: CGPoint(x: center.x + size, y: center.y))
        crossPath.move(to: CGPoint(x: center.x, y: center.y - size))
        crossPath.addLine(to: CGPoint(x: center.x, y: center.y + size))
        context.stroke(crossPath, with: .color(Color.black.opacity(0.65)), lineWidth: lw)
    }
    
    // MARK: - Plotted Hits on the Selected Spot / Face
    private func drawCurrentHits(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let spotHits = state.effectiveCurrentHits.filter { item in
            if isMultiSpot {
                return item.hit.spotIndex == selectedSpotIndex
            }
            return true
        }
        
        for (index, item) in spotHits.enumerated() {
            guard let normX = item.hit.normalizedX, let normY = item.hit.normalizedY else { continue }
            
            // Calculate local spot position
            let hitPos: CGPoint
            if state.targetFace == .wa40_triple_triangular {
                let spotOffsets: [(cx: Double, cy: Double)] = [
                    (0.0, -0.46),  // Spot 0: Top center
                    (-0.42, 0.38), // Spot 1: Bottom left
                    (0.42, 0.38)   // Spot 2: Bottom right
                ]
                let offset = spotOffsets[min(selectedSpotIndex, 2)]
                let localX = (normX - offset.cx) / 0.34
                let localY = (normY - offset.cy) / 0.34
                hitPos = CGPoint(x: center.x + CGFloat(localX) * radius, y: center.y + CGFloat(localY) * radius)
            } else if state.targetFace == .wa40_triple_vertical || state.targetFace == .wa60_triple_vertical {
                let offsets = [-0.65, 0.0, 0.65]
                let spotOffset = offsets[min(selectedSpotIndex, 2)]
                let localX = normX / 0.31
                let localY = (normY - spotOffset) / 0.31
                hitPos = CGPoint(x: center.x + CGFloat(localX) * radius, y: center.y + CGFloat(localY) * radius)
            } else {
                hitPos = CGPoint(x: center.x + CGFloat(normX) * radius, y: center.y + CGFloat(normY) * radius)
            }
            
            let isPenalized = item.isPenalized
            
            // Hit Dot Shadow
            let dotRadius: CGFloat = 4.5
            let shadowRect = CGRect(x: hitPos.x - dotRadius + 0.5, y: hitPos.y - dotRadius + 1, width: dotRadius * 2, height: dotRadius * 2)
            context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.5)))
            
            // Hit Dot Body
            let dotRect = CGRect(x: hitPos.x - dotRadius, y: hitPos.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
            let fillColor = isPenalized ? Color.red : Color(red: 0.15, green: 0.85, blue: 0.35)
            context.fill(Path(ellipseIn: dotRect), with: .color(fillColor))
            context.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 1.0)
            
            // Number or M text
            let label = isPenalized ? "M" : "\(index + 1)"
            let text = Text(label).font(.system(size: 6.5, weight: .black)).foregroundColor(.white)
            context.draw(text, at: hitPos, anchor: .center)
        }
    }
    
    // MARK: - Drag Gesture Handlers
    private func handleDragChanged(value: DragGesture.Value, center: CGPoint, radius: CGFloat) {
        guard !state.isCurrentEndFull, !state.isPaused, !WorkoutManager.shared.isPaused else { return }
        isDragging = true
        dragLocation = value.location
        
        let relX = Double(value.location.x - center.x)
        let relY = Double(value.location.y - center.y)
        let relDist = sqrt(relX * relX + relY * relY)
        
        let distMm: Double
        if isMultiSpot {
            distMm = (relDist / Double(radius)) * state.targetFace.canvasOuterRingRadiusMillimeters
        } else {
            let normDist = relDist / Double(radius)
            distMm = normDist * state.targetFace.canvasOuterRingRadiusMillimeters
        }
        self.previewDistanceMm = distMm
        
        var evaluated = ArcheryRulesEngine.evaluateScore(
            distanceFromCenterMm: distMm,
            targetFace: state.targetFace,
            division: state.bowDivision,
            isIndoor: state.isIndoor,
            arrowDiameterMm: state.arrowDiameterMm
        )
        
        if (state.isIndoor || isMultiSpot) && evaluated == .x {
            evaluated = .ten
        }
        
        if evaluated != self.previewScore {
            self.previewScore = evaluated
            WKInterfaceDevice.current().play(.click)
        }
    }
    
    private func handleDragEnded(value: DragGesture.Value, center: CGPoint, radius: CGFloat) {
        guard isDragging, !state.isCurrentEndFull, !state.isPaused, !WorkoutManager.shared.isPaused else {
            isDragging = false
            dragLocation = nil
            return
        }
        
        let relX = Double(value.location.x - center.x)
        let relY = Double(value.location.y - center.y)
        let relDist = sqrt(relX * relX + relY * relY)
        
        let distMm: Double
        let fullNormX: Double
        let fullNormY: Double
        
        if state.targetFace == .wa40_triple_triangular {
            distMm = (relDist / Double(radius)) * state.targetFace.canvasOuterRingRadiusMillimeters
            let spotOffsets: [(cx: Double, cy: Double)] = [
                (0.0, -0.46),
                (-0.42, 0.38),
                (0.42, 0.38)
            ]
            let offset = spotOffsets[min(selectedSpotIndex, 2)]
            fullNormX = offset.cx + (relX / Double(radius)) * 0.34
            fullNormY = offset.cy + (relY / Double(radius)) * 0.34
        } else if state.targetFace == .wa40_triple_vertical || state.targetFace == .wa60_triple_vertical {
            distMm = (relDist / Double(radius)) * state.targetFace.canvasOuterRingRadiusMillimeters
            let offsets = [-0.65, 0.0, 0.65]
            let spotOffset = offsets[min(selectedSpotIndex, 2)]
            fullNormX = (relX / Double(radius)) * 0.31
            fullNormY = spotOffset + (relY / Double(radius)) * 0.31
        } else {
            let normDist = relDist / Double(radius)
            distMm = normDist * state.targetFace.canvasOuterRingRadiusMillimeters
            fullNormX = relX / Double(radius)
            fullNormY = relY / Double(radius)
        }
        
        let evalDetail = ArcheryRulesEngine.evaluateHitDetailed(
            distanceFromCenterMm: distMm,
            targetFace: state.targetFace,
            division: state.bowDivision,
            isIndoor: state.isIndoor,
            arrowDiameterMm: state.arrowDiameterMm
        )
        var finalScore = evalDetail.score
        
        if (state.isIndoor || isMultiSpot) && finalScore == .x {
            finalScore = .ten
        }
        
        state.recordHit(
            finalScore,
            normalizedX: fullNormX,
            normalizedY: fullNormY,
            distanceToCenterMm: distMm,
            spotIndex: isMultiSpot ? selectedSpotIndex : nil,
            isInnerTen: evalDetail.isInnerTen,
            isLineCutter: evalDetail.isLineCutter
        )
        WKInterfaceDevice.current().play(.success)
        
        // Automatically advance to the next spot on hit (e.g. 0 -> 1 -> 2)
        if isMultiSpot && selectedSpotIndex < 2 {
            selectedSpotIndex += 1
        }
        
        isDragging = false
        dragLocation = nil
    }
}
