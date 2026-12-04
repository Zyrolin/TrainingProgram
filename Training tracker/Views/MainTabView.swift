import SwiftUI
import SwiftData

struct MainTabView: View {
    var body: some View {
        TabView {
            AddWorkoutView()
                .tabItem {
                    Label("Тренування", systemImage: "plus.circle.fill")
                }
            AddJumpRecordView()
                .tabItem {
                    Label("Стрибки", systemImage: "figure.cross.training")
                }
            SprintView()
                .tabItem {
                    Label("Спринти", systemImage: "figure.run")
                }
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(
            for: [
                WorkoutRecord.self,
                Exercise.self,
                JumpRecord.self,
                Template.self,
                SprintRecord.self,
                AthleteProfile.self
            ],
            inMemory: true
        )
}
