import SwiftUI
import WatchKit

final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func handleActiveWorkoutRecovery() {
        WorkoutManager.shared.recoverSessionIfNeeded()
    }
}

@main
struct ArcheryWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if MarketingWatchDemoSeeder.isMarketingDemoActive {
                MarketingWatchScreenshotRootView()
            } else {
                ContentView()
            }
            #else
            ContentView()
            #endif
        }
    }
}
