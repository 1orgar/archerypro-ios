import AppIntents
import Foundation
import ArcheryCore

extension Notification.Name {
    public static let siriQuickStartRequested = Notification.Name("siriQuickStartRequested")
}

@available(iOS 17.0, *)
public struct StartQuickArcheryWorkoutIntent: AppIntent {
    public static var title: LocalizedStringResource = "Start Archery Workout"
    public static var description = IntentDescription("Opens ArcheryPro and immediately starts a new archery training session.")
    public static var openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        NotificationCenter.default.post(name: .siriQuickStartRequested, object: nil)
        let msg = L10n.tr("Открываю ArcheryPro и запускаю стрелковую тренировку.", "Opening ArcheryPro and starting your archery session.")
        return .result(dialog: IntentDialog(stringLiteral: msg))
    }
}

@available(iOS 17.0, *)
public struct ArcheryAppShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartQuickArcheryWorkoutIntent(),
            phrases: [
                "Start archery workout in \(.applicationName)",
                "Shoot arrows in \(.applicationName)"
            ],
            shortTitle: "Start Archery",
            systemImageName: "figure.archery"
        )
    }
}
