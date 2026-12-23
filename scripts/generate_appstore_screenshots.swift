import Foundation
import AppKit
import CoreGraphics

let fileManager = FileManager.default
let baseDir = "/Users/kirill/Documents/projects/archery/AppStoreMaterials/Screenshots"
let ruIphoneDir = "\(baseDir)/RU/iPhone_6.7"
let ruWatchDir = "\(baseDir)/RU/Watch_46mm"
let enIphoneDir = "\(baseDir)/EN/iPhone_6.7"
let enWatchDir = "\(baseDir)/EN/Watch_46mm"

for dir in [ruIphoneDir, ruWatchDir, enIphoneDir, enWatchDir] {
    try? fileManager.createDirectory(atPath: dir, withIntermediateDirectories: true)
}

let bgDark = NSColor(red: 10/255, green: 13/255, blue: 20/255, alpha: 1.0)
let cyanColor = NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 1.0)
let redColor = NSColor(red: 255/255, green: 59/255, blue: 48/255, alpha: 1.0)
let goldColor = NSColor(red: 255/255, green: 204/255, blue: 0/255, alpha: 1.0)
let cardBg = NSColor(red: 22/255, green: 28/255, blue: 40/255, alpha: 0.85)

func savePNG(image: NSImage, path: String) {
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        return
    }
    try? pngData.write(to: URL(fileURLWithPath: path))
}

// iPhone 1290x2796
func renderIPhoneScreenshot(
    title: String,
    subtitle: String,
    badgeText: String,
    contentRenderer: (CGContext, CGRect) -> Void,
    outputPath: String
) {
    let width: CGFloat = 1290
    let height: CGFloat = 2796
    let size = NSSize(width: width, height: height)
    let image = NSImage(size: size)
    
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(red: 14/255, green: 18/255, blue: 28/255, alpha: 1.0).cgColor,
        NSColor(red: 8/255, green: 10/255, blue: 15/255, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(gradient, start: CGPoint(x: width/2, y: height), end: CGPoint(x: width/2, y: 0), options: [])
    }
    
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    let cyanGlow = NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 0.18).cgColor
    ctx.setFillColor(cyanGlow)
    ctx.fillEllipse(in: CGRect(x: 100, y: height - 600, width: 700, height: 700))
    
    let goldGlow = NSColor(red: 255/255, green: 204/255, blue: 0/255, alpha: 0.14).cgColor
    ctx.setFillColor(goldGlow)
    ctx.fillEllipse(in: CGRect(x: width - 800, y: 400, width: 800, height: 800))
    ctx.restoreGState()
    
    let badgeRect = CGRect(x: (width - 460) / 2, y: height - 240, width: 460, height: 64)
    let badgePath = NSBezierPath(roundedRect: badgeRect, xRadius: 32, yRadius: 32)
    NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 0.12).setFill()
    badgePath.fill()
    cyanColor.withAlphaComponent(0.4).setStroke()
    badgePath.lineWidth = 2
    badgePath.stroke()
    
    let badgeAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 26, weight: .bold),
        .foregroundColor: cyanColor
    ]
    let badgeStr = NSAttributedString(string: "🎯 \(badgeText.uppercased())", attributes: badgeAttrs)
    let bSize = badgeStr.size()
    badgeStr.draw(at: NSPoint(x: (width - bSize.width) / 2, y: height - 222))
    
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 76, weight: .heavy),
        .foregroundColor: NSColor.white
    ]
    let titleStr = NSAttributedString(string: title, attributes: titleAttrs)
    let tSize = titleStr.size()
    titleStr.draw(at: NSPoint(x: (width - tSize.width) / 2, y: height - 370))
    
    let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 38, weight: .medium),
        .foregroundColor: NSColor(red: 160/255, green: 174/255, blue: 192/255, alpha: 1.0)
    ]
    let subStr = NSAttributedString(string: subtitle, attributes: subAttrs)
    let sSize = subStr.size()
    subStr.draw(at: NSPoint(x: (width - sSize.width) / 2, y: height - 440))
    
    let phoneWidth: CGFloat = 1040
    let phoneHeight: CGFloat = 2140
    let phoneX: CGFloat = (width - phoneWidth) / 2
    let phoneY: CGFloat = 60
    let phoneRect = CGRect(x: phoneX, y: phoneY, width: phoneWidth, height: phoneHeight)
    
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 60, color: NSColor.black.withAlphaComponent(0.85).cgColor)
    let outerPath = NSBezierPath(roundedRect: phoneRect, xRadius: 84, yRadius: 84)
    NSColor(red: 28/255, green: 34/255, blue: 48/255, alpha: 1.0).setFill()
    outerPath.fill()
    ctx.restoreGState()
    
    NSColor(red: 255/255, green: 255/255, blue: 255/255, alpha: 0.15).setStroke()
    outerPath.lineWidth = 4
    outerPath.stroke()
    
    let screenInset: CGFloat = 20
    let screenRect = phoneRect.insetBy(dx: screenInset, dy: screenInset)
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 70, yRadius: 70)
    NSColor(red: 10/255, green: 13/255, blue: 20/255, alpha: 1.0).setFill()
    screenPath.fill()
    
    let islandWidth: CGFloat = 280
    let islandHeight: CGFloat = 64
    let islandRect = CGRect(x: (width - islandWidth) / 2, y: screenRect.maxY - 84, width: islandWidth, height: islandHeight)
    let islandPath = NSBezierPath(roundedRect: islandRect, xRadius: 32, yRadius: 32)
    NSColor.black.setFill()
    islandPath.fill()
    
    ctx.saveGState()
    let clipPath = NSBezierPath(roundedRect: screenRect, xRadius: 70, yRadius: 70)
    clipPath.addClip()
    contentRenderer(ctx, screenRect)
    ctx.restoreGState()
    
    image.unlockFocus()
    savePNG(image: image, path: outputPath)
}

