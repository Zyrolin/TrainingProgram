// xcode: set sdk=iOS

import SwiftData
import SwiftUI

@main
struct Training_trackerApp: App {
    private let sharedModelContainer: ModelContainer

    init() {
        let schema = Schema([
            WorkoutRecord.self,
            Exercise.self,
            JumpRecord.self,
            Template.self,
            SprintRecord.self,
            AthleteProfile.self,
            CustomExercise.self
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )
        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            StarterDataSeeder.seedIfNeeded(in: container.mainContext)
            self.sharedModelContainer = container
        } catch {
            fatalError("Не вдалося ініціалізувати локальний контейнер SwiftData: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
