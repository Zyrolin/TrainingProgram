import SwiftUI
import SwiftData

@main
struct Training_trackerApp: App {
    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
        .modelContainer(for: [
            WorkoutRecord.self,
            Exercise.self,
            JumpRecord.self,
            Template.self,
            SprintRecord.self,
            AthleteProfile.self
        ])
    }
}