// Watch 416x496
func renderWatchScreenshot(
    timeStr: String,
    title: String,
    contentRenderer: (CGContext, CGRect) -> Void,
    outputPath: String
) {
    let width: CGFloat = 416
    let height: CGFloat = 496
    let size = NSSize(width: width, height: height)
    let image = NSImage(size: size)
    
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    
    let timeAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 18, weight: .bold),
        .foregroundColor: NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 1.0)
    ]
    let tStr = NSAttributedString(string: timeStr, attributes: timeAttrs)
    tStr.draw(at: NSPoint(x: 28, y: height - 42))
    
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 17, weight: .bold),
        .foregroundColor: NSColor.white
    ]
    let titStr = NSAttributedString(string: title, attributes: titleAttrs)
    let titSize = titStr.size()
    titStr.draw(at: NSPoint(x: (width - titSize.width) / 2, y: height - 42))
    
    let logoRect = CGRect(x: width - 50, y: height - 44, width: 22, height: 22)
    let logoPath = NSBezierPath(roundedRect: logoRect, xRadius: 6, yRadius: 6)
    NSColor(red: 14/255, green: 18/255, blue: 26/255, alpha: 1.0).setFill()
    logoPath.fill()
    cyanColor.setStroke()
    logoPath.lineWidth = 1.5
    logoPath.stroke()
    
    let contentRect = CGRect(x: 18, y: 16, width: width - 36, height: height - 70)
    contentRenderer(ctx, contentRect)
    
    image.unlockFocus()
    savePNG(image: image, path: outputPath)
}

func drawWA122Target(ctx: CGContext, center: CGPoint, radius: CGFloat) {
    let rings = [
        (1.00, NSColor.white, NSColor.black),
        (0.90, NSColor.white, NSColor.black),
        (0.80, NSColor(red: 30/255, green: 41/255, blue: 59/255, alpha: 1), NSColor.black),
        (0.70, NSColor(red: 30/255, green: 41/255, blue: 59/255, alpha: 1), NSColor.black),
        (0.60, NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 1), NSColor.black),
        (0.50, NSColor(red: 0/255, green: 210/255, blue: 255/255, alpha: 1), NSColor.black),
        (0.40, NSColor(red: 255/255, green: 59/255, blue: 48/255, alpha: 1), NSColor.black),
        (0.30, NSColor(red: 255/255, green: 59/255, blue: 48/255, alpha: 1), NSColor.black),
        (0.20, NSColor(red: 255/255, green: 204/255, blue: 0/255, alpha: 1), NSColor(red: 180/255, green: 130/255, blue: 0, alpha: 1)),
        (0.10, NSColor(red: 255/255, green: 204/255, blue: 0/255, alpha: 1), NSColor(red: 180/255, green: 130/255, blue: 0, alpha: 1)),
        (0.05, NSColor(red: 245/255, green: 158/255, blue: 11/255, alpha: 1), NSColor(red: 180/255, green: 130/255, blue: 0, alpha: 1))
    ]
    for (ratio, fill, stroke) in rings {
        let r = radius * CGFloat(ratio)
        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        ctx.setFillColor(fill.cgColor)
        ctx.fillEllipse(in: rect)
        ctx.setStrokeColor(stroke.cgColor)
        ctx.setLineWidth(2)
        ctx.strokeEllipse(in: rect)
    }
}

func drawArrowHole(ctx: CGContext, center: CGPoint, score: String) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 2, height: -3), blur: 6, color: NSColor.black.cgColor)
    ctx.setFillColor(NSColor(red: 15/255, green: 23/255, blue: 42/255, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: center.x - 14, y: center.y - 14, width: 28, height: 28))
    let isGold = score == "X" || score == "10"
    ctx.setStrokeColor(isGold ? goldColor.cgColor : redColor.cgColor)
    ctx.setLineWidth(4)
    ctx.strokeEllipse(in: CGRect(x: center.x - 14, y: center.y - 14, width: 28, height: 28))
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillEllipse(in: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8))
    ctx.restoreGState()
}

// ---------------------------------------------------------
// RUSSIAN SCREENSHOTS
// ---------------------------------------------------------

