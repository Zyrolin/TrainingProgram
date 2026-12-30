import Foundation
import SwiftData
import SwiftUI

struct AddWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(HealthKitService.self) private var envHealthKitService: HealthKitService?
    @Environment(PhoneWatchWorkoutSyncService.self) private var envWatchSyncService: PhoneWatchWorkoutSyncService?

    @Query(sort: \WorkoutRecord.date, order: .reverse) var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    @State private var selectedTemplate: Template?
    @State private var repeatedWorkoutID: UUID?
    @State private var showAddTemplate = false
    @State private var templateToEdit: Template?
    @State private var showAssistant = false
    @State private var assistantInitialPrompt: AssistantQuickPrompt?

    @State private var customWorkoutName: String = ""
    @State private var draftExercises: [WorkoutDraftExercise] = []
    @State private var builderDraft: WorkoutDraftExercise = Self.makeEmptyBuilderDraft()
    @State private var workoutTracker = ActiveWorkoutTracker()

    @State private var fallbackHealthKitService = HealthKitService()
    @State private var lastCompletedWorkout: WorkoutRecord?
    @State private var lastCompletedDurationSeconds: TimeInterval?
    @State private var lastCompletedActivityType: WorkoutHealthActivityType = .defaultType
    @State private var isLastWorkoutExportedToHealthKit = false
    @State private var showError = false
    @State private var errorMessage = ""

    private static func makeEmptyBuilderDraft() -> WorkoutDraftExercise {
        WorkoutDraftExercise(
            name: "",
            setDrafts: WorkoutDraftExercise.makeUniformSetDrafts(
                weightInput: "",
                sets: 3,
                reps: 8
            )
        )
    }

    private var activeHealthKitService: HealthKitService {
        envHealthKitService ?? fallbackHealthKitService
    }

    private var draftTotalVolume: Double {
        WorkoutDraftExercise.totalVolume(for: draftExercises)
    }

    private var completionSummary: (
        completedSets: Int,
        totalSets: Int,
        completedExercises: Int,
        totalExercises: Int
    ) {
        WorkoutDraftExercise.completionProgress(for: draftExercises)
    }

    private var activeCompletedWorkout: WorkoutRecord? {
        guard let completed = lastCompletedWorkout,
              workouts.contains(where: { $0.id == completed.id }) else {
            return nil
        }
        return completed
    }

    private var activeRepeatedWorkout: WorkoutRecord? {
        guard let repeatedWorkoutID else { return nil }
        return workouts.first { $0.id == repeatedWorkoutID }
    }

    private var selectedTemplateBinding: Binding<Template?> {
        Binding(
            get: { selectedTemplate },
            set: { newTemplate in
                applySelectedTemplate(newTemplate)
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                templatesSection
                liveWorkoutSection
                workoutTitleSection
                exerciseBuilderSection
                draftExercisesSection
                saveWorkoutSection
                if let completedWorkout = activeCompletedWorkout {
                    completedWorkoutSection(completedWorkout)
                }
            }
            .navigationTitle("Тренування")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        assistantInitialPrompt = nil
                        showAssistant = true
                    } label: {
                        Image(systemName: "sparkles")
                    }
                    .accessibilityLabel("Офлайн-асистент тренувань")
                }
            }
            .profileToolbar()
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showAssistant) {
                TrainingAssistantView(
                    currentDraftExercises: draftExercises,
                    initialQuickPrompt: assistantInitialPrompt,
                    onAddExerciseToWorkout: { addedDraft in
                        draftExercises.append(addedDraft)
                    },
                    onApplyPlanToWorkout: { plan, savedTemplate in
                        if let savedTemplate {
                            applySelectedTemplate(savedTemplate)
                        } else {
                            selectedTemplate = nil
                            repeatedWorkoutID = nil
                            customWorkoutName = plan.title
                            draftExercises = plan.makeWorkoutDraftExercises(history: workouts)
                        }
                    }
                )
            }
            .sheet(isPresented: $showAddTemplate) {
                AddTemplateView { newTemplate in
                    applySelectedTemplate(newTemplate)
                }
            }
            .sheet(item: $templateToEdit, onDismiss: {
                if let selectedTemplate {
                    applySelectedTemplate(selectedTemplate)
                }
            }) { template in
                EditTemplateView(template: template) {
                    if selectedTemplate?.persistentModelID == template.persistentModelID {
                        applySelectedTemplate(nil)
                    }
                }
            }
            .alert("Помилка", isPresented: $showError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .onAppear {
                configureAppleWatchSync()
                syncActiveWorkoutToWatch()
            }
            .onChange(of: draftExercises) { _, _ in
                syncActiveWorkoutToWatch()
            }
            .onChange(of: customWorkoutName) { _, _ in
                syncActiveWorkoutToWatch()
            }
            .onChange(of: workoutTracker.isActive) { _, _ in
                syncActiveWorkoutToWatch()
            }
            .onChange(of: workoutTracker.selectedActivityType) { _, _ in
                syncActiveWorkoutToWatch()
            }
        }
    }

    // MARK: - Секції

    private var templatesSection: some View {
        Section {
            Picker("Шаблон", selection: selectedTemplateBinding) {
                Text("Не використовувати").tag(nil as Template?)
                ForEach(templates) { template in
                    Text(template.name).tag(template as Template?)
                }
            }
            .frame(minHeight: 36)

            if !workouts.isEmpty {
                Menu {
                    ForEach(Array(workouts.prefix(15))) { pastWorkout in
                        Button {
                            applyRepeatedWorkout(pastWorkout)
                        } label: {
                            let dateText = pastWorkout.date.formatted(date: .numeric, time: .omitted)
                            Text("\(pastWorkout.name) • \(dateText)")
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Label(
                            activeRepeatedWorkout.map { "Повтор: «\($0.name)»" }
                                ?? "Повторити виконане тренування",
                            systemImage: "arrow.clockwise.circle"
                        )
                        .font(.subheadline)

                        Spacer()

                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }

            if let selectedTemplate {
                Button {
                    templateToEdit = selectedTemplate
                } label: {
                    Label("Редагувати обраний шаблон", systemImage: "slider.horizontal.3")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)

                Button(role: .destructive) {
                    deleteTemplate(selectedTemplate)
                } label: {
                    Label("Видалити обраний шаблон", systemImage: "trash")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }

            Button {
                showAddTemplate = true
            } label: {
                Label("Додати шаблон", systemImage: "plus.circle")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            Button {
                assistantInitialPrompt = nil
                showAssistant = true
            } label: {
                Label("Згенерувати план з офлайн-асистентом", systemImage: "sparkles")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        } header: {
            Text("Шаблони тренувань")
        } footer: {
            if selectedTemplate != nil || activeRepeatedWorkout != nil {
                Text("Робочі ваги та повтори підтягнуто з останнього виконання кожної вправи.")
            }
        }
    }

    private var liveWorkoutSection: some View {
        Section("Режим тренування та Apple Здоров'я") {
            if workoutTracker.isActive {
                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(.green)
                                    .frame(width: 10, height: 10)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Тренування триває")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.green)

                                    Text(
                                        workoutTracker.isHealthSessionRunning
                                            ? "Apple Здоров'я: \(workoutTracker.selectedActivityType.title)"
                                            : "Локальний таймер • \(workoutTracker.selectedActivityType.title)"
                                    )
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            Text(
                                ActiveWorkoutTracker.formatElapsedTime(
                                    workoutTracker.elapsedSeconds(at: context.date)
                                )
                            )
                            .font(.title2.bold().monospacedDigit())
                            .foregroundStyle(.primary)
                        }

                        if completionSummary.totalSets > 0 {
                            ProgressView(
                                value: Double(completionSummary.completedSets),
                                total: Double(max(1, completionSummary.totalSets))
                            )
                            .tint(.green)

                            HStack {
                                Text("Підходи: \(completionSummary.completedSets)/\(completionSummary.totalSets)")
                                Spacer()
                                Text("Вправи: \(completionSummary.completedExercises)/\(completionSummary.totalExercises)")
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }

                        Button(role: .destructive) {
                            cancelLiveWorkoutSession()
                        } label: {
                            Label("Скасувати таймер тренування", systemImage: "stop.circle")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.borderless)
                        .padding(.top, 2)
                    }
                    .padding(.vertical, 4)
                }
            } else {
                Picker("Тип у Здоров'ї", selection: $workoutTracker.selectedActivityType) {
                    ForEach(WorkoutHealthActivityType.allCases) { activityType in
                        Label(activityType.title, systemImage: activityType.iconName)
                            .tag(activityType)
                    }
                }
                .frame(minHeight: 36)

                Button {
                    startLiveWorkoutSession()
                } label: {
                    Label("Почати тренування", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
        }
    }

    private var workoutTitleSection: some View {
        Section("Нове тренування") {
            TextField("Назва тренування (необов'язково)", text: $customWorkoutName)
                .frame(minHeight: 36)
        }
    }

    private var exerciseBuilderSection: some View {
        Section("Додати вправу") {
            ExerciseBuilderSectionContent(
                builderDraft: $builderDraft,
                workouts: workouts,
                templates: templates,
                customExercises: customExercises,
                addButtonTitle: "Додати вправу до тренування",
                prefillFromHistory: true,
                onAddExercise: { addDraftExercise() }
            )
        }
    }

    private var draftExercisesSection: some View {
        Section {
            if draftExercises.isEmpty {
                Text("Список вправ порожній. Додайте вправу вище, оберіть шаблон або повторіть минуле тренування.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach($draftExercises) { $draft in
                    let targetID = draft.id
                    let isDone = draft.isExerciseCompleted
                    DraftExerciseEditorRow(
                        draft: $draft,
                        history: workouts,
                        prefillOnExerciseChange: true,
                        showCompletionControls: true
                    ) {
                        withAnimation {
                            draftExercises.removeAll { $0.id == targetID }
                        }
                    }
                    .listRowBackground(
                        isDone ? Color.green.opacity(0.11) : nil
                    )
                }
                .onDelete { offsets in
                    draftExercises.remove(atOffsets: offsets)
                }

                Button {
                    assistantInitialPrompt = .complementSession
                    showAssistant = true
                } label: {
                    Label("Порадити вправи для доповнення сесії", systemImage: "wand.and.stars")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)

                HStack {
                    Text("Загальний об'єм:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(draftTotalVolume.rounded())) кг")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.blue)
                }
                .frame(minHeight: 36)
            }
        } header: {
            if draftExercises.isEmpty {
                Text("Вправи поточного тренування (0)")
            } else {
                Text("Вправи поточного тренування (\(completionSummary.completedExercises)/\(draftExercises.count) виконано)")
            }
        }
    }

    private var saveWorkoutSection: some View {
        Section {
            Button {
                saveWorkout()
            } label: {
                Label(
                    workoutTracker.isActive
                        ? "Завершити і зберегти тренування"
                        : "Зберегти тренування",
                    systemImage: "checkmark.circle.fill"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(workoutTracker.isActive ? .green : .accentColor)
            .controlSize(.large)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private func completedWorkoutSection(_ workout: WorkoutRecord) -> some View {
        Section("Завершене тренування") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("«\(workout.name)» збережено")
                                .font(.subheadline.weight(.semibold))
                            HStack(spacing: 4) {
                                Text("\(Int(workout.totalWeight.rounded())) кг • Вправ: \(workout.exercises.count)")
                                if let duration = lastCompletedDurationSeconds {
                                    Text("• \(ActiveWorkoutTracker.formatElapsedTime(duration))")
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }

                    Spacer()

                    Button {
                        withAnimation {
                            lastCompletedWorkout = nil
                            lastCompletedDurationSeconds = nil
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Приховати картку завершеного тренування")
                }

                if activeHealthKitService.isAvailable {
                    if isLastWorkoutExportedToHealthKit {
                        Label(
                            "Збережено в Apple Здоров'я (\(lastCompletedActivityType.title))",
                            systemImage: "checkmark.seal.fill"
                        )
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.green)
                    } else {
                        Button {
                            let service = activeHealthKitService
                            let activityType = lastCompletedActivityType
                            let duration = lastCompletedDurationSeconds
                            Task {
                                let exported = await service.exportWorkout(
                                    workout,
                                    activityType: activityType,
                                    durationSeconds: duration
                                )
                                if exported || service.isWorkoutExported(workout) {
                                    isLastWorkoutExportedToHealthKit = true
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if activeHealthKitService.isSyncing {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "heart.text.square.fill")
                                }
                                Text("Експортувати тренування в Apple Здоров'я")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.pink)
                        .disabled(activeHealthKitService.isSyncing)
                    }

                    if activeHealthKitService.isErrorStatus,
                       let message = activeHealthKitService.statusMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Логіка

    private func startLiveWorkoutSession() {
        AthleteProfile.dismissKeyboard()
        let startDate = Date()
        let activityType = workoutTracker.selectedActivityType
        withAnimation(.snappy) {
            workoutTracker.start(activityType: activityType, at: startDate)
        }

        guard activeHealthKitService.isAvailable else { return }
        let service = activeHealthKitService
        Task {
            let startedInHealth = await service.startLiveWorkout(
                activityType: activityType,
                startDate: startDate
            )
            workoutTracker.isHealthSessionRunning = startedInHealth
        }
    }

    private func cancelLiveWorkoutSession() {
        withAnimation(.snappy) {
            workoutTracker.cancel()
        }
        activeHealthKitService.cancelLiveWorkout()
    }

    private func applySelectedTemplate(_ template: Template?) {
        selectedTemplate = template
        repeatedWorkoutID = nil
        if let template {
            customWorkoutName = template.name
            draftExercises = WorkoutDraftExercise.from(template: template, history: workouts)
        } else {
            customWorkoutName = ""
            draftExercises = []
        }
    }

    private func applyRepeatedWorkout(_ workout: WorkoutRecord) {
        selectedTemplate = nil
        repeatedWorkoutID = workout.id
        customWorkoutName = workout.name
        draftExercises = WorkoutDraftExercise.from(repeatingWorkout: workout, history: workouts)
    }

    @discardableResult
    private func addDraftExercise() -> Bool {
        AthleteProfile.dismissKeyboard()

        guard !builderDraft.trimmedName.isEmpty else {
            presentError("Оберіть вправу з бази вправ.")
            return false
        }

        guard builderDraft.parsedSetWeights != nil else {
            presentError("Введіть коректну вагу в кілограмах у кожному підході.")
            return false
        }

        let added = WorkoutDraftExercise(
            name: builderDraft.trimmedName,
            equipment: builderDraft.equipment,
            measurementType: builderDraft.measurementType,
            setDrafts: builderDraft.setDrafts
        )
        draftExercises.append(added)
        builderDraft = Self.makeEmptyBuilderDraft()
        return true
    }

    private func saveWorkout() {
        AthleteProfile.dismissKeyboard()

        let hasPendingName = !builderDraft.trimmedName.isEmpty
        let hasPendingWeight = builderDraft.measurementType.usesWeight && builderDraft.setDrafts.contains {
            !$0.weightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if hasPendingName || hasPendingWeight {
            guard addDraftExercise() else { return }
        }

        guard !draftExercises.isEmpty else {
            presentError("Додайте хоча б одну вправу або оберіть шаблон із вправами.")
            return
        }

        for draft in draftExercises {
            if draft.trimmedName.isEmpty {
                presentError("Оберіть вправу з бази для кожного рядка тренування.")
                return
            }
            if draft.parsedSetWeights == nil {
                presentError("Перевірте коректність ваги у вправі «\(draft.trimmedName)».")
                return
            }
        }

        let now = Date()
        let activeActivityType = workoutTracker.selectedActivityType
        let finishedSession = workoutTracker.stop(at: now)
        let workoutRecordDate = finishedSession?.startedAt ?? now

        let fallbackName = selectedTemplate?.name
            ?? activeRepeatedWorkout?.name
            ?? "Тренування без шаблону"
        guard let createdWorkout = WorkoutAnalytics.createWorkout(
            name: customWorkoutName,
            date: workoutRecordDate,
            drafts: draftExercises,
            defaultName: fallbackName,
            in: modelContext
        ) else {
            presentError("Не вдалося зберегти тренування.")
            return
        }

        withAnimation {
            lastCompletedWorkout = createdWorkout
            lastCompletedDurationSeconds = finishedSession?.durationSeconds
            lastCompletedActivityType = activeActivityType
            isLastWorkoutExportedToHealthKit = activeHealthKitService.isWorkoutExported(createdWorkout)
        }

        if let finishedSession, activeHealthKitService.isAvailable {
            let service = activeHealthKitService
            Task {
                let exported = await service.finishLiveWorkout(
                    for: createdWorkout,
                    activityType: activeActivityType,
                    startDate: finishedSession.startedAt,
                    endDate: now
                )
                if exported || service.isWorkoutExported(createdWorkout) {
                    isLastWorkoutExportedToHealthKit = true
                }
            }
        }

        builderDraft = Self.makeEmptyBuilderDraft()

        var updatedHistory = workouts
        if !updatedHistory.contains(where: { $0.id == createdWorkout.id }) {
            updatedHistory.insert(createdWorkout, at: 0)
        }

        if let selectedTemplate {
            customWorkoutName = selectedTemplate.name
            draftExercises = WorkoutDraftExercise.from(
                template: selectedTemplate,
                history: updatedHistory
            )
        } else {
            repeatedWorkoutID = nil
            customWorkoutName = ""
            draftExercises = []
        }
    }

    private func deleteTemplate(_ template: Template) {
        withAnimation {
            if selectedTemplate?.persistentModelID == template.persistentModelID {
                applySelectedTemplate(nil)
            }
            modelContext.delete(template)
            try? modelContext.save()
        }
    }

    private func presentError(_ message: String) {
        errorMessage = message
        Task { @MainActor in
            showError = true
        }
    }

    private func configureAppleWatchSync() {
        guard let watchService = envWatchSyncService else { return }
        watchService.activate()
        watchService.onSnapshotRequested = {
            syncActiveWorkoutToWatch()
        }
        watchService.onApplyWatchCommand = { command in
            var updatedDrafts = draftExercises
            let didMutate = PhoneWatchWorkoutSyncService.applyCommand(command, to: &updatedDrafts)
            if didMutate {
                withAnimation(.snappy) {
                    draftExercises = updatedDrafts
                }
            } else {
                syncActiveWorkoutToWatch()
            }
        }
    }

    private func syncActiveWorkoutToWatch() {
        guard let watchService = envWatchSyncService else { return }
        let trimmedCustom = customWorkoutName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle: String
        if !trimmedCustom.isEmpty {
            resolvedTitle = trimmedCustom
        } else if let selectedTemplate {
            resolvedTitle = selectedTemplate.name
        } else if let activeRepeatedWorkout {
            resolvedTitle = activeRepeatedWorkout.name
        } else {
            resolvedTitle = "Поточне тренування"
        }

        _ = watchService.publishActiveWorkout(
            workoutTitle: resolvedTitle,
            isTimerActive: workoutTracker.isActive,
            timerStartedAt: workoutTracker.startedAt,
            activityType: workoutTracker.selectedActivityType,
            draftExercises: draftExercises
        )
    }
}

#Preview {
    AddWorkoutView()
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
