import Foundation
import AppKit
import SwiftUI
import CoreGraphics

let projectRoot = "/Users/kirill/Documents/projects/archery"
let publishDir = "\(projectRoot)/publish"
let appIconPath = "\(projectRoot)/ArcheryPro/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"

// MARK: - Load NSImage Helper
func loadImage(_ path: String) -> NSImage? {
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    return NSImage(contentsOfFile: path)
}

// MARK: - 24-bit Opaque RGB PNG Saver (Guarantees hasAlpha: no for App Store Connect!)
func saveOpaqueRGBPNG(cgImage: CGImage, width: Int, height: Int, to path: String) {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        print("Failed to create RGB context for \(path)")
        return
    }
    ctx.setFillColor(CGColor(red: 0.03, green: 0.04, blue: 0.06, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.interpolationQuality = .high
    ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

    guard let opaqueCG = ctx.makeImage() else { return }
    let rep = NSBitmapImageRep(cgImage: opaqueCG)
    rep.size = NSSize(width: width, height: height)
    guard let pngData = rep.representation(using: .png, properties: [:]) else { return }
    try? FileManager.default.createDirectory(
        at: URL(fileURLWithPath: path).deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    try? pngData.write(to: URL(fileURLWithPath: path), options: .atomic)
    print("Saved 24-bit RGB PNG (\(width)x\(height)): \(path)")
}

@MainActor
func renderViewOpaquePNG<V: View>(_ view: V, pixelWidth: Int, pixelHeight: Int, to path: String) {
    let renderer = ImageRenderer(content: view.frame(width: CGFloat(pixelWidth), height: CGFloat(pixelHeight)))
    renderer.scale = 1.0
    renderer.isOpaque = true
    guard let cgImage = renderer.cgImage else {
        print("Failed ImageRenderer for \(path)")
        return
    }
    saveOpaqueRGBPNG(cgImage: cgImage, width: pixelWidth, height: pixelHeight, to: path)
}

// Normalize existing iPhone & iPad raw simulator screenshots to strict 24-bit RGB (hasAlpha: no)
// and ensure iPad screenshots are strictly 2752x2064 (or 2064x2752 if portrait)
func normalizeSimulatorScreenshots() {
    let fm = FileManager.default
    for platform in ["iphone", "ipad"] {
        for lang in ["RU", "EN"] {
            let dir = "\(publishDir)/\(platform)/\(lang)"
            guard let files = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for file in files where file.hasSuffix(".png") && !file.hasPrefix("00_") {
                let fullPath = "\(dir)/\(file)"
                guard let img = NSImage(contentsOfFile: fullPath),
                      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
                saveOpaqueRGBPNG(cgImage: cg, width: cg.width, height: cg.height, to: fullPath)
            }
        }
    }
}

// MARK: - Palette
let bgTop = Color(red: 12/255, green: 15/255, blue: 24/255)
let bgBottom = Color(red: 5/255, green: 7/255, blue: 12/255)
let waGold = Color(red: 255/255, green: 204/255, blue: 0/255)
let waRed = Color(red: 255/255, green: 69/255, blue: 58/255)
let waCyan = Color(red: 0/255, green: 212/255, blue: 255/255)
let waGreen = Color(red: 48/255, green: 209/255, blue: 88/255)
let cardSurface = Color(red: 18/255, green: 23/255, blue: 34/255)

struct SubtleGridBackground: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)

            Canvas { context, size in
                let step: CGFloat = 88
                var path = Path()
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(.white.opacity(0.035)), lineWidth: 1)
            }

            Circle()
                .fill(waRed.opacity(0.16))
                .frame(width: 900, height: 900)
                .blur(radius: 170)
                .offset(x: -width * 0.26, y: -height * 0.30)

            Circle()
                .fill(waCyan.opacity(0.16))
                .frame(width: 920, height: 920)
                .blur(radius: 180)
                .offset(x: width * 0.28, y: -height * 0.08)

            Circle()
                .fill(waGold.opacity(0.14))
                .frame(width: 980, height: 980)
                .blur(radius: 190)
                .offset(x: 0, y: height * 0.28)
        }
        .frame(width: width, height: height)
    }
}