// 1. Target & Loupe (RU)
renderIPhoneScreenshot(
    title: "Векторная мишень",
    subtitle: "Точное позиционирование с лупой 2.8x",
    badgeText: "ArcheryPro • iOS 17",
    contentRenderer: { ctx, rect in
        let targetCenter = CGPoint(x: rect.midX, y: rect.midY + 120)
        drawWA122Target(ctx: ctx, center: targetCenter, radius: 420)
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x + 18, y: targetCenter.y - 12), score: "X")
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x - 36, y: targetCenter.y + 20), score: "10")
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x + 64, y: targetCenter.y + 48), score: "9")
        
        let loupeCenter = CGPoint(x: targetCenter.x + 140, y: targetCenter.y + 160)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: NSColor.black.cgColor)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: loupeCenter.x - 150, y: loupeCenter.y - 150, width: 300, height: 300))
        ctx.restoreGState()
        
        goldColor.setStroke()
        let lPath = NSBezierPath(ovalIn: CGRect(x: loupeCenter.x - 150, y: loupeCenter.y - 150, width: 300, height: 300))
        lPath.lineWidth = 6
        lPath.stroke()
        
        ctx.saveGState()
        lPath.addClip()
        drawWA122Target(ctx: ctx, center: CGPoint(x: loupeCenter.x - 40, y: loupeCenter.y - 30), radius: 680)
        drawArrowHole(ctx: ctx, center: loupeCenter, score: "X")
        ctx.restoreGState()
        
        let bRect = CGRect(x: loupeCenter.x - 60, y: loupeCenter.y - 140, width: 120, height: 38)
        let bPath = NSBezierPath(roundedRect: bRect, xRadius: 19, yRadius: 19)
        goldColor.setFill()
        bPath.fill()
        let bStr = NSAttributedString(string: "2.8x MAG", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 18, weight: .heavy), .foregroundColor: NSColor.black])
        let bs = bStr.size()
        bStr.draw(at: NSPoint(x: bRect.midX - bs.width/2, y: bRect.midY - bs.height/2))
        
        let barRect = CGRect(x: rect.minX + 40, y: rect.minY + 80, width: rect.width - 80, height: 160)
        let barPath = NSBezierPath(roundedRect: barRect, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        barPath.fill()
        
        let scStr = NSAttributedString(string: "Серия 6:  29 / 30", attributes: [.font: NSFont.systemFont(ofSize: 34, weight: .bold), .foregroundColor: NSColor.white])
        scStr.draw(at: NSPoint(x: barRect.minX + 36, y: barRect.maxY - 60))
        
        let pills = ["X", "10", "9", "—", "—", "—"]
        for (i, p) in pills.enumerated() {
            let px = barRect.minX + 36 + CGFloat(i * 90)
            let py = barRect.minY + 28
            let pr = CGRect(x: px, y: py, width: 72, height: 56)
            let pp = NSBezierPath(roundedRect: pr, xRadius: 14, yRadius: 14)
            if p == "X" || p == "10" { goldColor.setFill() }
            else if p == "9" { redColor.setFill() }
            else { NSColor.white.withAlphaComponent(0.08).setFill() }
            pp.fill()
            let pStr = NSAttributedString(string: p, attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .heavy), .foregroundColor: p == "9" ? NSColor.white : (p == "—" ? NSColor.gray : NSColor.black)])
            let ps = pStr.size()
            pStr.draw(at: NSPoint(x: pr.midX - ps.width/2, y: pr.midY - ps.height/2))
        }
    },
    outputPath: "\(ruIphoneDir)/01_ru_target_loupe.png"
)

// 2. Analytics & Ballistics (RU)
renderIPhoneScreenshot(
    title: "СТП и кучность",
    subtitle: "Автоматический расчет и подсказки прицела",
    badgeText: "Баллистика СТП • Точность 0.01 мм",
    contentRenderer: { ctx, rect in
        let targetCenter = CGPoint(x: rect.midX, y: rect.midY + 240)
        drawWA122Target(ctx: ctx, center: targetCenter, radius: 360)
        
        ctx.saveGState()
        cyanColor.withAlphaComponent(0.25).setFill()
        cyanColor.setStroke()
        let elRect = CGRect(x: targetCenter.x - 70, y: targetCenter.y - 50, width: 140, height: 100)
        let elPath = NSBezierPath(ovalIn: elRect)
        elPath.lineWidth = 4
        let dashes: [CGFloat] = [8, 4]
        elPath.setLineDash(dashes, count: 2, phase: 0)
        elPath.fill()
        elPath.stroke()
        
        goldColor.setStroke()
        let cPath = NSBezierPath()
        cPath.move(to: NSPoint(x: targetCenter.x - 24, y: targetCenter.y))
        cPath.line(to: NSPoint(x: targetCenter.x + 24, y: targetCenter.y))
        cPath.move(to: NSPoint(x: targetCenter.x, y: targetCenter.y - 24))
        cPath.line(to: NSPoint(x: targetCenter.x, y: targetCenter.y + 24))
        cPath.lineWidth = 5
        cPath.stroke()
        ctx.restoreGState()
        
        let card1 = CGRect(x: rect.minX + 40, y: rect.minY + 360, width: rect.width - 80, height: 180)
        let cp1 = NSBezierPath(roundedRect: card1, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        cp1.fill()
        
        let m1 = NSAttributedString(string: "СТП СМЕЩЕНИЕ:", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor.gray])
        m1.draw(at: NSPoint(x: card1.minX + 36, y: card1.maxY - 50))
        let v1 = NSAttributedString(string: "+1.2 мм,  -0.6 мм (X-Ring)", attributes: [.font: NSFont.systemFont(ofSize: 34, weight: .heavy), .foregroundColor: cyanColor])
        v1.draw(at: NSPoint(x: card1.minX + 36, y: card1.minY + 40))
        
        let card2 = CGRect(x: rect.minX + 40, y: rect.minY + 120, width: rect.width - 80, height: 200)
        let cp2 = NSBezierPath(roundedRect: card2, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        cp2.fill()
        
        let m2 = NSAttributedString(string: "🎯 КОРРЕКЦИЯ ПРИЦЕЛА (70м):", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold), .foregroundColor: goldColor])
        m2.draw(at: NSPoint(x: card2.minX + 36, y: card2.maxY - 55))
        let v2 = NSAttributedString(string: "← Влево 1.5 клика\n↓ Вниз 1.0 клик", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        v2.draw(at: NSPoint(x: card2.minX + 36, y: card2.minY + 30))
    },
    outputPath: "\(ruIphoneDir)/02_ru_analytics_stp.png"
)

