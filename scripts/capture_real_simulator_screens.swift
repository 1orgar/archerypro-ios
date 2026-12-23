import Foundation
import AppKit
import CoreGraphics

func runCommand(_ cmd: String) -> String {
    let task = Process()
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = pipe
    task.arguments = ["-c", cmd]
    task.executableURL = URL(fileURLWithPath: "/bin/zsh")
    try? task.run()
    task.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8) ?? ""
}

let iphoneId = "4A2D4B3C-953C-406E-B791-E42BF42F1618"
let watchId = "41C607DF-F3B7-4AEA-A73C-7DE6E660FB32"

_ = runCommand("osascript -e 'tell application \"Simulator\" to activate'")
Thread.sleep(forTimeInterval: 0.5)

let options = CGWindowListOption(arrayLiteral: .excludeDesktopElements, .optionOnScreenOnly)
guard let windowList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}

let simWindows = windowList.filter {
    let owner = $0[kCGWindowOwnerName as String] as? String ?? ""
    return owner == "Simulator"
}

guard let iphoneWin = simWindows.first(where: { ($0[kCGWindowBounds as String] as? [String: Any])?["Height"] as? CGFloat ?? 0 > 500 }),
      let iphoneBounds = iphoneWin[kCGWindowBounds as String] as? [String: Any],
      let ipX = iphoneBounds["X"] as? CGFloat,
      let ipY = iphoneBounds["Y"] as? CGFloat,
      let ipW = iphoneBounds["Width"] as? CGFloat,
      let ipH = iphoneBounds["Height"] as? CGFloat else {
    print("iPhone window not found")
    exit(1)
}

print("iPhone at (\(ipX), \(ipY), \(ipW), \(ipH))")

func click(x: CGFloat, y: CGFloat) {
    let point = CGPoint(x: x, y: y)
    let source = CGEventSource(stateID: .hidSystemState)
    let mouseDown = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
    let mouseUp = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
    
    mouseDown?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.1)
    mouseUp?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.8)
}

func drag(from: CGPoint, to: CGPoint) {
    let source = CGEventSource(stateID: .hidSystemState)
    let down = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: from, mouseButton: .left)
    down?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.2)
    
    let dragEvent = CGEvent(mouseEventSource: source, mouseType: .leftMouseDragged, mouseCursorPosition: to, mouseButton: .left)
    dragEvent?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.5)
}

func captureIPhone(name: String) {
    let path = "/tmp/real_iphone_\(name).png"
    _ = runCommand("DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun simctl io \(iphoneId) screenshot \(path)")
    print("Captured iPhone: \(path)")
}

func captureWatch(name: String) {
    let path = "/tmp/real_watch_\(name).png"
    _ = runCommand("DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun simctl io \(watchId) screenshot \(path)")
    print("Captured Watch: \(path)")
}

// 1. Capture Diary (Tab 1)
click(x: ipX + ipW * 0.125, y: ipY + ipH - 35)
captureIPhone(name: "01_diary")

// 2. Open First Workout -> Target Canvas with Loupe
click(x: ipX + ipW * 0.5, y: ipY + 340)
Thread.sleep(forTimeInterval: 1.0)
captureIPhone(name: "02_session_target")

// Touch & Hold to activate loupe on target
let canvasCenter = CGPoint(x: ipX + ipW * 0.5, y: ipY + 320)
let loupePos = CGPoint(x: ipX + ipW * 0.52, y: ipY + 310)
drag(from: canvasCenter, to: loupePos)
captureIPhone(name: "02_target_loupe_active")

// Release touch
let mouseUp = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: loupePos, mouseButton: .left)
mouseUp?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.5)

// Back to Diary
click(x: ipX + 30, y: ipY + 65)
Thread.sleep(forTimeInterval: 0.8)

// 3. Tab 2: Analytics
click(x: ipX + ipW * 0.375, y: ipY + ipH - 35)
Thread.sleep(forTimeInterval: 0.8)
captureIPhone(name: "03_analytics")

// 4. Tab 3: Inventory
click(x: ipX + ipW * 0.625, y: ipY + ipH - 35)
Thread.sleep(forTimeInterval: 0.8)
captureIPhone(name: "04_inventory")

// 5. Tab 4: Locations
click(x: ipX + ipW * 0.875, y: ipY + ipH - 35)
Thread.sleep(forTimeInterval: 0.8)
captureIPhone(name: "05_locations")

// Switch back to Diary
click(x: ipX + ipW * 0.125, y: ipY + ipH - 35)

// ----------------------
// WATCH CAPTURES
// ----------------------
if let watchWin = simWindows.first(where: { ($0[kCGWindowBounds as String] as? [String: Any])?["Height"] as? CGFloat ?? 0 < 500 }),
   let watchBounds = watchWin[kCGWindowBounds as String] as? [String: Any],
   let wX = watchBounds["X"] as? CGFloat,
   let wY = watchBounds["Y"] as? CGFloat,
   let wW = watchBounds["Width"] as? CGFloat,
   let wH = watchBounds["Height"] as? CGFloat {
    
    print("Watch at (\(wX), \(wY), \(wW), \(wH))")
    captureWatch(name: "01_home_rings")
    
    // Tap Start Workout button
    click(x: wX + wW * 0.5, y: wY + wH * 0.85)
    Thread.sleep(forTimeInterval: 1.0)
    captureWatch(name: "02_active_workout")
}

print("All real simulator screens successfully captured!")