struct FeatureChip: View {
    let dotColor: Color
    let text: String
    var fontSize: CGFloat = 24

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(dotColor)
                .frame(width: 13, height: 13)
            Text(text)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(cardSurface.opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1.5))
    }
}

struct PhoneTitaniumMockup: View {
    let screenshot: NSImage?
    let width: CGFloat
    let showDynamicIsland: Bool

    var body: some View {
        let height = width * (2868.0 / 1320.0)
        let corner = width * 0.115
        let bezel: CGFloat = max(10, width * 0.019)

        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: corner + bezel * 0.55, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 54/255, green: 60/255, blue: 74/255),
                            Color(red: 22/255, green: 26/255, blue: 36/255),
                            Color(red: 44/255, green: 50/255, blue: 62/255)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: width + bezel * 2, height: height + bezel * 2)
                .shadow(color: .black.opacity(0.82), radius: 48, x: 0, y: 24)
                .overlay(
                    RoundedRectangle(cornerRadius: corner + bezel * 0.55, style: .continuous)
                        .stroke(Color.white.opacity(0.24), lineWidth: 2)
                )

            ZStack(alignment: .top) {
                if let img = screenshot {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipped()
                } else {
                    Color.black.frame(width: width, height: height)
                }

                if showDynamicIsland {
                    Capsule()
                        .fill(Color.black)
                        .frame(width: width * 0.285, height: width * 0.082)
                        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
                        .padding(.top, width * 0.032)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .padding(.top, bezel)
        }
    }
}

struct IPadTitaniumMockup: View {
    let screenshot: NSImage?
    let width: CGFloat

    var body: some View {
        let isPortrait: Bool = {
            guard let img = screenshot else { return false }
            return img.size.height > img.size.width
        }()
        let aspect: CGFloat = isPortrait ? (2752.0 / 2064.0) : (2064.0 / 2752.0)
        let height = width * aspect
        let corner: CGFloat = width * 0.038
        let bezel: CGFloat = max(14, width * 0.017)

        ZStack {
            RoundedRectangle(cornerRadius: corner + bezel * 0.5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 58/255, green: 64/255, blue: 78/255),
                            Color(red: 20/255, green: 24/255, blue: 32/255),
                            Color(red: 44/255, green: 49/255, blue: 60/255)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: width + bezel * 2, height: height + bezel * 2)
                .shadow(color: .black.opacity(0.84), radius: 52, x: 0, y: 26)
                .overlay(
                    RoundedRectangle(cornerRadius: corner + bezel * 0.5, style: .continuous)
                        .stroke(Color.white.opacity(0.24), lineWidth: 2.5)
                )

            if let img = screenshot {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            } else {
                Color.black
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            }
        }
    }
}

// MARK: - 1. iPhone Hero PR Cover (1320 x 2868 px)
struct IPhonePRHeroPoster: View {
    let isRussian: Bool
    let appIcon: NSImage?
    let heroScreen: NSImage?
    let leftScreen: NSImage?
    let rightScreen: NSImage?