// 3. Training Diary & Inventory (RU)
renderIPhoneScreenshot(
    title: "Дневник и инвентарь",
    subtitle: "Учет настрела стрел и архив серий",
    badgeText: "SwiftData • iCloud Синхронизация",
    contentRenderer: { ctx, rect in
        let c1 = CGRect(x: rect.minX + 40, y: rect.maxY - 460, width: rect.width - 80, height: 220)
        let p1 = NSBezierPath(roundedRect: c1, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p1.fill()
        let t1 = NSAttributedString(string: "70m Recurve Qualification", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t1.draw(at: NSPoint(x: c1.minX + 36, y: c1.maxY - 60))
        let s1 = NSAttributedString(string: "36 стрел • 12 серий • СТП: +0.4 мм", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: NSColor.gray])
        s1.draw(at: NSPoint(x: c1.minX + 36, y: c1.minY + 70))
        let sc1 = NSAttributedString(string: "342 / 360", attributes: [.font: NSFont.systemFont(ofSize: 36, weight: .heavy), .foregroundColor: goldColor])
        sc1.draw(at: NSPoint(x: c1.maxX - 240, y: c1.minY + 35))
        
        let c2 = CGRect(x: rect.minX + 40, y: rect.maxY - 720, width: rect.width - 80, height: 220)
        let p2 = NSBezierPath(roundedRect: c2, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p2.fill()
        let t2 = NSAttributedString(string: "Hoyt Formula XD (44#)", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t2.draw(at: NSPoint(x: c2.minX + 36, y: c2.maxY - 60))
        let s2 = NSAttributedString(string: "Плечи Velos • Настрел: 1,840 выстрелов", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: cyanColor])
        s2.draw(at: NSPoint(x: c2.minX + 36, y: c2.minY + 50))
        
        let c3 = CGRect(x: rect.minX + 40, y: rect.maxY - 980, width: rect.width - 80, height: 220)
        let p3 = NSBezierPath(roundedRect: c3, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p3.fill()
        let t3 = NSAttributedString(string: "Easton X10 500 Spine", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t3.draw(at: NSPoint(x: c3.minX + 36, y: c3.maxY - 60))
        let s3 = NSAttributedString(string: "Комплект 12 шт • Наконечник 120gr", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: NSColor.gray])
        s3.draw(at: NSPoint(x: c3.minX + 36, y: c3.minY + 50))
    },
    outputPath: "\(ruIphoneDir)/03_ru_diary_inventory.png"
)

// 4. Range Map (RU)
renderIPhoneScreenshot(
    title: "Карта тиров",
    subtitle: "Поиск открытых и закрытых площадок",
    badgeText: "Геолокация • Каталог стрельбищ",
    contentRenderer: { ctx, rect in
        let mapRect = CGRect(x: rect.minX + 40, y: rect.minY + 280, width: rect.width - 80, height: 800)
        let mp = NSBezierPath(roundedRect: mapRect, xRadius: 28, yRadius: 28)
        NSColor(red: 18/255, green: 24/255, blue: 36/255, alpha: 1).setFill()
        mp.fill()
        
        // Pins on map
        let pins = [
            (mapRect.minX + 220, mapRect.minY + 300, "Олимпийский Центр (70м)"),
            (mapRect.minX + 540, mapRect.minY + 540, "Лукодром Динамо (18м/50м)"),
            (mapRect.minX + 380, mapRect.minY + 180, "Тир Стрелец (18м)")
        ]
        for (px, py, name) in pins {
            ctx.setFillColor(redColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: px - 16, y: py - 16, width: 32, height: 32))
            let pStr = NSAttributedString(string: name, attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor.white])
            pStr.draw(at: NSPoint(x: px + 24, y: py - 12))
        }
        
        let c1 = CGRect(x: rect.minX + 40, y: rect.minY + 80, width: rect.width - 80, height: 160)
        let p1 = NSBezierPath(roundedRect: c1, xRadius: 24, yRadius: 24)
        cardBg.setFill()
        p1.fill()
        let t1 = NSAttributedString(string: "Олимпийский Центр Лучничества", attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .bold), .foregroundColor: goldColor])
        t1.draw(at: NSPoint(x: c1.minX + 36, y: c1.maxY - 55))
        let s1 = NSAttributedString(string: "📍 18м, 30м, 50м, 70м • Ветер 2 м/с • 22°C", attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .medium), .foregroundColor: NSColor.gray])
        s1.draw(at: NSPoint(x: c1.minX + 36, y: c1.minY + 35))
    },
    outputPath: "\(ruIphoneDir)/04_ru_range_map.png"
)

// ---------------------------------------------------------
// ENGLISH SCREENSHOTS
// ---------------------------------------------------------

