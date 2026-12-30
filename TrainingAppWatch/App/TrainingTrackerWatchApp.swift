import SwiftUI

@main
struct TrainingTrackerWatchApp: App {
    @State private var workoutStore = WatchWorkoutStore()

    var body: some Scene {
        WindowGroup {
            WatchActiveWorkoutView(store: workoutStore)
                .task {
                    workoutStore.activate()
                }
        }
    }
}