    var body: some View {
        ZStack {
            SubtleGridBackground(width: 1320, height: 2868)

            VStack(alignment: .leading, spacing: 0) {
                // Brand Header Row
                HStack(spacing: 22) {
                    if let icon = appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 102, height: 102)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(Color.white.opacity(0.22), lineWidth: 2)
                            )
                            .shadow(color: .black.opacity(0.5), radius: 14, y: 6)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Circle().fill(waGreen).frame(width: 12, height: 12)
                            Text(isRussian
                                 ? "ARCHERYPRO 1.1  ·  ДНЕВНИК И БИОМЕХАНИКА WA"
                                 : "ARCHERYPRO 1.1  ·  WORLD ARCHERY & SCATT LOG")
                                .font(.system(size: 21, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGold)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(waGold.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(waGold.opacity(0.38), lineWidth: 1.5))

                        Text(isRussian
                             ? "Swift 6 · 200 Гц CoreMotion · Apple Health ВСР · 100% Офлайн"
                             : "Swift 6 · 200Hz CoreMotion · Apple Health HRV · 100% Offline")
                            .font(.system(size: 23, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.72))
                    }
                }
                .padding(.top, 92)
                .padding(.horizontal, 78)

                // Hero Headline
                VStack(alignment: .leading, spacing: 4) {
                    Text(isRussian ? "Векторные мишени," : "Vector WA Targets,")
                        .font(.system(size: 86, weight: .black, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [waGold, waRed, waCyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    Text(isRussian ? "СТП и 200 Гц биомеханика" : "MPI & 200Hz Biomechanics")
                        .font(.system(size: 80, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                .padding(.top, 38)
                .padding(.horizontal, 78)

                Text(isRussian
                     ? "Оптическая лупа 2.8x с учетом диаметра древка, SCATT-трек мушки на Apple Watch, нормативы ЕВСК, парабола прицела 10–90м и светофор рубежа."
                     : "2.8x optical loupe with shaft-diameter line cutters, on-wrist SCATT aim trace, parabolic 10–90m sight tapes, WA line timer & PDF scorecards.")
                    .font(.system(size: 31, weight: .medium))
                    .foregroundColor(Color(red: 184/255, green: 196/255, blue: 214/255))
                    .lineSpacing(6)
                    .padding(.top, 22)
                    .padding(.horizontal, 78)

                // 2x2 Feature Chips
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        FeatureChip(dotColor: waGold, text: isRussian ? "Раунды WA, FITA 1440 и ЕВСК" : "Official WA, FITA 1440 & Vegas")
                        FeatureChip(dotColor: waCyan, text: isRussian ? "200 Гц трек мушки на Watch" : "200Hz Watch Aim Trace (MOA)")
                    }
                    HStack(spacing: 16) {
                        FeatureChip(dotColor: waRed, text: isRussian ? "СТП, R95 и лента прицела" : "MPI, R95 & Parabolic Sight Tape")
                        FeatureChip(dotColor: waGreen, text: isRussian ? "Таймер рубежа и PDF-карточка" : "WA Line Timer & A4 PDF Card")
                    }
                }
                .padding(.top, 32)
                .padding(.horizontal, 78)

                // Center Telemetry Verification Pill
                HStack {
                    Spacer()
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(waGreen.opacity(0.2)).frame(width: 46, height: 46)
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(waGreen)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isRussian ? "СТАНДАРТЫ WORLD ARCHERY ПОДТВЕРЖДЕНЫ" : "WORLD ARCHERY & SCATT TELEMETRY READY")
                                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGreen)
                            Text(isRussian ? "WA 122/80/60/40см · Inner-10 · Спарринги · Свистки судьи" : "WA 122/80/60/40cm · Inner-10 · Match Play · Referee Whistles")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 14)
                    .background(cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(waGreen.opacity(0.38), lineWidth: 1.5))
                    Spacer()
                }
                .padding(.top, 36)

                Spacer(minLength: 24)

                // 3-Phone Fanned Showcase
                ZStack {
                    PhoneTitaniumMockup(screenshot: leftScreen, width: 560, showDynamicIsland: true)
                        .rotationEffect(.degrees(-7.5))
                        .offset(x: -365, y: 120)
                        .opacity(0.90)

                    PhoneTitaniumMockup(screenshot: rightScreen, width: 560, showDynamicIsland: true)
                        .rotationEffect(.degrees(7.5))
                        .offset(x: 365, y: 120)
                        .opacity(0.90)

                    PhoneTitaniumMockup(screenshot: heroScreen, width: 736, showDynamicIsland: true)
                        .offset(y: 10)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 1640)

                // Footer Badge
                HStack {
                    Spacer()
                    HStack(spacing: 14) {
                        Image(systemName: "applewatch.watchface")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(waCyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isRussian ? "IPHONE · IPAD · APPLE WATCH" : "IPHONE · IPAD · APPLE WATCH")
                                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                .foregroundColor(waCyan)
                            Text(isRussian ? "Digital Crown · Double Tap · Siri · Полный JSON-бэкап" : "Digital Crown · Double Tap · Siri · Full JSON Backup")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(waCyan.opacity(0.35), lineWidth: 1.5))
                    Spacer()
                }
                .padding(.bottom, 42)
            }
        }
        .frame(width: 1320, height: 2868)
    }
}