renderIPhoneScreenshot(
    title: "Vector Target Face",
    subtitle: "Sub-millimeter precision with 2.8x loupe",
    badgeText: "ArcheryPro • iOS 17",
    contentRenderer: { ctx, rect in
        let targetCenter = CGPoint(x: rect.midX, y: rect.midY + 120)
        drawWA122Target(ctx: ctx, center: targetCenter, radius: 420)
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x + 18, y: targetCenter.y - 12), score: "X")
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x - 36, y: targetCenter.y + 20), score: "10")
        drawArrowHole(ctx: ctx, center: CGPoint(x: targetCenter.x + 64, y: targetCenter.y + 48), score: "9")
        
        let loupeCenter = CGPoint(x: targetCenter.x + 140, y: targetCenter.y + 160)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: NSColor.black.cgColor)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: loupeCenter.x - 150, y: loupeCenter.y - 150, width: 300, height: 300))
        ctx.restoreGState()
        
        goldColor.setStroke()
        let lPath = NSBezierPath(ovalIn: CGRect(x: loupeCenter.x - 150, y: loupeCenter.y - 150, width: 300, height: 300))
        lPath.lineWidth = 6
        lPath.stroke()
        
        ctx.saveGState()
        lPath.addClip()
        drawWA122Target(ctx: ctx, center: CGPoint(x: loupeCenter.x - 40, y: loupeCenter.y - 30), radius: 680)
        drawArrowHole(ctx: ctx, center: loupeCenter, score: "X")
        ctx.restoreGState()
        
        let bRect = CGRect(x: loupeCenter.x - 60, y: loupeCenter.y - 140, width: 120, height: 38)
        let bPath = NSBezierPath(roundedRect: bRect, xRadius: 19, yRadius: 19)
        goldColor.setFill()
        bPath.fill()
        let bStr = NSAttributedString(string: "2.8x MAG", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 18, weight: .heavy), .foregroundColor: NSColor.black])
        let bs = bStr.size()
        bStr.draw(at: NSPoint(x: bRect.midX - bs.width/2, y: bRect.midY - bs.height/2))
        
        let barRect = CGRect(x: rect.minX + 40, y: rect.minY + 80, width: rect.width - 80, height: 160)
        let barPath = NSBezierPath(roundedRect: barRect, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        barPath.fill()
        
        let scStr = NSAttributedString(string: "End #6:  29 / 30", attributes: [.font: NSFont.systemFont(ofSize: 34, weight: .bold), .foregroundColor: NSColor.white])
        scStr.draw(at: NSPoint(x: barRect.minX + 36, y: barRect.maxY - 60))
        
        let pills = ["X", "10", "9", "—", "—", "—"]
        for (i, p) in pills.enumerated() {
            let px = barRect.minX + 36 + CGFloat(i * 90)
            let py = barRect.minY + 28
            let pr = CGRect(x: px, y: py, width: 72, height: 56)
            let pp = NSBezierPath(roundedRect: pr, xRadius: 14, yRadius: 14)
            if p == "X" || p == "10" { goldColor.setFill() }
            else if p == "9" { redColor.setFill() }
            else { NSColor.white.withAlphaComponent(0.08).setFill() }
            pp.fill()
            let pStr = NSAttributedString(string: p, attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .heavy), .foregroundColor: p == "9" ? NSColor.white : (p == "—" ? NSColor.gray : NSColor.black)])
            let ps = pStr.size()
            pStr.draw(at: NSPoint(x: pr.midX - ps.width/2, y: pr.midY - ps.height/2))
        }
    },
    outputPath: "\(enIphoneDir)/01_en_target_loupe.png"
)

renderIPhoneScreenshot(
    title: "MPI & Ballistics",
    subtitle: "Auto mean point of impact and sight clicks",
    badgeText: "Ballistics Analytics • 0.01 mm Resolution",
    contentRenderer: { ctx, rect in
        let targetCenter = CGPoint(x: rect.midX, y: rect.midY + 240)
        drawWA122Target(ctx: ctx, center: targetCenter, radius: 360)
        
        ctx.saveGState()
        cyanColor.withAlphaComponent(0.25).setFill()
        cyanColor.setStroke()
        let elRect = CGRect(x: targetCenter.x - 70, y: targetCenter.y - 50, width: 140, height: 100)
        let elPath = NSBezierPath(ovalIn: elRect)
        elPath.lineWidth = 4
        let dashes: [CGFloat] = [8, 4]
        elPath.setLineDash(dashes, count: 2, phase: 0)
        elPath.fill()
        elPath.stroke()
        
        goldColor.setStroke()
        let cPath = NSBezierPath()
        cPath.move(to: NSPoint(x: targetCenter.x - 24, y: targetCenter.y))
        cPath.line(to: NSPoint(x: targetCenter.x + 24, y: targetCenter.y))
        cPath.move(to: NSPoint(x: targetCenter.x, y: targetCenter.y - 24))
        cPath.line(to: NSPoint(x: targetCenter.x, y: targetCenter.y + 24))
        cPath.lineWidth = 5
        cPath.stroke()
        ctx.restoreGState()
        
        let card1 = CGRect(x: rect.minX + 40, y: rect.minY + 360, width: rect.width - 80, height: 180)
        let cp1 = NSBezierPath(roundedRect: card1, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        cp1.fill()
        
        let m1 = NSAttributedString(string: "MEAN POINT OF IMPACT (MPI):", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor.gray])
        m1.draw(at: NSPoint(x: card1.minX + 36, y: card1.maxY - 50))
        let v1 = NSAttributedString(string: "+1.2 mm,  -0.6 mm (X-Ring)", attributes: [.font: NSFont.systemFont(ofSize: 34, weight: .heavy), .foregroundColor: cyanColor])
        v1.draw(at: NSPoint(x: card1.minX + 36, y: card1.minY + 40))
        
        let card2 = CGRect(x: rect.minX + 40, y: rect.minY + 120, width: rect.width - 80, height: 200)
        let cp2 = NSBezierPath(roundedRect: card2, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        cp2.fill()
        
        let m2 = NSAttributedString(string: "🎯 SIGHT RECOMMENDATION (70m):", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 22, weight: .bold), .foregroundColor: goldColor])
        m2.draw(at: NSPoint(x: card2.minX + 36, y: card2.maxY - 55))
        let v2 = NSAttributedString(string: "← Left 1.5 clicks\n↓ Down 1.0 click", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        v2.draw(at: NSPoint(x: card2.minX + 36, y: card2.minY + 30))
    },
    outputPath: "\(enIphoneDir)/02_en_analytics_mpi.png"
)

