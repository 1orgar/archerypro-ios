import Foundation
import AppKit
import SwiftUI
import CoreGraphics

// Destination paths
let baseDir = "/Users/kirill/Documents/projects/archery/AppStoreMaterials/Screenshots"
let ruIphoneDir = "\(baseDir)/RU/iPhone_6.7"
let ruWatchDir = "\(baseDir)/RU/Watch_46mm"
let enIphoneDir = "\(baseDir)/EN/iPhone_6.7"
let enWatchDir = "\(baseDir)/EN/Watch_46mm"

for dir in [ruIphoneDir, ruWatchDir, enIphoneDir, enWatchDir] {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
}

// -----------------------------------------------------------------------------
// MARK: - Color Palette (Official WA & AppIcon)
// -----------------------------------------------------------------------------
let colBgDark = Color(red: 10/255, green: 13/255, blue: 20/255)
let colCardBg = Color(red: 20/255, green: 26/255, blue: 38/255)
let colCyan = Color(red: 0/255, green: 210/255, blue: 255/255)
let colRed = Color(red: 255/255, green: 59/255, blue: 48/255)
let colGold = Color(red: 255/255, green: 204/255, blue: 0/255)
let colGoldDark = Color(red: 217/255, green: 119/255, blue: 6/255)
let colBorder = Color.white.opacity(0.12)

// -----------------------------------------------------------------------------
// MARK: - Export Helper
// -----------------------------------------------------------------------------
@MainActor
func exportView<V: View>(_ view: V, size: CGSize, to path: String) {
    let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
    hosting.frame = CGRect(origin: .zero, size: size)
    
    guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("Failed to cache bitmap for \(path)")
        return
    }
    hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
    
    guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
        print("Failed to encode PNG for \(path)")
        return
    }
    try? pngData.write(to: URL(fileURLWithPath: path))
    print("Exported: \(path)")
}

// -----------------------------------------------------------------------------
// MARK: - UI Components: World Archery Target & Canvas
// -----------------------------------------------------------------------------
struct TargetFace122View: View {
    var body: some View {
        ZStack {
            // White 1-2
            Circle().fill(Color.white).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            Circle().fill(Color.white).frame(width: 380, height: 380).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            
            // Black 3-4
            Circle().fill(Color(red: 30/255, green: 41/255, blue: 59/255)).frame(width: 338, height: 338).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            Circle().fill(Color(red: 30/255, green: 41/255, blue: 59/255)).frame(width: 295, height: 295).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            
            // Cyan 5-6
            Circle().fill(colCyan).frame(width: 252, height: 252).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            Circle().fill(colCyan).frame(width: 210, height: 210).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            
            // Red 7-8
            Circle().fill(colRed).frame(width: 168, height: 168).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            Circle().fill(colRed).frame(width: 126, height: 126).overlay(Circle().stroke(Color.black, lineWidth: 1.5))
            
            // Gold 9-10-X
            Circle().fill(colGold).frame(width: 84, height: 84).overlay(Circle().stroke(colGoldDark, lineWidth: 1.5))
            Circle().fill(colGold).frame(width: 42, height: 42).overlay(Circle().stroke(colGoldDark, lineWidth: 1.5))
            Circle().fill(colGold).frame(width: 21, height: 21).overlay(Circle().stroke(colGoldDark, lineWidth: 1.5))
            
            // Center cross
            Rectangle().fill(Color.black.opacity(0.6)).frame(width: 12, height: 1.5)
            Rectangle().fill(Color.black.opacity(0.6)).frame(width: 1.5, height: 12)
        }
        .frame(width: 420, height: 420)
    }
}

struct ArrowHoleView: View {
    let score: String
    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 15/255, green: 23/255, blue: 42/255))
                .frame(width: 20, height: 20)
                .shadow(color: .black, radius: 4, x: 2, y: 3)
            
            Circle()
                .stroke(score == "X" || score == "10" ? colGold : colRed, lineWidth: 3)
                .frame(width: 20, height: 20)
            
            Circle()
                .fill(Color.white)
                .frame(width: 6, height: 6)
        }
    }
}

// -----------------------------------------------------------------------------
// MARK: - iPhone App Screens
// -----------------------------------------------------------------------------

