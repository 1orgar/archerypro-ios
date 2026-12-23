import SwiftUI
import ArcheryCore

#if canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
#endif

extension Image {
    public init(platformImage: PlatformImage) {
        #if canImport(UIKit)
        self.init(uiImage: platformImage)
        #elseif canImport(AppKit)
        self.init(nsImage: platformImage)
        #endif
    }
}

public enum ShareCardAspectRatio: String, CaseIterable, Identifiable {
    case square = "1:1"
    case post = "4:5"
    case story = "9:16"
    
    public var id: String { rawValue }
    
    public var displayName: String {
        switch self {
        case .square: return L10n.squareRatio
        case .post: return L10n.postRatio
        case .story: return L10n.vertical16_9Ratio
        }
    }
    
    public var previewDimensions: (width: CGFloat, height: CGFloat) {
        switch self {
        case .square: return (width: 340, height: 340)
        case .post: return (width: 340, height: 425)
        case .story: return (width: 280, height: 497.7)
        }
    }
}

public struct WorkoutShareCardView: View {
    public let session: TrainingSession
    public let format: ShareCardAspectRatio
    public let backgroundPhoto: PlatformImage?
    
    public init(session: TrainingSession, format: ShareCardAspectRatio = .post, backgroundPhoto: PlatformImage? = nil) {
        self.session = session
        self.format = format
        self.backgroundPhoto = backgroundPhoto
    }
    
    private var allHits: [ArrowHit] {
        session.effectiveAllHits
    }
    
    public var body: some View {
        let size = format.previewDimensions
        
        ZStack {
            if let photo = backgroundPhoto {
                // Strava-style Full Bleed Photo Background
                Image(platformImage: photo)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size.width, height: size.height)
                    .clipped()
                
                // Dark Vignette & Gradient Overlays for readable text
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.75), location: 0.0),
                        .init(color: .black.opacity(0.15), location: 0.3),
                        .init(color: .black.opacity(0.2), location: 0.55),
                        .init(color: .black.opacity(0.88), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Photo Content Layout
                photoCardContent(size: size)
            } else {
                // Dark Carbon Background
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.09, blue: 0.13),
                        Color(red: 0.03, green: 0.04, blue: 0.06)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                
                // Atmospheric Accent Glows
                Circle()
                    .fill(Color.orange.opacity(0.14))
                    .frame(width: size.width * 0.75)
                    .blur(radius: 45)
                    .offset(x: -size.width * 0.25, y: -size.height * 0.25)
                
                Circle()
                    .fill(Color.cyan.opacity(0.12))
                    .frame(width: size.width * 0.75)
                    .blur(radius: 45)
                    .offset(x: size.width * 0.25, y: size.height * 0.25)
                
