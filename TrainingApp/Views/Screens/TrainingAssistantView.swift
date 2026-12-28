import Foundation
import SwiftData
import SwiftUI

struct TrainingAssistantView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \JumpRecord.date, order: .reverse) private var jumpRecords: [JumpRecord]
    @Query(sort: \SprintRecord.date, order: .reverse) private var sprintRecords: [SprintRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]
    @Query private var profiles: [AthleteProfile]

    let currentDraftExercises: [WorkoutDraftExercise]
    let initialQuickPrompt: AssistantQuickPrompt?
    let onAddExerciseToWorkout: ((WorkoutDraftExercise) -> Void)?
    let onApplyPlanToWorkout: ((AssistantWorkoutPlan, Template?) -> Void)?

    @State private var assistantService = TrainingAssistantService()
    @State private var inputText = ""
    @State private var addedSessionExerciseKeys: Set<String> = []
    @State private var didRunInitialPrompt = false

    init(
        currentDraftExercises: [WorkoutDraftExercise] = [],
        initialQuickPrompt: AssistantQuickPrompt? = nil,
        onAddExerciseToWorkout: ((WorkoutDraftExercise) -> Void)? = nil,
        onApplyPlanToWorkout: ((AssistantWorkoutPlan, Template?) -> Void)? = nil
    ) {
        self.currentDraftExercises = currentDraftExercises
        self.initialQuickPrompt = initialQuickPrompt
        self.onAddExerciseToWorkout = onAddExerciseToWorkout
        self.onApplyPlanToWorkout = onApplyPlanToWorkout

        let existingKeys = Set(
            currentDraftExercises
                .map(\.trimmedName)
                .filter { !$0.isEmpty }
                .map { WorkoutAnalytics.normalizedExerciseKey($0) }
        )
        _addedSessionExerciseKeys = State(initialValue: existingKeys)
    }

    private var contextSnapshot: AssistantContextSnapshot {
        var effectiveDrafts = currentDraftExercises
        for key in addedSessionExerciseKeys where !effectiveDrafts.contains(where: {
            WorkoutAnalytics.normalizedExerciseKey($0.trimmedName) == key
        }) {
            if let item = ExerciseCatalog.mergedExercises(customExercises: customExercises).first(where: {
                WorkoutAnalytics.normalizedExerciseKey($0.name) == key
            }) {
                effectiveDrafts.append(
                    WorkoutDraftExercise(
                        name: item.name,
                        equipment: item.equipment,
                        measurementType: item.measurementType,
                        setDrafts: []
                    )
                )
            }
        }

        return AssistantContextSnapshot.build(
            workouts: workouts,
            jumps: jumpRecords,
            sprints: sprintRecords,
            templates: templates,
            customExercises: customExercises,
            profile: profiles.first,
            currentDraftExercises: effectiveDrafts
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusHeaderBar
                Divider()
                messagesScrollArea
                Divider()
                quickPromptsBar
                composerBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Асистент тренувань")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрити") {
                        AthleteProfile.dismissKeyboard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        assistantService.resetConversation()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel("Очистити чат")
                    .disabled(assistantService.isResponding)
                }
            }
            .task {
                guard !didRunInitialPrompt, let initialQuickPrompt else { return }
                didRunInitialPrompt = true
                await submitPrompt(initialQuickPrompt.promptText)
            }
        }
    }

    // MARK: - Верхня панель статусу

    private var statusHeaderBar: some View {
        let mode = assistantService.activeBackendMode
        return HStack(spacing: 8) {
            Label(mode.badgeTitle, systemImage: mode.iconName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.blue)

            Spacer()

            if !currentDraftExercises.isEmpty {
                Text("У сесії: \(addedSessionExerciseKeys.count) впр.")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.15), in: Capsule())
                    .foregroundStyle(.green)
            } else {
                Text("100% на пристрої")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground))
    }

    // MARK: - Повідомлення чату

    private var messagesScrollArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(assistantService.messages) { message in
                        AssistantMessageBubbleView(
                            message: message,
                            addedExerciseNames: addedSessionExerciseKeys,
                            onAddExerciseToSession: onAddExerciseToWorkout.map { addHandler in
                                { recommended in
                                    let draft = recommended.makeWorkoutDraftExercise(history: workouts)
                                    addHandler(draft)
                                    addedSessionExerciseKeys.insert(
                                        WorkoutAnalytics.normalizedExerciseKey(recommended.exerciseName)
                                    )
                                }
                            },
                            onSavePlanAsTemplate: { plan, customTitle in
                                _ = assistantService.savePlanAsTemplate(
                                    plan,
                                    customName: customTitle,
                                    history: workouts,
                                    forMessageID: message.id,
                                    in: modelContext
                                )
                            },
                            onApplyPlanToWorkout: onApplyPlanToWorkout.map { applyHandler in
                                { plan, customTitle in
                                    let savedTemplate: Template?
                                    if let existingName = message.savedTemplateName,
                                       let found = templates.first(where: { $0.name == existingName }) {
                                        savedTemplate = found
                                    } else {
                                        savedTemplate = assistantService.savePlanAsTemplate(
                                            plan,
                                            customName: customTitle,
                                            history: workouts,
                                            forMessageID: message.id,
                                            in: modelContext
                                        )
                                    }
                                    applyHandler(plan, savedTemplate)
                                    dismiss()
                                }
                            }
                        )
                        .id(message.id)
                    }

                    if assistantService.isResponding {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Аналізую локальну історію...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .id("typing-indicator")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: assistantService.messages.count) { _, _ in
                if let lastID = assistantService.messages.last?.id {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    // MARK: - Швидкі запити та поле вводу

    private var quickPromptsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(AssistantQuickPrompt.allCases) { quickPrompt in
                    Button {
                        Task {
                            await submitPrompt(quickPrompt.promptText)
                        }
                    } label: {
                        Label(quickPrompt.chipTitle, systemImage: quickPrompt.iconName)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Color(.secondarySystemGroupedBackground),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(assistantService.isResponding)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    private var composerBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(
                "Запитайте про вправи або попросіть план...",
                text: $inputText,
                axis: .vertical
            )
            .lineLimit(1...4)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))

            Button {
                let pending = inputText
                inputText = ""
                Task {
                    await submitPrompt(pending)
                }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
            }
            .disabled(
                inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || assistantService.isResponding
            )
            .accessibilityLabel("Надіслати повідомлення")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .padding(.top, 2)
    }

    private func submitPrompt(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        AthleteProfile.dismissKeyboard()
        let snapshot = contextSnapshot
        _ = await assistantService.sendMessage(trimmed, context: snapshot)
    }
}

#Preview {
    TrainingAssistantView()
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