// Screen 1: Target & Precision Loupe
struct ScreenTargetLoupe: View {
    let isRussian: Bool
    var body: some View {
        VStack(spacing: 0) {
            // Screen Top Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isRussian ? "Тренировка 70м" : "70m Outdoor Session")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    Text(isRussian ? "Классический лук • Серия 6/12" : "Recurve Bow • End 6/12")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray)
                }
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 13))
                    Text("18:42")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                }
                .foregroundColor(colCyan)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(colCyan.opacity(0.12))
                .cornerRadius(12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            
            // Target Canvas with Loupe
            ZStack {
                TargetFace122View()
                
                // Placed Arrows
                ArrowHoleView(score: "X").offset(x: 12, y: -8)
                ArrowHoleView(score: "10").offset(x: -24, y: 14)
                ArrowHoleView(score: "9").offset(x: 42, y: 32)
                
                // Magnifier Loupe 2.8x
                ZStack {
                    Circle()
                        .fill(Color.black)
                        .frame(width: 170, height: 170)
                        .shadow(color: .black.opacity(0.8), radius: 25, x: 0, y: 15)
                    
                    TargetFace122View()
                        .scaleEffect(2.4)
                        .offset(x: -28, y: 18)
                        .clipShape(Circle().size(width: 170, height: 170))
                    
                    // Loupe Reticle
                    Circle()
                        .stroke(colGold, lineWidth: 4)
                        .frame(width: 170, height: 170)
                    
                    Rectangle().fill(colGold).frame(width: 24, height: 2)
                    Rectangle().fill(colGold).frame(width: 2, height: 24)
                    
                    // Loupe Badge
                    Text("2.8x")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(colGold)
                        .cornerRadius(8)
                        .offset(y: 65)
                }
                .offset(x: 75, y: -75)
            }
            .frame(height: 380)
            .background(Color(red: 14/255, green: 18/255, blue: 28/255))
            .cornerRadius(24)
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(colBorder, lineWidth: 1))
            .padding(.horizontal, 16)
            
            // Score Summary Card
            VStack(spacing: 12) {
                HStack {
                    Text(isRussian ? "Серия 6" : "End #6")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("29 / 30")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(colGold)
                }
                
                HStack(spacing: 8) {
                    ForEach(["X", "10", "9", "—", "—", "—"], id: \.self) { val in
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(val == "X" || val == "10" ? colGold : (val == "9" ? colRed : Color.white.opacity(0.06)))
                                .frame(height: 44)
                            Text(val)
                                .font(.system(size: 17, weight: .heavy))
                                .foregroundColor(val == "9" ? .white : (val == "—" ? .gray : .black))
                        }
                    }
                }
            }
            .padding(16)
            .background(colCardBg)
            .cornerRadius(20)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(colBorder, lineWidth: 1))
            .padding(.horizontal, 16)
            .padding(.top, 14)
            
            Spacer()
        }
    }
}