renderIPhoneScreenshot(
    title: "Training Log & Gear",
    subtitle: "Shot counts, arrow wear, and sight marks",
    badgeText: "SwiftData • iCloud Sync",
    contentRenderer: { ctx, rect in
        let c1 = CGRect(x: rect.minX + 40, y: rect.maxY - 460, width: rect.width - 80, height: 220)
        let p1 = NSBezierPath(roundedRect: c1, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p1.fill()
        let t1 = NSAttributedString(string: "70m Recurve Qualification", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t1.draw(at: NSPoint(x: c1.minX + 36, y: c1.maxY - 60))
        let s1 = NSAttributedString(string: "36 arrows • 12 ends • MPI: +0.4 mm", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: NSColor.gray])
        s1.draw(at: NSPoint(x: c1.minX + 36, y: c1.minY + 70))
        let sc1 = NSAttributedString(string: "342 / 360", attributes: [.font: NSFont.systemFont(ofSize: 36, weight: .heavy), .foregroundColor: goldColor])
        sc1.draw(at: NSPoint(x: c1.maxX - 240, y: c1.minY + 35))
        
        let c2 = CGRect(x: rect.minX + 40, y: rect.maxY - 720, width: rect.width - 80, height: 220)
        let p2 = NSBezierPath(roundedRect: c2, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p2.fill()
        let t2 = NSAttributedString(string: "Hoyt Formula XD (44#)", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t2.draw(at: NSPoint(x: c2.minX + 36, y: c2.maxY - 60))
        let s2 = NSAttributedString(string: "Velos Limbs • Shot Count: 1,840", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: cyanColor])
        s2.draw(at: NSPoint(x: c2.minX + 36, y: c2.minY + 50))
        
        let c3 = CGRect(x: rect.minX + 40, y: rect.maxY - 980, width: rect.width - 80, height: 220)
        let p3 = NSBezierPath(roundedRect: c3, xRadius: 28, yRadius: 28)
        cardBg.setFill()
        p3.fill()
        let t3 = NSAttributedString(string: "Easton X10 500 Spine", attributes: [.font: NSFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: NSColor.white])
        t3.draw(at: NSPoint(x: c3.minX + 36, y: c3.maxY - 60))
        let s3 = NSAttributedString(string: "12-Arrow Set • 120gr Tool Steel Points", attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: NSColor.gray])
        s3.draw(at: NSPoint(x: c3.minX + 36, y: c3.minY + 50))
    },
    outputPath: "\(enIphoneDir)/03_en_diary_inventory.png"
)

renderIPhoneScreenshot(
    title: "Archery Range Map",
    subtitle: "Indoor and outdoor venue directory",
    badgeText: "Location Services • Range Catalog",
    contentRenderer: { ctx, rect in
        let mapRect = CGRect(x: rect.minX + 40, y: rect.minY + 280, width: rect.width - 80, height: 800)
        let mp = NSBezierPath(roundedRect: mapRect, xRadius: 28, yRadius: 28)
        NSColor(red: 18/255, green: 24/255, blue: 36/255, alpha: 1).setFill()
        mp.fill()
        
        let pins = [
            (mapRect.minX + 220, mapRect.minY + 300, "Olympic Archery Range (70m)"),
            (mapRect.minX + 540, mapRect.minY + 540, "National Training Center (18m/50m)"),
            (mapRect.minX + 380, mapRect.minY + 180, "Indoor Archery Club (18m)")
        ]
        for (px, py, name) in pins {
            ctx.setFillColor(redColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: px - 16, y: py - 16, width: 32, height: 32))
            let pStr = NSAttributedString(string: name, attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor.white])
            pStr.draw(at: NSPoint(x: px + 24, y: py - 12))
        }
        
        let c1 = CGRect(x: rect.minX + 40, y: rect.minY + 80, width: rect.width - 80, height: 160)
        let p1 = NSBezierPath(roundedRect: c1, xRadius: 24, yRadius: 24)
        cardBg.setFill()
        p1.fill()
        let t1 = NSAttributedString(string: "Olympic Archery Center", attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .bold), .foregroundColor: goldColor])
        t1.draw(at: NSPoint(x: c1.minX + 36, y: c1.maxY - 55))
        let s1 = NSAttributedString(string: "📍 18m, 30m, 50m, 70m • Wind 2 m/s • 22°C", attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .medium), .foregroundColor: NSColor.gray])
        s1.draw(at: NSPoint(x: c1.minX + 36, y: c1.minY + 35))
    },
    outputPath: "\(enIphoneDir)/04_en_range_map.png"
)

// ---------------------------------------------------------
// WATCH SCREENSHOTS
// ---------------------------------------------------------

