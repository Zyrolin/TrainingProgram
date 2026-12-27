import Foundation
import SwiftData
import SwiftUI

struct AddWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(HealthKitService.self) private var envHealthKitService: HealthKitService?

    @Query(sort: \WorkoutRecord.date, order: .reverse) var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    @State private var selectedTemplate: Template?
    @State private var repeatedWorkoutID: UUID?
    @State private var showAddTemplate = false
    @State private var templateToEdit: Template?

    @State private var customWorkoutName: String = ""
    @State private var draftExercises: [WorkoutDraftExercise] = []
    @State private var builderDraft: WorkoutDraftExercise = Self.makeEmptyBuilderDraft()

    @State private var fallbackHealthKitService = HealthKitService()
    @State private var lastCompletedWorkout: WorkoutRecord?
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
                workoutTitleSection
                exerciseBuilderSection
                draftExercisesSection
                saveWorkoutSection
                if let completedWorkout = activeCompletedWorkout {
                    completedWorkoutSection(completedWorkout)
                }
            }
            .navigationTitle("Тренування")
            .profileToolbar()
            .scrollDismissesKeyboard(.interactively)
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
        } header: {
            Text("Шаблони тренувань")
        } footer: {
            if selectedTemplate != nil || activeRepeatedWorkout != nil {
                Text("Робочі ваги та повтори підтягнуто з останнього виконання кожної вправи.")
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
                    DraftExerciseEditorRow(
                        draft: $draft,
                        history: workouts,
                        prefillOnExerciseChange: true
                    ) {
                        withAnimation {
                            draftExercises.removeAll { $0.id == targetID }
                        }
                    }
                }
                .onDelete { offsets in
                    draftExercises.remove(atOffsets: offsets)
                }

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
            Text("Вправи поточного тренування (\(draftExercises.count))")
        }
    }

    private var saveWorkoutSection: some View {
        Section {
            Button {
                saveWorkout()
            } label: {
                Label("Зберегти тренування", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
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
                            Text("\(Int(workout.totalWeight.rounded())) кг • Вправ: \(workout.exercises.count)")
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
                        Label("Експортовано в Apple Здоров'я", systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            let service = activeHealthKitService
                            Task {
                                let exported = await service.exportWorkout(workout)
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
            setDrafts: builderDraft.setDrafts
        )
        draftExercises.append(added)
        builderDraft = Self.makeEmptyBuilderDraft()
        return true
    }

    private func saveWorkout() {
        AthleteProfile.dismissKeyboard()

        let hasPendingName = !builderDraft.trimmedName.isEmpty
        let hasPendingWeight = builderDraft.setDrafts.contains {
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

        let fallbackName = selectedTemplate?.name
            ?? activeRepeatedWorkout?.name
            ?? "Тренування без шаблону"
        guard let createdWorkout = WorkoutAnalytics.createWorkout(
            name: customWorkoutName,
            drafts: draftExercises,
            defaultName: fallbackName,
            in: modelContext
        ) else {
            presentError("Не вдалося зберегти тренування.")
            return
        }

        withAnimation {
            lastCompletedWorkout = createdWorkout
            isLastWorkoutExportedToHealthKit = activeHealthKitService.isWorkoutExported(createdWorkout)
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