// Screen 2: Analytics & MPI
struct ScreenAnalyticsMPI: View {
    let isRussian: Bool
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Header
                HStack {
                    Text(isRussian ? "Анализ кучности и СТП" : "Ballistics & Grouping")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(.white)
                    Spacer()
                    Text("70м WA")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(colCyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(colCyan.opacity(0.15))
                        .cornerRadius(8)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                
                // Dispersion Ellipse Card
                ZStack {
                    TargetFace122View()
                        .scaleEffect(0.7)
                    
                    // Ellipse
                    Ellipse()
                        .fill(colCyan.opacity(0.25))
                        .frame(width: 90, height: 60)
                        .overlay(Ellipse().stroke(colCyan, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
                        .offset(x: 10, y: -6)
                    
                    // Center MPI
                    ZStack {
                        Rectangle().fill(colGold).frame(width: 16, height: 3)
                        Rectangle().fill(colGold).frame(width: 3, height: 16)
                    }
                    .offset(x: 10, y: -6)
                }
                .frame(height: 240)
                .background(colCardBg)
                .cornerRadius(20)
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(colBorder, lineWidth: 1))
                .padding(.horizontal, 16)
                
                // Metrics 2-Grid
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(isRussian ? "СМЕЩЕНИЕ СТП" : "MPI OFFSET")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.gray)
                        Text("+1.2 мм, -0.6 мм")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(colCyan)
                        Text(isRussian ? "В зоне десятки (X)" : "Inside X-Ring")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colCardBg)
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(colBorder, lineWidth: 1))
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text(isRussian ? "РАДИУС КУЧНОСТИ" : "GROUP RADIUS")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.gray)
                        Text("R95: 42.4 мм")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(colGold)
                        Text(isRussian ? "Высокая плотность" : "Tight Grouping")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colCardBg)
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(colBorder, lineWidth: 1))
                }
                .padding(.horizontal, 16)
                
                // Sight click recommendation
                HStack(spacing: 14) {
                    Image(systemName: "scope")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(colGold)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(isRussian ? "Поправка прицела (70м)" : "Sight Adjustment (70m)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(isRussian ? "← Влево 1.5 клика • ↓ Вниз 1.0 клик" : "← Left 1.5 clicks • ↓ Down 1.0 click")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(colCyan)
                    }
                    Spacer()
                }
                .padding(16)
                .background(colGold.opacity(0.12))
                .cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(colGold.opacity(0.3), lineWidth: 1.5))
                .padding(.horizontal, 16)
            }
        }
    }
}

// Screen 3: Training Diary
struct ScreenTrainingDiary: View {
    let isRussian: Bool
    var body: some View {
        VStack(spacing: 12) {
            // Stats Row
            HStack(spacing: 10) {
                ForEach([
                    ("60", isRussian ? "Выстрелов" : "Shots", colCyan),
                    ("24", isRussian ? "Десяток" : "10s Count", colGold),
                    ("5", isRussian ? "Иксов (X)" : "X-Ring", colRed)
                ], id: \.0) { val, label, col in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(val)
                            .font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text(label)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(col)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colCardBg)
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(colBorder, lineWidth: 1))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            // Diary Items
            VStack(spacing: 10) {
                ForEach([
                    (isRussian ? "70m Outdoor Qualification" : "70m Outdoor Qualification", "342 / 360", "36 arr • 12 ends", colGold),
                    (isRussian ? "18m Indoor Тренировка" : "18m Indoor Training", "294 / 300", "30 arr • 10 ends", colCyan),
                    (isRussian ? "Пристрелка лука (Look)" : "Sight-in Session", "167 pts", "24 arr • 8 ends", Color.gray)
                ], id: \.0) { title, score, sub, col in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(title)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Text(sub)
                                .font(.system(size: 12))
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        Text(score)
                            .font(.system(size: 17, weight: .heavy, design: .monospaced))
                            .foregroundColor(col)
                    }
                    .padding(14)
                    .background(colCardBg)
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(colBorder, lineWidth: 1))
                }
            }
            .padding(.horizontal, 16)
            
            Spacer()
        }
    }
}

// -----------------------------------------------------------------------------
// MARK: - Master iPhone Poster Generator (1290 x 2796 px)
// -----------------------------------------------------------------------------
struct IPhoneAppStorePoster<Content: View>: View {
    let tag: String
    let title: String
    let subtitle: String
    let content: Content
    
