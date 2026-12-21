import Foundation
import SwiftData
import SwiftUI

struct AddTemplateView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    var onTemplateSaved: ((Template) -> Void)?

    @State private var templateName: String = ""
    @State private var draftExercises: [WorkoutDraftExercise] = []

    @State private var exerciseNameInput: String = ""
    @State private var exerciseWeightInput: String = ""
    @State private var exerciseSets: Int = 3
    @State private var exerciseReps: Int = 8

    @State private var showError = false
    @State private var errorMessage = ""

    init(onTemplateSaved: ((Template) -> Void)? = nil) {
        self.onTemplateSaved = onTemplateSaved
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Назва шаблону") {
                    TextField("Наприклад: Вибухова сила / Ноги", text: $templateName)
                        .frame(minHeight: 36)
                }

                Section("Додати вправу до шаблону") {
                    ExerciseBuilderSectionContent(
                        exerciseName: $exerciseNameInput,
                        weightInput: $exerciseWeightInput,
                        sets: $exerciseSets,
                        reps: $exerciseReps,
                        workouts: workouts,
                        templates: templates,
                        customExercises: customExercises,
                        addButtonTitle: "Додати вправу",
                        onAddExercise: { addDraftExercise() }
                    )
                }

                Section("Вправи в шаблоні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("Поки що немає вправ. Можна додати вище або зберегти порожній шаблон.")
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
                    }
                }
            }
            .navigationTitle("Новий шаблон")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") {
                        AthleteProfile.dismissKeyboard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        saveTemplate()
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
            weightInput: exerciseWeightInput,
            sets: exerciseSets,
            reps: exerciseReps
        )
        guard candidate.parsedWeight != nil else {
            presentError("Введіть коректну вагу в кілограмах.")
            return false
        }

        draftExercises.append(candidate)
        exerciseNameInput = ""
        exerciseWeightInput = ""
        return true
    }

    private func saveTemplate() {
        AthleteProfile.dismissKeyboard()

        let cleanTitle = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            presentError("Введіть назву шаблону.")
            return
        }

        let hasPendingName = !exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPendingWeight = !exerciseWeightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasPendingName || hasPendingWeight {
            guard addDraftExercise() else { return }
        }

        var exercises: [Exercise] = []
        for draft in draftExercises {
            guard !draft.trimmedName.isEmpty else {
                presentError("Назва вправи не може бути порожньою.")
                return
            }
            guard let built = draft.makeExercise() else {
                presentError("Перевірте коректність ваги у вправі «\(draft.trimmedName)».")
                return
            }
            exercises.append(built)
        }

        let template = Template(name: cleanTitle, exercises: exercises)
        modelContext.insert(template)
        try? modelContext.save()

        onTemplateSaved?(template)
        dismiss()
    }

    private func presentError(_ message: String) {
        errorMessage = message
        Task { @MainActor in
            showError = true
        }
    }
}

#Preview {
    AddTemplateView()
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