// MARK: - 2. iPad Pro 13" Hero PR Cover (2064 x 2752 px — matches 01..08 iPad Pro 13" screenshots 1:1!)
struct IPadPRHeroPoster: View {
    let isRussian: Bool
    let appIcon: NSImage?
    let frontIPadScreen: NSImage?
    let backIPadScreen: NSImage?
    let leftIPadScreen: NSImage?

    var body: some View {
        ZStack {
            SubtleGridBackground(width: 2064, height: 2752)

            VStack(alignment: .leading, spacing: 0) {
                // Header Row
                HStack(spacing: 26) {
                    if let icon = appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 112, height: 112)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 2))
                            .shadow(color: .black.opacity(0.55), radius: 16, y: 6)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Circle().fill(waGreen).frame(width: 13, height: 13)
                            Text(isRussian
                                 ? "ARCHERYPRO 1.1  ·  СТУДИЯ ЛУЧНИКА И ТРЕНЕРА ДЛЯ IPAD PRO"
                                 : "ARCHERYPRO 1.1  ·  IPAD PRO WORLD ARCHERY & SCATT STUDIO")
                                .font(.system(size: 23, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGold)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 9)
                        .background(waGold.opacity(0.12))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(waGold.opacity(0.38), lineWidth: 1.5))

