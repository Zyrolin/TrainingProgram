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
    @State private var showAddTemplate = false
    @State private var templateToEdit: Template?
    @State private var workoutToEdit: WorkoutRecord?

    @State private var customWorkoutName: String = ""
    @State private var draftExercises: [WorkoutDraftExercise] = []

    @State private var exerciseNameInput: String = ""
    @State private var weightInput: String = ""
    @State private var setsInput: Int = 3
    @State private var repsInput: Int = 8

    @State private var fallbackHealthKitService = HealthKitService()
    @State private var lastCompletedWorkout: WorkoutRecord?
    @State private var isLastWorkoutExportedToHealthKit = false
    @State private var showError = false
    @State private var errorMessage = ""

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
                historySection
            }
            .navigationTitle("Тренування")
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: selectedTemplate) { _, newTemplate in
                applySelectedTemplate(newTemplate)
            }
            .sheet(isPresented: $showAddTemplate) {
                AddTemplateView { newTemplate in
                    selectedTemplate = newTemplate
                }
            }
            .sheet(item: $templateToEdit, onDismiss: {
                if let selectedTemplate {
                    applySelectedTemplate(selectedTemplate)
                }
            }) { template in
                EditTemplateView(template: template) {
                    if selectedTemplate?.persistentModelID == template.persistentModelID {
                        selectedTemplate = nil
                    }
                }
            }
            .sheet(item: $workoutToEdit) { workout in
                EditWorkoutView(workout: workout)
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
        Section("Шаблони тренувань") {
            Picker("Шаблон", selection: $selectedTemplate) {
                Text("Не використовувати").tag(nil as Template?)
                ForEach(templates) { template in
                    Text(template.name).tag(template as Template?)
                }
            }
            .frame(minHeight: 36)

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
                exerciseName: $exerciseNameInput,
                weightInput: $weightInput,
                sets: $setsInput,
                reps: $repsInput,
                workouts: workouts,
                templates: templates,
                customExercises: customExercises,
                addButtonTitle: "Додати вправу до тренування",
                onAddExercise: { addDraftExercise() }
            )
        }
    }

    private var draftExercisesSection: some View {
        Section {
            if draftExercises.isEmpty {
                Text("Список вправ порожній. Додайте вправу вище або оберіть шаблон.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach($draftExercises) { $draft in
                    let targetID = draft.id
                    DraftExerciseEditorRow(draft: $draft) {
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

    private var historySection: some View {
        Section("Історія тренувань") {
            if workouts.isEmpty {
                ContentUnavailableView(
                    "Немає записаних тренувань",
                    systemImage: "dumbbell",
                    description: Text("Додайте вправи або оберіть шаблон вище, щоб зберегти перше тренування.")
                )
                .frame(maxWidth: .infinity)
            } else {
                ForEach(workouts) { workout in
                    Button {
                        workoutToEdit = workout
                    } label: {
                        workoutRow(workout)
                    }
                    .buttonStyle(.borderless)
                    .tint(.primary)
                }
                .onDelete(perform: deleteWorkouts)
            }
        }
    }

    private func workoutRow(_ workout: WorkoutRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(workout.name)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                if workout.totalWeight > 0 {
                    Text("\(Int(workout.totalWeight.rounded())) кг")
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.15), in: Capsule())
                        .foregroundStyle(.green)
                }

                Text(workout.date, format: .dateTime.day().month().year())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if workout.exercises.isEmpty {
                Text("Без вправ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(workout.exercises) { exercise in
                    HStack {
                        Text(exercise.exerciseName)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(exercise.weight, specifier: "%.1f") кг | \(exercise.sets)×\(exercise.reps)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    // MARK: - Логіка

    private func applySelectedTemplate(_ template: Template?) {
        if let template {
            customWorkoutName = template.name
            draftExercises = WorkoutDraftExercise.from(template: template)
        } else {
            customWorkoutName = ""
            draftExercises = []
        }
    }

    @discardableResult
    private func addDraftExercise() -> Bool {
        AthleteProfile.dismissKeyboard()

        let cleanName = exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            presentError("Введіть назву вправи.")
            return false
        }

        let candidate = WorkoutDraftExercise(
            name: cleanName,
            weightInput: weightInput,
            sets: setsInput,
            reps: repsInput
        )
        guard candidate.parsedWeight != nil else {
            presentError("Введіть коректну вагу в кілограмах.")
            return false
        }

        draftExercises.append(candidate)
        exerciseNameInput = ""
        weightInput = ""
        return true
    }

    private func saveWorkout() {
        AthleteProfile.dismissKeyboard()

        let hasPendingName = !exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPendingWeight = !weightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if hasPendingName || hasPendingWeight {
            guard addDraftExercise() else { return }
        }

        guard !draftExercises.isEmpty else {
            presentError("Додайте хоча б одну вправу або оберіть шаблон із вправами.")
            return
        }

        for draft in draftExercises {
            if draft.trimmedName.isEmpty {
                presentError("Назва вправи не може бути порожньою.")
                return
            }
            if draft.parsedWeight == nil {
                presentError("Перевірте коректність ваги у вправі «\(draft.trimmedName)».")
                return
            }
        }

        let fallbackName = selectedTemplate?.name ?? "Тренування без шаблону"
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

        exerciseNameInput = ""
        weightInput = ""
        setsInput = 3
        repsInput = 8

        if let selectedTemplate {
            applySelectedTemplate(selectedTemplate)
        } else {
            customWorkoutName = ""
            draftExercises = []
        }
    }

    private func deleteWorkouts(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(workouts[index])
            }
            try? modelContext.save()
        }
    }

    private func deleteTemplate(_ template: Template) {
        withAnimation {
            if selectedTemplate?.persistentModelID == template.persistentModelID {
                selectedTemplate = nil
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