// Watch 1 (RU)
renderWatchScreenshot(
    timeStr: "16:42",
    title: "Ввод очков",
    contentRenderer: { ctx, rect in
        let scRect = CGRect(x: rect.minX, y: rect.maxY - 90, width: rect.width, height: 80)
        let scPath = NSBezierPath(roundedRect: scRect, xRadius: 18, yRadius: 18)
        cardBg.setFill()
        scPath.fill()
        
        let eStr = NSAttributedString(string: "Серия 4:  29 / 30", attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: goldColor])
        eStr.draw(at: NSPoint(x: scRect.minX + 16, y: scRect.midY - 12))
        
        let buttons = [["X", "10", "9"], ["8", "7", "6"], ["5", "4", "M"]]
        let btnH: CGFloat = 64
        for (rowIdx, row) in buttons.enumerated() {
            let y = scRect.minY - 16 - CGFloat(rowIdx + 1) * (btnH + 10)
            for (colIdx, label) in row.enumerated() {
                let x = rect.minX + CGFloat(colIdx) * ((rect.width - 20) / 3 + 10)
                let bWidth = (rect.width - 20) / 3
                let bRect = CGRect(x: x, y: y, width: bWidth, height: btnH)
                let bPath = NSBezierPath(roundedRect: bRect, xRadius: 14, yRadius: 14)
                if label == "X" || label == "10" || label == "9" { goldColor.setFill() }
                else if label == "8" || label == "7" { redColor.setFill() }
                else if label == "6" || label == "5" { cyanColor.setFill() }
                else { NSColor(white: 0.25, alpha: 1).setFill() }
                bPath.fill()
                
                let lStr = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .heavy), .foregroundColor: (label == "8" || label == "7") ? NSColor.white : NSColor.black])
                let ls = lStr.size()
                lStr.draw(at: NSPoint(x: bRect.midX - ls.width/2, y: bRect.midY - ls.height/2))
            }
        }
    },
    outputPath: "\(ruWatchDir)/01_ru_watch_scoring.png"
)

// Watch 2 (RU)
renderWatchScreenshot(
    timeStr: "16:42",
    title: "Стабильность",
    contentRenderer: { ctx, rect in
        let center = CGPoint(x: rect.midX, y: rect.midY + 30)
        let ringR: CGFloat = 84
        
        ctx.saveGState()
        NSColor(white: 0.15, alpha: 1).setStroke()
        let bgRing = NSBezierPath(ovalIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR*2, height: ringR*2))
        bgRing.lineWidth = 14
        bgRing.stroke()
        
        cyanColor.setStroke()
        let fgRing = NSBezierPath(ovalIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR*2, height: ringR*2))
        fgRing.lineWidth = 14
        fgRing.stroke()
        ctx.restoreGState()
        
        let stabVal = NSAttributedString(string: "98.4%", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 34, weight: .heavy), .foregroundColor: NSColor.white])
        let svs = stabVal.size()
        stabVal.draw(at: NSPoint(x: center.x - svs.width/2, y: center.y - svs.height/2))
        
        let hrRect = CGRect(x: rect.minX, y: rect.minY + 20, width: rect.width, height: 74)
        let hrPath = NSBezierPath(roundedRect: hrRect, xRadius: 16, yRadius: 16)
        cardBg.setFill()
        hrPath.fill()
        
        let hrStr = NSAttributedString(string: "❤️ 114 уд/мин • ⏱ 2.2с кликер", attributes: [.font: NSFont.systemFont(ofSize: 18, weight: .bold), .foregroundColor: goldColor])
        let hrs = hrStr.size()
        hrStr.draw(at: NSPoint(x: hrRect.midX - hrs.width/2, y: hrRect.midY - hrs.height/2))
    },
    outputPath: "\(ruWatchDir)/02_ru_watch_stability.png"
)

// Watch 3 (RU)
renderWatchScreenshot(
    timeStr: "16:43",
    title: "Автоподсчет",
    contentRenderer: { ctx, rect in
        let b1 = CGRect(x: rect.minX, y: rect.maxY - 110, width: rect.width, height: 100)
        let bp1 = NSBezierPath(roundedRect: b1, xRadius: 20, yRadius: 20)
        cardBg.setFill()
        bp1.fill()
        
        let phStr = NSAttributedString(string: "ФАЗА: ПРИЦЕЛИВАНИЕ", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 15, weight: .bold), .foregroundColor: cyanColor])
        phStr.draw(at: NSPoint(x: b1.minX + 16, y: b1.maxY - 36))
        
        let cntStr = NSAttributedString(string: "Выстрел #24", attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .heavy), .foregroundColor: NSColor.white])
        cntStr.draw(at: NSPoint(x: b1.minX + 16, y: b1.minY + 16))
        
        let b2 = CGRect(x: rect.minX, y: rect.minY + 30, width: rect.width, height: 180)
        let bp2 = NSBezierPath(roundedRect: b2, xRadius: 20, yRadius: 20)
        NSColor(red: 16/255, green: 20/255, blue: 30/255, alpha: 1).setFill()
        bp2.fill()
        
        let gStr = NSAttributedString(string: "CoreMotion AI • 100 Hz\nАвтодетекция спуска\nСинхронизация с iPhone", attributes: [.font: NSFont.systemFont(ofSize: 18, weight: .medium), .foregroundColor: NSColor.lightGray])
        gStr.draw(at: NSPoint(x: b2.minX + 20, y: b2.midY - 30))
    },
    outputPath: "\(ruWatchDir)/03_ru_watch_shot_counter.png"
)