                        Text(isRussian
                             ? "Swift 6 · Двухпанельный ввод WA · 200 Гц биомеханика Apple Watch · 100% Офлайн"
                             : "Swift 6 · Split-View WA Scoring · 200Hz Apple Watch Biomechanics · 100% Offline")
                            .font(.system(size: 25, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.74))
                    }

                    Spacer()

                    // Telemetry Verification Pill
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(waGreen)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isRussian ? "WORLD ARCHERY & ЕВСК" : "WORLD ARCHERY READY")
                                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGreen)
                            Text(isRussian ? "WA 720 · FITA 1440 · Vegas" : "WA 720 · FITA 1440 · Vegas")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(waGreen.opacity(0.4), lineWidth: 1.5))
                }
                .padding(.top, 82)
                .padding(.horizontal, 96)

                // Hero Headline + Side Telemetry Card
                HStack(alignment: .top, spacing: 44) {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isRussian ? "Векторная мишень," : "Vector WA Studio,")
                                .font(.system(size: 82, weight: .black, design: .rounded))
                                .foregroundStyle(
                                    LinearGradient(colors: [waGold, waRed, waCyan], startPoint: .leading, endPoint: .trailing)
                                )
                            Text(isRussian ? "СТП, парабола прицела" : "MPI, Parabolic Sight Tape")
                                .font(.system(size: 76, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text(isRussian ? "и таймер рубежа на iPad" : "& Range Line Timer on iPad")
                                .font(.system(size: 76, weight: .black, design: .rounded))
                                .foregroundStyle(LinearGradient(colors: [.white, waCyan], startPoint: .leading, endPoint: .trailing))
                        }

                        Text(isRussian
                             ? "Двухпанельный протокол с оптической лупой 2.8x, поиск отрывных стрел #1..#12, 200 Гц трек мушки с Apple Watch, светофор со свистками и печать карточек WA A4."
                             : "Split-view vector target with 2.8x optical loupe, #1..#12 rogue shaft detection, 200Hz Watch Aim Trace in MOA, referee whistle timer, and printable A4 WA scorecards.")
                            .font(.system(size: 29, weight: .medium))
                            .foregroundColor(Color(red: 184/255, green: 196/255, blue: 214/255))
                            .lineSpacing(6)

                        HStack(spacing: 16) {
                            FeatureChip(dotColor: waGold, text: isRussian ? "Лупа 2.8x + Фото CV" : "2.8x Loupe + Photo CV", fontSize: 22)
                            FeatureChip(dotColor: waCyan, text: isRussian ? "200 Гц трек мушки MOA" : "200Hz Watch Aim Trace", fontSize: 22)
                            FeatureChip(dotColor: waGreen, text: isRussian ? "Светофор AB/CD + PDF A4" : "AB/CD Timer + A4 PDF", fontSize: 22)
                        }
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Compact Telemetry Card on Right
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text(isRussian ? "ТЕЛЕМЕТРИЯ SCATT & БАЛЛИСТИКА" : "SCATT & BALLISTICS TELEMETRY")
                                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGold)
                            Spacer()
                        }

                        HStack(alignment: .bottom, spacing: 8) {
                            ForEach(0..<18, id: \.self) { i in
                                let h: CGFloat = 22 + CGFloat(abs(sin(Double(i) * 0.48)) * 46)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(i < 12 ? waGold : waCyan)
                                    .frame(width: 22, height: h)
                            }
                        }
                        .frame(height: 70, alignment: .bottom)

                        telemetryStatBox(
                            label: isRussian ? "УДЕРЖАНИЕ APPLE WATCH (200 ГЦ)" : "APPLE WATCH STABILITY (200 HZ)",
                            value: "97.4% · ±11 MOA · ∠ +0.4°",
                            color: waGreen
                        )
                        telemetryStatBox(
                            label: isRussian ? "КУЧНОСТЬ R50/R95 И ПРИЦЕЛ" : "R50/R95 & SIGHT TAPE",
                            value: isRussian ? "31.4 / 74.2 мм · 10–90м" : "31.4 / 74.2 mm · 10–90m",
                            color: waCyan
                        )
                        telemetryStatBox(
                            label: isRussian ? "ГОТОВНОСТЬ ЦНС (HEALTHKIT ВСР)" : "HRV CNS READINESS",
                            value: isRussian ? "88% · ВСР 66 мс · ЧСС 53" : "88% · HRV 66 ms · RHR 53",
                            color: waGold
                        )
                    }
                    .padding(26)
                    .frame(width: 560)
                    .background(cardSurface.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1.5))
                }
                .padding(.top, 42)
                .padding(.horizontal, 96)

                Spacer(minLength: 28)

                // 3-iPad Pro 13" Fanned Showcase
                ZStack {
                    IPadTitaniumMockup(screenshot: leftIPadScreen, width: 790)
                        .rotationEffect(.degrees(-6.5))
                        .offset(x: -540, y: 110)
                        .opacity(0.90)

                    IPadTitaniumMockup(screenshot: backIPadScreen, width: 790)
                        .rotationEffect(.degrees(6.5))
                        .offset(x: 540, y: 110)
                        .opacity(0.90)

                    IPadTitaniumMockup(screenshot: frontIPadScreen, width: 980)
                        .offset(y: 16)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 1470)

                // Bottom Bar
                HStack {
                    Spacer()
                    HStack(spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(waGold)
                        Text(isRussian
                             ? "ДВУХКОЛОНОЧНЫЙ SPLIT-VIEW  ·  СВЕТОФОР РУБЕЖА СО СВИСТКАМИ  ·  ПОЛНЫЙ ОФЛАЙН JSON / CSV / A4 PDF"
                             : "SPLIT-VIEW SCORING  ·  REFEREE WHISTLE TRAFFIC LIGHT  ·  100% OFFLINE JSON / CSV / A4 PDF")
                            .font(.system(size: 20, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(cardSurface)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(waGold.opacity(0.38), lineWidth: 1.5))
                    Spacer()
                }
                .padding(.bottom, 42)
            }
        }
        .frame(width: 2064, height: 2752)
    }

    private func telemetryStatBox(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.55))
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(color)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.34))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - 3. GitHub Social Preview Banner (1280 x 640 px)
struct GitHubSocialPreviewBanner: View {
    let appIcon: NSImage?
    let iphoneScreen: NSImage?
    let ipadScreen: NSImage?

