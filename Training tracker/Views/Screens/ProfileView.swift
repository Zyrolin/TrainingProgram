import SwiftData
import SwiftUI

/// Загальний екран профілю атлета (ім'я, зріст, вага, Apple Здоров'я), доступний з усіх вкладок.
struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HealthKitService.self) private var envHealthKitService: HealthKitService?

    @Query private var profiles: [AthleteProfile]

    @State private var fallbackHealthKitService = HealthKitService()

    private var activeHealthKitService: HealthKitService {
        envHealthKitService ?? fallbackHealthKitService
    }

    var body: some View {
        NavigationStack {
            List {
                AthleteProfileSection(
                    profile: profiles.first,
                    healthKitService: activeHealthKitService
                )
            }
            .navigationTitle("Профіль")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    ProfileView()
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
