import SwiftUI
import SwiftData

@main
public struct ArcheryProApp: App {
    public static let appSchema = Schema([
        TrainingSession.self,
        SessionEnd.self,
        PersistedArrowHit.self,
        PersistedShotBiomechanics.self,
        BowEquipment.self,
        ArrowSet.self,
        SightMark.self,
        ArcheryLocation.self
    ])

    public let sharedModelContainer: ModelContainer = {
        #if DEBUG
        let useInMemory = ProcessInfo.processInfo.arguments.contains("--MarketingDemo")
        #else
        let useInMemory = false
        #endif
        let modelConfiguration = ModelConfiguration(
            schema: appSchema,
            isStoredInMemoryOnly: useInMemory,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: appSchema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create local SwiftData ModelContainer: \(error)")
        }
    }()

    #if DEBUG
    @State private var marketingEntities: MarketingDemoSeeder.SeededEntities? = nil
    #endif

    public init() {
        PhoneSyncService.shared.configure(with: sharedModelContainer)
    }

    public var body: some Scene {
        WindowGroup {
            #if DEBUG
            if MarketingDemoSeeder.isMarketingDemoActive {
                Group {
                    if let entities = marketingEntities {
                        MarketingScreenshotRootView(entities: entities)
                    } else {
                        Color.black.ignoresSafeArea()
                            .onAppear {
                                marketingEntities = MarketingDemoSeeder.seedIfNeeded(into: sharedModelContainer.mainContext)
                            }
                    }
                }
            } else {
                ContentView()
            }
            #else
            ContentView()
            #endif
        }
        .modelContainer(sharedModelContainer)
    }
}
