import SwiftData
import SwiftUI

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [AthleteProfile]

    @State private var healthKitService = HealthKitService()
    @State private var showHealthKitOnboarding = false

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
            ProgressDashboardView()
                .tabItem {
                    Label("Прогрес", systemImage: "chart.line.uptrend.xyaxis")
                }
        }
        .environment(healthKitService)
        .task {
            if healthKitService.shouldPresentOnboarding {
                showHealthKitOnboarding = true
            } else if healthKitService.isAutoSyncEnabled {
                _ = await healthKitService.refreshAnthropometryIfAutoSyncEnabled(in: modelContext)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active,
                  healthKitService.isAutoSyncEnabled,
                  !showHealthKitOnboarding else {
                return
            }
            Task {
                _ = await healthKitService.refreshAnthropometryIfAutoSyncEnabled(in: modelContext)
            }
        }
        .sheet(
            isPresented: $showHealthKitOnboarding,
            onDismiss: {
                if !healthKitService.hasCompletedOnboarding {
                    healthKitService.skipOnboarding()
                }
            }
        ) {
            HealthKitOnboardingSheet(
                isSyncing: healthKitService.isSyncing,
                onConnect: {
                    _ = await healthKitService.connectAndEnableAutoSync(
                        existingProfile: profiles.first,
                        in: modelContext
                    )
                    showHealthKitOnboarding = false
                },
                onSkip: {
                    healthKitService.skipOnboarding()
                    showHealthKitOnboarding = false
                }
            )
            .presentationDetents([.medium, .large])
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
                AthleteProfile.self,
                CustomExercise.self
            ],
            inMemory: true
        )
}