    init(tag: String, title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.tag = tag
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            // Dark Background
            LinearGradient(
                colors: [Color(red: 14/255, green: 18/255, blue: 28/255), Color(red: 8/255, green: 10/255, blue: 15/255)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            // Ambient Lighting
            Circle()
                .fill(colCyan.opacity(0.18))
                .frame(width: 700, height: 700)
                .blur(radius: 120)
                .offset(x: -250, y: -700)
            
            Circle()
                .fill(colGold.opacity(0.15))
                .frame(width: 700, height: 700)
                .blur(radius: 140)
                .offset(x: 250, y: 600)
            
            VStack(spacing: 0) {
                // Top Header Text
                VStack(spacing: 16) {
                    // Tag Pill
                    HStack(spacing: 6) {
                        Image(systemName: "target")
                            .font(.system(size: 18, weight: .bold))
                        Text(tag.uppercased())
                            .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    }
                    .foregroundColor(colCyan)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(colCyan.opacity(0.12))
                    .cornerRadius(24)
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(colCyan.opacity(0.3), lineWidth: 1.5))
                    
                    // Big Title
                    Text(title)
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    
                    // Subtitle
                    Text(subtitle)
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(Color(red: 160/255, green: 174/255, blue: 192/255))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 60)
                }
                .padding(.top, 110)
                
                Spacer(minLength: 40)
                
                // Realistic iPhone 17 Pro Device Frame
                ZStack(alignment: .top) {
                    // Outer Bezel
                    RoundedRectangle(cornerRadius: 68)
                        .fill(Color(red: 24/255, green: 30/255, blue: 44/255))
                        .frame(width: 960, height: 1840)
                        .shadow(color: .black.opacity(0.9), radius: 60, x: 0, y: -20)
                        .overlay(RoundedRectangle(cornerRadius: 68).stroke(Color.white.opacity(0.18), lineWidth: 3))
                    
                    // Inner Screen
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 56)
                            .fill(colBgDark)
                            .frame(width: 932, height: 1812)
                        
                        // Screen Content View
                        content
                            .frame(width: 932, height: 1720)
                            .padding(.top, 70)
                        
                        // Dynamic Island
                        Capsule()
                            .fill(Color.black)
                            .frame(width: 240, height: 54)
                            .padding(.top, 18)
                    }
                    .frame(width: 932, height: 1812)
                    .clipShape(RoundedRectangle(cornerRadius: 56))
                    .padding(.top, 14)
                }
                .frame(width: 960, height: 1840)
            }
        }
        .frame(width: 1290, height: 2796)
    }
}

// -----------------------------------------------------------------------------
// MARK: - Watch App Screens (416 x 496 px)
// -----------------------------------------------------------------------------

// Watch Screen 1: Quick Score
struct WatchScreenScoring: View {
    let isRussian: Bool
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 6) {
                // Top bar
                HStack {
                    Text("16:42")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(colCyan)
                    Spacer()
                    Text(isRussian ? "Ввод очков" : "Scoring")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "target")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(colGold)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                
                // End score pill
                HStack {
                    Text(isRussian ? "Серия 4" : "End #4")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("29 / 30")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(colGold)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(colCardBg)
                .cornerRadius(12)
                .padding(.horizontal, 10)
                
                // Scoring Buttons Grid
                VStack(spacing: 5) {
                    HStack(spacing: 5) {
                        ScoreBtn(label: "X", col: colGold, textCol: .black)
                        ScoreBtn(label: "10", col: colGold, textCol: .black)
                        ScoreBtn(label: "9", col: colGold, textCol: .black)
                    }
                    HStack(spacing: 5) {
                        ScoreBtn(label: "8", col: colRed, textCol: .white)
                        ScoreBtn(label: "7", col: colRed, textCol: .white)
                        ScoreBtn(label: "6", col: colCyan, textCol: .black)
                    }
                    HStack(spacing: 5) {
                        ScoreBtn(label: "5", col: colCyan, textCol: .black)
                        ScoreBtn(label: "4", col: Color.gray, textCol: .white)
                        ScoreBtn(label: "M", col: Color(white: 0.25), textCol: .white)
                    }
                }
                .padding(.horizontal, 10)
                
                Spacer(minLength: 2)
            }
        }
        .frame(width: 416, height: 496)
    }
}

struct ScoreBtn: View {
    let label: String
    let col: Color
    let textCol: Color
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(col)
                .frame(height: 52)
            Text(label)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(textCol)
        }
    }
}