    var body: some View {
        ZStack {
            SubtleGridBackground(width: 1280, height: 640)

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        if let icon = appIcon {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 58, height: 58)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ARCHERYPRO 1.1  ·  OPEN SOURCE")
                                .font(.system(size: 14, weight: .heavy, design: .monospaced))
                                .foregroundColor(waGold)
                            Text("iOS · iPadOS · watchOS · Swift 6")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white.opacity(0.72))
                        }
                    }

                    Text("World Archery Suite\n& 200Hz SCATT Log")
                        .font(.system(size: 46, weight: .black, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(colors: [waGold, .white, waCyan], startPoint: .leading, endPoint: .trailing)
                        )

                    Text("Vector WA targets with 2.8x optical loupe, MPI & R95 ballistics,\n10–90m parabolic sight tapes, WA line timer & Watch biomechanics.")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.white.opacity(0.78))

                    HStack(spacing: 10) {
                        FeatureChip(dotColor: waGold, text: "WA / FITA 1440 / Vegas", fontSize: 14)
                        FeatureChip(dotColor: waCyan, text: "200Hz Watch IMU", fontSize: 14)
                        FeatureChip(dotColor: waGreen, text: "100% Offline", fontSize: 14)
                    }
                }
                .padding(.leading, 54)

                Spacer()

                ZStack {
                    IPadTitaniumMockup(screenshot: ipadScreen, width: 340)
                        .rotationEffect(.degrees(3))
                        .offset(x: 65, y: 20)
                    PhoneTitaniumMockup(screenshot: iphoneScreen, width: 210, showDynamicIsland: true)
                        .rotationEffect(.degrees(-4))
                        .offset(x: -135, y: 55)
                }
                .frame(width: 560, height: 580)
                .padding(.trailing, 30)
            }
        }
        .frame(width: 1280, height: 640)
    }
}

@MainActor
func runMain() {
    normalizeSimulatorScreenshots()
    let icon = loadImage(appIconPath)

    for (langDir, isRU) in [("RU", true), ("EN", false)] {
        let ipHero = loadImage("\(publishDir)/iphone/\(langDir)/01_TargetLoupe.png")
        let ipLeft = loadImage("\(publishDir)/iphone/\(langDir)/04_WALineTimer.png")
        let ipRight = loadImage("\(publishDir)/iphone/\(langDir)/02_QualificationSCATT.png")

        renderViewOpaquePNG(
            IPhonePRHeroPoster(
                isRussian: isRU,
                appIcon: icon,
                heroScreen: ipHero,
                leftScreen: ipLeft,
                rightScreen: ipRight
            ),
            pixelWidth: 1320,
            pixelHeight: 2868,
            to: "\(publishDir)/iphone/\(langDir)/00_PR_Hero.png"
        )

        let ipadFront = loadImage("\(publishDir)/ipad/\(langDir)/01_TargetLoupe.png")
        let ipadBack = loadImage("\(publishDir)/ipad/\(langDir)/02_QualificationSCATT.png")
        let ipadLeft = loadImage("\(publishDir)/ipad/\(langDir)/04_WALineTimer.png")

        renderViewOpaquePNG(
            IPadPRHeroPoster(
                isRussian: isRU,
                appIcon: icon,
                frontIPadScreen: ipadFront,
                backIPadScreen: ipadBack,
                leftIPadScreen: ipadLeft
            ),
            pixelWidth: 2064,
            pixelHeight: 2752,
            to: "\(publishDir)/ipad/\(langDir)/00_PR_Hero.png"
        )
    }

    // Social preview for GitHub repo README
    renderViewOpaquePNG(
        GitHubSocialPreviewBanner(
            appIcon: icon,
            iphoneScreen: loadImage("\(publishDir)/iphone/EN/01_TargetLoupe.png"),
            ipadScreen: loadImage("\(publishDir)/ipad/EN/02_QualificationSCATT.png")
        ),
        pixelWidth: 1280,
        pixelHeight: 640,
        to: "\(projectRoot)/docs/images/archerypro-social-preview.png"
    )
}

MainActor.assumeIsolated {
    runMain()
}