                // Card Content Layout
                switch format {
                case .square:
                    squareContent(size: size)
                case .post:
                    postContent(size: size)
                case .story:
                    storyContent(size: size)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.25), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
    }
    
    // MARK: - Strava-Style Photo Overlay Content
    private func photoCardContent(size: (width: CGFloat, height: CGFloat)) -> some View {
        VStack(spacing: 0) {
            // Header Row (App Icon Logo, Date, Location)
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    ShareCardAppIconLogo(size: 26)
                    
                    VStack(alignment: .leading, spacing: 0) {
                        Text("ARCHERY PRO")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(1.2)
                            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
                        Text(session.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 7.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))
                            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
                    }
                }
                
                Spacer()
                
                if let loc = session.location?.name ?? session.locationNameSnapshot {
                    HStack(spacing: 3.5) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(.red)
                            .font(.system(size: 8.5))
                        Text(loc)
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            
            Spacer()
            
            // Strava-Style Minimalist Transparent HUD (No borders, transparent glass)
            VStack(alignment: .leading, spacing: 8) {
                // Score & Division/Distance
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(session.totalScore)")
                        .font(.system(size: format == .story ? 46 : 38, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                        .shadow(color: .black.opacity(0.9), radius: 4, y: 2)
                        .lineLimit(1)
                        .fixedSize()
                    
                    Text("/ \(session.totalArrowsCount * 10)")
                        .font(.system(size: format == .story ? 16 : 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                        .shadow(color: .black.opacity(0.85), radius: 3, y: 1)
                        .lineLimit(1)
                        .fixedSize()
                    
                    Spacer()
                    
                    // Division & Distance Badge (Target face type removed)
                    HStack(spacing: 3.5) {
                        Image(systemName: "figure.archery")
                            .font(.system(size: 8))
                            .foregroundColor(.yellow)
                        Text("\(session.division.shortDisplayName) • \(Int(session.distanceMeters))m")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color.black.opacity(0.30))
                    .clipShape(Capsule())
                }
                
                // Key Stat Badges Row (10/X, Avg, Shots, Ends)
                HStack(spacing: 6) {
                    stravaStatBadge(label: "10/X", value: "\(session.tensCount)/\(session.xCount)", color: .orange)
                    stravaStatBadge(label: L10n.isEnglish ? "Avg" : "Ср. стрела", value: String(format: "%.2f", session.averageArrowScore), color: .cyan)
                    stravaStatBadge(label: L10n.shots, value: "\(session.totalArrowsCount)", color: .green)
                    if session.endsList.count > 0 {
                        stravaStatBadge(label: L10n.end, value: "\(session.endsList.count)", color: .yellow)
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.black.opacity(0.35))
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }
    
    private func stravaStatBadge(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 1.5) {
            Text(label.uppercased())
                .font(.system(size: 6.5, weight: .bold))
                .foregroundColor(.white.opacity(0.7))
            Text(value)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
    
    // MARK: - 1:1 Square Layout
    private func squareContent(size: (width: CGFloat, height: CGFloat)) -> some View {
        VStack(spacing: 6) {
            // Header Row
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    ShareCardAppIconLogo(size: 24)
                    
                    VStack(alignment: .leading, spacing: 0) {
                        Text("ARCHERY PRO")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(1.0)
                        Text(session.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 7.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                
                Spacer()
                
                if let loc = session.location?.name ?? session.locationNameSnapshot {
                    HStack(spacing: 3) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(.red)
                            .font(.system(size: 8))
                        Text(loc)
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            
            // Score & Stats in a compact transparent header
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text("\(session.totalScore)")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                        .lineLimit(1)
                        .fixedSize()
                    
                    Text("/ \(session.totalArrowsCount * 10)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)
                        .fixedSize()
                }
                
                Spacer()
                
                HStack(spacing: 3.5) {
                    statPill(label: "10/X", value: "\(session.tensCount)/\(session.xCount)", color: .orange)
                    statPill(label: L10n.isEnglish ? "Avg" : "Ср.", value: String(format: "%.2f", session.averageArrowScore), color: .cyan)
                    statPill(label: L10n.shots, value: "\(session.totalArrowsCount)", color: .green)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 12)
            
            // Target Canvas
            let canvasDiameter: CGFloat = session.targetFace.isMultiSpot ? 144 : 148
            MiniTargetShareView(
                targetFace: session.targetFace,
                division: session.division,
                isIndoor: session.isIndoor,
                hits: allHits,
                diameter: canvasDiameter
            )
            .padding(.vertical, 2)
            
            // Badges row (Without target face type)
            HStack(spacing: 5) {
                badgePill(text: session.division.displayName, icon: "figure.archery")
                badgePill(text: "\(Int(session.distanceMeters))m", icon: "arrow.left.and.right")
                badgePill(text: "\(session.endsList.count) \(L10n.end.lowercased())", icon: "square.stack.fill")
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
    }
    
    // MARK: - 4:5 Post Layout
    private func postContent(size: (width: CGFloat, height: CGFloat)) -> some View {
        VStack(spacing: 10) {
            // Header Row
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    ShareCardAppIconLogo(size: 26)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ARCHERY PRO")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(1.2)
                        Text(session.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 8, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                
                Spacer()
                
                if let loc = session.location?.name ?? session.locationNameSnapshot {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(.red)
                            .font(.system(size: 9))
                        Text(loc)
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            
            // Score Hero Banner
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(session.title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    HStack(alignment: .lastTextBaseline, spacing: 4) {
                        Text("\(session.totalScore)")
                            .font(.system(size: 38, weight: .black, design: .rounded))
                            .foregroundColor(.yellow)
                        
                        Text("/ \(session.totalArrowsCount * 10)")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 3.5) {
                    statPill(label: "10 / X", value: "\(session.tensCount)/\(session.xCount)", color: .orange)
                    statPill(label: L10n.isEnglish ? "Avg" : "Ср.", value: String(format: "%.2f", session.averageArrowScore), color: .cyan)
                    statPill(label: L10n.shots, value: "\(session.totalArrowsCount)", color: .green)
                }
            }
            .padding(10)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 14)
            
            // Rendered Mini WA Target Canvas
            let canvasDiameter: CGFloat = session.targetFace.isMultiSpot ? 190 : 195
            MiniTargetShareView(
                targetFace: session.targetFace,
                division: session.division,
                isIndoor: session.isIndoor,
                hits: allHits,
                diameter: canvasDiameter
            )
            .padding(.vertical, 4)
            
            // Badges row (Without target face type)
            HStack(spacing: 6) {
                badgePill(text: session.division.displayName, icon: "figure.archery")
                badgePill(text: "\(Int(session.distanceMeters))m", icon: "arrow.left.and.right")
                badgePill(text: "\(session.endsList.count) \(L10n.end.lowercased())", icon: "square.stack.fill")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
    
    // MARK: - 9:16 (16:9 Vertical) Story Layout
    private func storyContent(size: (width: CGFloat, height: CGFloat)) -> some View {
        VStack(spacing: 12) {
            // Header Row
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    ShareCardAppIconLogo(size: 26)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ARCHERY PRO")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .tracking(1.2)
                        Text(session.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 7.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                
                Spacer()
                
                if let loc = session.location?.name ?? session.locationNameSnapshot {
                    HStack(spacing: 3.5) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(.red)
                            .font(.system(size: 8.5))
                        Text(loc)
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            
            // Score Hero Banner
            VStack(spacing: 6) {
                Text(session.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(session.totalScore)")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                    
                    Text("/ \(session.totalArrowsCount * 10)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                }
                
                HStack(spacing: 5) {
                    statPill(label: "10 / X", value: "\(session.tensCount)/\(session.xCount)", color: .orange)
                    statPill(label: L10n.isEnglish ? "Avg" : "Ср.", value: String(format: "%.2f", session.averageArrowScore), color: .cyan)
                    statPill(label: L10n.shots, value: "\(session.totalArrowsCount)", color: .green)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 14)
            
            // Rendered Mini WA Target Canvas
            let canvasDiameter: CGFloat = session.targetFace.isMultiSpot ? 210 : 215
            MiniTargetShareView(
                targetFace: session.targetFace,
                division: session.division,
                isIndoor: session.isIndoor,
                hits: allHits,
                diameter: canvasDiameter
            )
            .padding(.vertical, 6)
            
            // Badges row (Without target face type)
            HStack(spacing: 6) {
                badgePill(text: session.division.displayName, icon: "figure.archery")
                badgePill(text: "\(Int(session.distanceMeters))m", icon: "arrow.left.and.right")
                badgePill(text: "\(session.endsList.count) \(L10n.end.lowercased())", icon: "square.stack.fill")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Mini Helper Views
    private func statPill(label: String, value: String, color: Color) -> some View {
        HStack(spacing: 3.5) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
            Text(value)
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundColor(color)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 6.5)
        .padding(.vertical, 3.5)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
    
    private func badgePill(text: String, icon: String) -> some View {
        HStack(spacing: 3.5) {
            Image(systemName: icon)
                .font(.system(size: 7.5))
                .foregroundColor(.white.opacity(0.7))
            Text(text)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundColor(.white.opacity(0.95))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(Color.white.opacity(0.08))
        .clipShape(Capsule())
    }
}

// MARK: - Official ArcheryPro App Icon Logo View
public struct ShareCardAppIconLogo: View {
    public var size: CGFloat = 26
    
    public init(size: CGFloat = 26) {
        self.size = size
    }
    
    public var body: some View {
        Group {
            #if canImport(UIKit)
            if let uiImage = UIImage(named: "AppLogo") {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                fallbackIcon
            }
            #elseif canImport(AppKit)
            if let nsImage = NSImage(named: "AppLogo") {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                fallbackIcon
            }
            #endif
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: .black.opacity(0.4), radius: 2.5, y: 1)
    }
    
    private var fallbackIcon: some View {
        Image(systemName: "figure.archery")
            .font(.system(size: size * 0.55, weight: .bold))
            .foregroundColor(.yellow)
            .frame(width: size, height: size)
            .background(Color.black.opacity(0.6))
            .clipShape(Circle())
    }
}

// MARK: - Standalone Mini Target Face View with Plotted Hits & Target Specifics
public struct MiniTargetShareView: View {
    public let targetFace: TargetFace
    public let division: BowDivision
    public let isIndoor: Bool
    public let hits: [ArrowHit]
    public let diameter: CGFloat
    
    public init(targetFace: TargetFace, division: BowDivision, isIndoor: Bool = false, hits: [ArrowHit], diameter: CGFloat) {
        self.targetFace = targetFace
        self.division = division
        self.isIndoor = isIndoor
        self.hits = hits
        self.diameter = diameter
    }
    
    public var body: some View {
        let radius = diameter / 2.0
        
        ZStack {
            // Target Canvas Backdrop Shadow
            if targetFace.isMultiSpot {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.55))
                    .frame(width: diameter * 0.72, height: diameter * 1.05)
                    .shadow(color: .black.opacity(0.4), radius: 6)
            } else {
                Circle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: diameter + 8, height: diameter + 8)
                    .shadow(color: .black.opacity(0.4), radius: 6)
            }
            
            // 1. Draw Target Concentric Rings
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = size.width / 2
                
                switch targetFace {
                case .wa40_triple_vertical, .wa60_triple_vertical:
                    drawTripleVerticalRings(context: &context, center: center, radius: r)
                case .wa40_triple_triangular:
                    drawTripleTriangularRings(context: &context, center: center, radius: r)
                case .wa80_6ring:
                    draw6ZoneRings(context: &context, center: center, radius: r)
                case .wa80_5ring:
                    draw5ZoneRings(context: &context, center: center, radius: r)
                case .waField:
                    drawFieldRings(context: &context, center: center, radius: r)
                case .wa122, .wa80_10ring, .wa60, .wa40_single:
                    drawStandard10ZoneRings(context: &context, center: center, radius: r)
                }
            }
            .frame(width: diameter, height: diameter)
            
            // 2. Plotted Arrow Points
            ForEach(hits) { hit in
                if let nx = hit.normalizedX, let ny = hit.normalizedY {
                    let hitPos = calculateHitPosition(hit: hit, nx: nx, ny: ny, radius: radius)
                    
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.15, green: 0.85, blue: 0.35))
                            .frame(width: 5.5, height: 5.5)
                        Circle()
                            .stroke(Color.black, lineWidth: 1)
                            .frame(width: 5.5, height: 5.5)
                    }
                    .shadow(color: Color.green.opacity(0.9), radius: 2.5)
                    .position(x: hitPos.x, y: hitPos.y)
                }
            }
            
            // 3. Center of Impact (СТП) Crosshair
            drawCTPMarkers(radius: radius)
        }
        .frame(width: diameter, height: diameter)
    }
    
    // MARK: - Hit Position Calculation
    private func calculateHitPosition(hit: ArrowHit, nx: Double, ny: Double, radius: CGFloat) -> CGPoint {
        let center = CGPoint(x: radius, y: radius)
        return CGPoint(x: center.x + CGFloat(nx) * radius, y: center.y + CGFloat(ny) * radius)
    }
    
    // MARK: - CTP Markers
    @ViewBuilder
    private func drawCTPMarkers(radius: CGFloat) -> some View {
        let center = CGPoint(x: radius, y: radius)
        
        if targetFace.isMultiSpot {
            ForEach(0..<3, id: \.self) { spotIdx in
                let spotHits = hits.filter { $0.spotIndex == spotIdx && $0.normalizedX != nil && $0.normalizedY != nil }
                if spotHits.count >= 2 {
                    let avgX = spotHits.compactMap { $0.normalizedX }.reduce(0, +) / Double(spotHits.count)
                    let avgY = spotHits.compactMap { $0.normalizedY }.reduce(0, +) / Double(spotHits.count)
                    let ctpX = center.x + CGFloat(avgX) * radius
                    let ctpY = center.y + CGFloat(avgY) * radius
                    
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(.yellow)
                        .shadow(color: .black, radius: 2.5)
                        .position(x: ctpX, y: ctpY)
                }
            }
        } else {
            if hits.count >= 3 {
                let coords = hits.compactMap { hit -> (Double, Double)? in
                    guard let x = hit.normalizedX, let y = hit.normalizedY else { return nil }
                    return (x, y)
                }
                if !coords.isEmpty {
                    let avgX = coords.map { $0.0 }.reduce(0, +) / Double(coords.count)
                    let avgY = coords.map { $0.1 }.reduce(0, +) / Double(coords.count)
                    let ctpX = center.x + CGFloat(avgX) * radius
                    let ctpY = center.y + CGFloat(avgY) * radius
                    
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.yellow)
                        .shadow(color: .black, radius: 3)
                        .position(x: ctpX, y: ctpY)
                }
            }
        }
    }
    
    // MARK: - Ring Drawing Methods
    private func drawStandard10ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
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
        
        if isIndoor && (targetFace == .wa40_single || targetFace == .wa60) {
            if division == .compound {
                // Для блочного лука: только блочная 10-ка (внутренний малый круг)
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
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.5)
        }
        
        drawCrosshair(context: &context, center: center)
    }
    
    private func draw6ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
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
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.5)
        }
        
        drawCrosshair(context: &context, center: center)
    }
    
    private func draw5ZoneRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 6 (одно синее кольцо)
            (4.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 9
            (1.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0)),  // 10
            (0.5/5.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // X
        ]
        
        for ring in ringFractions {
            let ringRadius = radius * ring.fraction
            let rect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.color))
            context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.5)
        }
        
        drawCrosshair(context: &context, center: center)
    }
    
    private func drawTripleVerticalRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let spotRadius = radius * 0.31
        let offsets: [CGFloat] = [-radius * 0.65, 0, radius * 0.65]
        
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 6
            (4.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // 9
        ]
        if isIndoor {
            if division == .compound {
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
        
        for yOffset in offsets {
            let spotCenter = CGPoint(x: center.x, y: center.y + yOffset)
            for ring in ringFractions {
                let r = spotRadius * ring.fraction
                let rect = CGRect(x: spotCenter.x - r, y: spotCenter.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ring.color))
                context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.5)
            }
            drawCrosshair(context: &context, center: spotCenter)
        }
    }
    
    private func drawTripleTriangularRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let spotRadius = radius * 0.34
        let spots: [CGPoint] = [
            CGPoint(x: center.x, y: center.y - radius * 0.46),           // Top center
            CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.38), // Bottom left
            CGPoint(x: center.x + radius * 0.42, y: center.y + radius * 0.38)  // Bottom right
        ]
        
        var ringFractions: [(fraction: CGFloat, color: Color)] = [
            (1.0, Color(red: 0.0, green: 0.65, blue: 0.95)),     // 6
            (4.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 7
            (3.0/5.0, Color(red: 0.95, green: 0.15, blue: 0.2)), // 8
            (2.0/5.0, Color(red: 1.0, green: 0.85, blue: 0.0))   // 9
        ]
        if isIndoor {
            if division == .compound {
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
        
        for spotCenter in spots {
            for ring in ringFractions {
                let r = spotRadius * ring.fraction
                let rect = CGRect(x: spotCenter.x - r, y: spotCenter.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ring.color))
                context.stroke(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.35)), lineWidth: 0.5)
            }
            drawCrosshair(context: &context, center: spotCenter)
        }
    }
    
    private func drawFieldRings(context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let charcoal = Color(red: 0.14, green: 0.15, blue: 0.17)
        let gold = Color(red: 1.0, green: 0.85, blue: 0.0)
        let rings: [(fraction: CGFloat, fill: Color, stroke: Color)] = [
            (1.0, charcoal, .white.opacity(0.75)),
            (0.8, charcoal, .white.opacity(0.75)),
            (0.6, charcoal, .white.opacity(0.75)),
            (0.4, charcoal, .white.opacity(0.75)),
            (0.2, gold, .black.opacity(0.75)),
            (0.1, gold, .black.opacity(0.85))
        ]
        for ring in rings {
            let r = radius * ring.fraction
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(ring.fill))
            context.stroke(Path(ellipseIn: rect), with: .color(ring.stroke), lineWidth: 0.6)
        }
        drawCrosshair(context: &context, center: center)
    }

    private func drawCrosshair(context: inout GraphicsContext, center: CGPoint) {
        var crossPath = Path()
        crossPath.move(to: CGPoint(x: center.x - 4, y: center.y))
        crossPath.addLine(to: CGPoint(x: center.x + 4, y: center.y))
        crossPath.move(to: CGPoint(x: center.x, y: center.y - 4))
        crossPath.addLine(to: CGPoint(x: center.x, y: center.y + 4))
        context.stroke(crossPath, with: .color(Color.black.opacity(0.7)), lineWidth: 0.8)
    }
}