// Watch Screen 2: Stability & Workout Telemetry
struct WatchScreenStability: View {
    let isRussian: Bool
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 8) {
                HStack {
                    Text("16:42")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(colCyan)
                    Spacer()
                    Text(isRussian ? "Биомеханика" : "Stability")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Circle().fill(Color.green).frame(width: 10, height: 10)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                
                // Stability Ring
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 14)
                        .frame(width: 150, height: 150)
                    
                    Circle()
                        .trim(from: 0, to: 0.984)
                        .stroke(
                            AngularGradient(colors: [colCyan, colGold, colCyan], center: .center),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 150, height: 150)
                    
                    VStack(spacing: 2) {
                        Text("98.4%")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text(isRussian ? "СТАБИЛЬНОСТЬ" : "AIM STABILITY")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundColor(colCyan)
                    }
                }
                .padding(.vertical, 8)
                
                // Telemetry Card
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "heart.fill").foregroundColor(colRed)
                            Text("114")
                                .font(.system(size: 18, weight: .heavy))
                                .foregroundColor(.white)
                            Text(isRussian ? "уд/м" : "bpm")
                                .font(.system(size: 11))
                                .foregroundColor(.gray)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("2.2s")
                            .font(.system(size: 18, weight: .heavy, design: .monospaced))
                            .foregroundColor(colGold)
                        Text(isRussian ? "клик" : "clicker")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(colCardBg)
                .cornerRadius(14)
                .padding(.horizontal, 12)
                
                Spacer(minLength: 2)
            }
        }
        .frame(width: 416, height: 496)
    }
}

// -----------------------------------------------------------------------------
// MARK: - GENERATE ALL POSTERS
// -----------------------------------------------------------------------------
@MainActor
func generateAll() {
    print("Generating native high-definition posters...")
    
    // 1. Russian iPhone Posters (1290 x 2796 px)
    exportView(
        IPhoneAppStorePoster(
            tag: "World Archery Pro",
            title: "Векторная мишень",
            subtitle: "Точное позиционирование с оптической лупой 2.8x"
        ) { ScreenTargetLoupe(isRussian: true) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(ruIphoneDir)/01_ru_target_loupe.png"
    )
    
    exportView(
        IPhoneAppStorePoster(
            tag: "Баллистика СТП",
            title: "СТП и кучность",
            subtitle: "Автоматический расчет и поправки для прицела"
        ) { ScreenAnalyticsMPI(isRussian: true) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(ruIphoneDir)/02_ru_analytics_stp.png"
    )
    
    exportView(
        IPhoneAppStorePoster(
            tag: "Синхронизация iCloud",
            title: "Дневник тренировок",
            subtitle: "Учет настрела стрел, архив серий и инвентарь"
        ) { ScreenTrainingDiary(isRussian: true) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(ruIphoneDir)/03_ru_diary_inventory.png"
    )
    
    // 2. English iPhone Posters (1290 x 2796 px)
    exportView(
        IPhoneAppStorePoster(
            tag: "World Archery Pro",
            title: "Vector Target Face",
            subtitle: "Sub-millimeter precision with 2.8x optical loupe"
        ) { ScreenTargetLoupe(isRussian: false) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(enIphoneDir)/01_en_target_loupe.png"
    )
    
    exportView(
        IPhoneAppStorePoster(
            tag: "Ballistics & MPI",
            title: "MPI & Grouping",
            subtitle: "Auto mean point of impact and sight click calculator"
        ) { ScreenAnalyticsMPI(isRussian: false) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(enIphoneDir)/02_en_analytics_mpi.png"
    )
    
    exportView(
        IPhoneAppStorePoster(
            tag: "iCloud Sync",
            title: "Training Log & Gear",
            subtitle: "Shot count tracking, series history, and equipment"
        ) { ScreenTrainingDiary(isRussian: false) },
        size: CGSize(width: 1290, height: 2796),
        to: "\(enIphoneDir)/03_en_diary_inventory.png"
    )
    
    // 3. Russian Watch Posters (416 x 496 px)
    exportView(WatchScreenScoring(isRussian: true), size: CGSize(width: 416, height: 496), to: "\(ruWatchDir)/01_ru_watch_scoring.png")
    exportView(WatchScreenStability(isRussian: true), size: CGSize(width: 416, height: 496), to: "\(ruWatchDir)/02_ru_watch_stability.png")
    
    // 4. English Watch Posters (416 x 496 px)
    exportView(WatchScreenScoring(isRussian: false), size: CGSize(width: 416, height: 496), to: "\(enWatchDir)/01_en_watch_scoring.png")
    exportView(WatchScreenStability(isRussian: false), size: CGSize(width: 416, height: 496), to: "\(enWatchDir)/02_en_watch_stability.png")
    
    print("All premium native posters generated successfully!")
}

generateAll()
