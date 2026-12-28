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
    @State private var builderDraft: WorkoutDraftExercise = Self.makeEmptyBuilderDraft()

    @State private var showError = false
    @State private var errorMessage = ""

    init(onTemplateSaved: ((Template) -> Void)? = nil) {
        self.onTemplateSaved = onTemplateSaved
    }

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

    var body: some View {
        NavigationStack {
            Form {
                Section("Назва шаблону") {
                    TextField("Назва шаблону тренування", text: $templateName)
                        .frame(minHeight: 36)
                }

                Section("Додати вправу до шаблону") {
                    ExerciseBuilderSectionContent(
                        builderDraft: $builderDraft,
                        workouts: workouts,
                        templates: templates,
                        customExercises: customExercises,
                        addButtonTitle: "Додати вправу",
                        prefillFromHistory: true,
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

        guard !builderDraft.trimmedName.isEmpty else {
            presentError("Оберіть вправу з бази вправ.")
            return false
        }

        guard builderDraft.parsedSetWeights != nil else {
            presentError("Введіть коректну вагу в кілограмах у кожному підході.")
            return false
        }

        draftExercises.append(
            WorkoutDraftExercise(
                name: builderDraft.trimmedName,
                equipment: builderDraft.equipment,
                measurementType: builderDraft.measurementType,
                setDrafts: builderDraft.setDrafts
            )
        )
        builderDraft = Self.makeEmptyBuilderDraft()
        return true
    }

    private func saveTemplate() {
        AthleteProfile.dismissKeyboard()

        let cleanTitle = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            presentError("Введіть назву шаблону.")
            return
        }

        let hasPendingName = !builderDraft.trimmedName.isEmpty
        let hasPendingWeight = builderDraft.measurementType.usesWeight && builderDraft.setDrafts.contains {
            !$0.weightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if hasPendingName || hasPendingWeight {
            guard addDraftExercise() else { return }
        }

        var exercises: [Exercise] = []
        for draft in draftExercises {
            guard !draft.trimmedName.isEmpty else {
                presentError("Оберіть вправу з бази для кожного рядка шаблону.")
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
