import SwiftData
import SwiftUI

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [AthleteProfile]

    @State private var selectedTab: AppTab = AppTab.initial
    @State private var healthKitService = HealthKitService()
    @State private var watchSyncService = PhoneWatchWorkoutSyncService()
    @State private var showHealthKitOnboarding = false

    var body: some View {
        TabView(selection: $selectedTab) {
            ForEach(AppTab.allCases) { tab in
                tabContent(for: tab)
                    .tabItem {
                        Label(tab.title, systemImage: tab.systemImage)
                    }
                    .tag(tab)
            }
        }
        .environment(healthKitService)
        .environment(watchSyncService)
        .task {
            watchSyncService.activate()
            AutoBackupService.performBackupIfNeeded(in: modelContext)

            if healthKitService.shouldPresentOnboarding {
                showHealthKitOnboarding = true
            } else if healthKitService.isAutoSyncEnabled {
                _ = await healthKitService.refreshAnthropometryIfAutoSyncEnabled(in: modelContext)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            AutoBackupService.performBackupIfNeeded(in: modelContext)

            guard healthKitService.isAutoSyncEnabled,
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
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .status:
            StatusView()
        case .workouts:
            AddWorkoutView()
        case .jumps:
            AddJumpRecordView()
        case .sprints:
            SprintView()
        case .progress:
            ProgressDashboardView()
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