// Watch 1 (EN)
renderWatchScreenshot(
    timeStr: "16:42",
    title: "Quick Scoring",
    contentRenderer: { ctx, rect in
        let scRect = CGRect(x: rect.minX, y: rect.maxY - 90, width: rect.width, height: 80)
        let scPath = NSBezierPath(roundedRect: scRect, xRadius: 18, yRadius: 18)
        cardBg.setFill()
        scPath.fill()
        
        let eStr = NSAttributedString(string: "End #4:  29 / 30", attributes: [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: goldColor])
        eStr.draw(at: NSPoint(x: scRect.minX + 16, y: scRect.midY - 12))
        
        let buttons = [["X", "10", "9"], ["8", "7", "6"], ["5", "4", "M"]]
        let btnH: CGFloat = 64
        for (rowIdx, row) in buttons.enumerated() {
            let y = scRect.minY - 16 - CGFloat(rowIdx + 1) * (btnH + 10)
            for (colIdx, label) in row.enumerated() {
                let x = rect.minX + CGFloat(colIdx) * ((rect.width - 20) / 3 + 10)
                let bWidth = (rect.width - 20) / 3
                let bRect = CGRect(x: x, y: y, width: bWidth, height: btnH)
                let bPath = NSBezierPath(roundedRect: bRect, xRadius: 14, yRadius: 14)
                if label == "X" || label == "10" || label == "9" { goldColor.setFill() }
                else if label == "8" || label == "7" { redColor.setFill() }
                else if label == "6" || label == "5" { cyanColor.setFill() }
                else { NSColor(white: 0.25, alpha: 1).setFill() }
                bPath.fill()
                
                let lStr = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .heavy), .foregroundColor: (label == "8" || label == "7") ? NSColor.white : NSColor.black])
                let ls = lStr.size()
                lStr.draw(at: NSPoint(x: bRect.midX - ls.width/2, y: bRect.midY - ls.height/2))
            }
        }
    },
    outputPath: "\(enWatchDir)/01_en_watch_scoring.png"
)

// Watch 2 (EN)
renderWatchScreenshot(
    timeStr: "16:42",
    title: "Aim Stability",
    contentRenderer: { ctx, rect in
        let center = CGPoint(x: rect.midX, y: rect.midY + 30)
        let ringR: CGFloat = 84
        
        ctx.saveGState()
        NSColor(white: 0.15, alpha: 1).setStroke()
        let bgRing = NSBezierPath(ovalIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR*2, height: ringR*2))
        bgRing.lineWidth = 14
        bgRing.stroke()
        
        cyanColor.setStroke()
        let fgRing = NSBezierPath(ovalIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR*2, height: ringR*2))
        fgRing.lineWidth = 14
        fgRing.stroke()
        ctx.restoreGState()
        
        let stabVal = NSAttributedString(string: "98.4%", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 34, weight: .heavy), .foregroundColor: NSColor.white])
        let svs = stabVal.size()
        stabVal.draw(at: NSPoint(x: center.x - svs.width/2, y: center.y - svs.height/2))
        
        let hrRect = CGRect(x: rect.minX, y: rect.minY + 20, width: rect.width, height: 74)
        let hrPath = NSBezierPath(roundedRect: hrRect, xRadius: 16, yRadius: 16)
        cardBg.setFill()
        hrPath.fill()
        
        let hrStr = NSAttributedString(string: "❤️ 114 bpm • ⏱ 2.2s clicker", attributes: [.font: NSFont.systemFont(ofSize: 18, weight: .bold), .foregroundColor: goldColor])
        let hrs = hrStr.size()
        hrStr.draw(at: NSPoint(x: hrRect.midX - hrs.width/2, y: hrRect.midY - hrs.height/2))
    },
    outputPath: "\(enWatchDir)/02_en_watch_stability.png"
)

// Watch 3 (EN)
renderWatchScreenshot(
    timeStr: "16:43",
    title: "Shot Detection",
    contentRenderer: { ctx, rect in
        let b1 = CGRect(x: rect.minX, y: rect.maxY - 110, width: rect.width, height: 100)
        let bp1 = NSBezierPath(roundedRect: b1, xRadius: 20, yRadius: 20)
        cardBg.setFill()
        bp1.fill()
        
        let phStr = NSAttributedString(string: "PHASE: AIM & EXPAND", attributes: [.font: NSFont.monospacedSystemFont(ofSize: 15, weight: .bold), .foregroundColor: cyanColor])
        phStr.draw(at: NSPoint(x: b1.minX + 16, y: b1.maxY - 36))
        
        let cntStr = NSAttributedString(string: "Shot #24", attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .heavy), .foregroundColor: NSColor.white])
        cntStr.draw(at: NSPoint(x: b1.minX + 16, y: b1.minY + 16))
        
        let b2 = CGRect(x: rect.minX, y: rect.minY + 30, width: rect.width, height: 180)
        let bp2 = NSBezierPath(roundedRect: b2, xRadius: 20, yRadius: 20)
        NSColor(red: 16/255, green: 20/255, blue: 30/255, alpha: 1).setFill()
        bp2.fill()
        
        let gStr = NSAttributedString(string: "CoreMotion AI • 100 Hz\nAuto Release Detection\niPhone Background Sync", attributes: [.font: NSFont.systemFont(ofSize: 18, weight: .medium), .foregroundColor: NSColor.lightGray])
        gStr.draw(at: NSPoint(x: b2.minX + 20, y: b2.midY - 30))
    },
    outputPath: "\(enWatchDir)/03_en_watch_shot_counter.png"
)

print("All screenshots successfully regenerated!")
