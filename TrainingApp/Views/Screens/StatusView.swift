import Foundation
import SwiftData
import SwiftUI

/// Головна вкладка «Стан»: огляд поточного стану атлета (ЦНС, EUR, PR, остання активність).
struct StatusView: View {
    @Environment(HealthKitService.self) private var envHealthKitService: HealthKitService?

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \JumpRecord.date, order: .reverse) private var jumpRecords: [JumpRecord]
    @Query(sort: \SprintRecord.date, order: .reverse) private var sprintRecords: [SprintRecord]
    @Query private var profiles: [AthleteProfile]

    @State private var fallbackHealthKitService = HealthKitService()
    @State private var showAssistant = false

    private var activeHealthKitService: HealthKitService {
        envHealthKitService ?? fallbackHealthKitService
    }

    private var currentProfile: AthleteProfile? {
        profiles.first
    }

    private var bodyWeightKg: Double? {
        currentProfile?.bodyWeightKg
    }

    private var activitySummary: AthleteActivitySummary {
        StatusAnalytics.activitySummary(
            workouts: workouts,
            jumps: jumpRecords,
            sprints: sprintRecords
        )
    }

    private var cnsReadiness: CNSReadinessSummary? {
        JumpAnalytics.cnsReadiness(from: jumpRecords)
    }

    private var eurSummary: EURSummary? {
        JumpAnalytics.eccentricUtilizationRatio(from: jumpRecords)
    }

    private var readinessAssessment: AthleteReadinessAssessment {
        StatusAnalytics.readinessAssessment(
            workouts: workouts,
            jumps: jumpRecords,
            sprints: sprintRecords,
            recoverySnapshot: activeHealthKitService.recoverySnapshot
        )
    }

    private var jumpPRsByID: [String: JumpRecord] {
        JumpAnalytics.personalRecordsByJumpID(from: jumpRecords)
    }

    private var bestSprintsByDistance: [Double: SprintRecord] {
        StatusAnalytics.bestSprintsByDistance(from: sprintRecords)
    }

    var body: some View {
        NavigationStack {
            List {
                overviewSection
                assistantSection
                readinessSection
                jumpRecordsSection
                sprintSection
                recentActivitySection
            }
            .navigationTitle("Стан")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showAssistant = true
                    } label: {
                        Image(systemName: "sparkles")
                    }
                    .accessibilityLabel("Офлайн-асистент тренувань")
                }
            }
            .profileToolbar()
            .task {
                if activeHealthKitService.isAutoSyncEnabled && activeHealthKitService.recoverySnapshot == nil {
                    _ = await activeHealthKitService.refreshRecoveryMetrics()
                }
            }
            .sheet(isPresented: $showAssistant) {
                TrainingAssistantView()
            }
        }
    }

    // MARK: - Секції

    private var overviewSection: some View {
        let summary = activitySummary
        return Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(greetingText)
                    .font(.title3.weight(.semibold))

                HStack {
                    metricPill(title: "Тренувань", value: "\(summary.workoutsInWindow)")
                    metricPill(title: "Стрибків", value: "\(summary.jumpsInWindow)")
                    metricPill(title: "Спринтів", value: "\(summary.sprintsInWindow)")
                }

                Label(
                    "Остання активність: \(summary.lastActivityDescription().lowercased())",
                    systemImage: "clock"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if bodyWeightKg == nil {
                    Label(
                        "Вкажіть вагу в профілі (іконка праворуч угорі), щоб бачити потужність стрибків.",
                        systemImage: "scalemass"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Огляд за \(summary.windowDays) днів")
        }
    }

    private var assistantSection: some View {
        Section("Офлайн-помічник") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Асистент тренувань")
                            .font(.subheadline.weight(.semibold))
                        Text("Аналіз ЦНС та EUR, підбір базових вправ і генерація шаблонів 100% офлайн.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    showAssistant = true
                } label: {
                    Label("Відкрити чат-асистента", systemImage: "bubble.left.and.sparkles.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 4)
        }
    }

    private var readinessSection: some View {
        Section("Готовність та відновлення") {
            AthleteReadinessChartCard(
                assessment: readinessAssessment,
                isHealthKitAvailable: activeHealthKitService.isAvailable,
                isSyncing: activeHealthKitService.isSyncing,
                onRefreshHealthKit: {
                    let service = activeHealthKitService
                    Task {
                        _ = await service.refreshRecoveryMetrics(requestAuthorizationIfNeeded: true)
                    }
                }
            )
            CNSReadinessCard(readiness: cnsReadiness)
            if let eur = eurSummary {
                EURSummaryCard(eur: eur)
            }
        }
    }

    private var jumpRecordsSection: some View {
        Section("Стрибки — особисті рекорди") {
            JumpPersonalRecordsGrid(
                personalRecordsByJumpID: jumpPRsByID,
                bodyWeightKg: bodyWeightKg
            )
        }
    }

    private var sprintSection: some View {
        Section("Спринти — найкращі результати") {
            SprintPersonalRecordsGrid(bestSprintsByDistance: bestSprintsByDistance)

            if let lastSprint = sprintRecords.first {
                let segments = SprintAnalytics.buildSegments(for: lastSprint)
                let peak = segments.count > 1 ? SprintAnalytics.peakSegment(in: segments) : nil
                VStack(alignment: .leading, spacing: 4) {
                    Text("Останній забіг")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(
                        "\(SprintHistoryRow.formatDistance(lastSprint.distance)) м — \(SprintStopwatch.formatTime(lastSprint.time)) с • \(String(format: "%.2f м/с", lastSprint.averageSpeedMPS))"
                    )
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    if let peak {
                        Text(String(format: "Пікова швидкість: %.2f м/с (%@)", peak.speedMPS, peak.rangeTitle))
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var recentActivitySection: some View {
        Section("Остання активність") {
            if let workout = workouts.first {
                activityRow(
                    icon: AppTab.workouts.systemImage,
                    tint: .green,
                    title: workout.name,
                    detail: "\(Int(workout.totalWeight.rounded())) кг • Вправ: \(workout.exercises.count)",
                    date: workout.date
                )
            }
            if let jumpRecord = jumpRecords.first {
                let jump = jumpRecord.jumpDefinition
                activityRow(
                    icon: AppTab.jumps.systemImage,
                    tint: .blue,
                    title: jump.title,
                    detail: jump.formattedHeight(for: jumpRecord),
                    date: jumpRecord.date
                )
            }
            if let sprint = sprintRecords.first {
                activityRow(
                    icon: AppTab.sprints.systemImage,
                    tint: .orange,
                    title: "Спринт \(SprintHistoryRow.formatDistance(sprint.distance)) м",
                    detail: "\(SprintStopwatch.formatTime(sprint.time)) с",
                    date: sprint.date
                )
            }
            if workouts.isEmpty && jumpRecords.isEmpty && sprintRecords.isEmpty {
                ContentUnavailableView(
                    "Ще немає записів",
                    systemImage: "sparkles",
                    description: Text("Збережіть тренування, стрибок або спринт, щоб побачити огляд стану.")
                )
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Допоміжні

    private var greetingText: String {
        if let name = currentProfile?.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return "Привіт, \(name)!"
        }
        return "Привіт!"
    }

    private func metricPill(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private func activityRow(icon: String, tint: Color, title: String, detail: String, date: Date) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(date, format: .dateTime.day().month().year())
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    StatusView()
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
