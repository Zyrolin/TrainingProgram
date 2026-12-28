import Foundation
import SwiftData
import SwiftUI

struct EditTemplateView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    let template: Template
    var onTemplateDeleted: (() -> Void)?

    @State private var templateName: String
    @State private var draftExercises: [WorkoutDraftExercise]
    @State private var builderDraft: WorkoutDraftExercise = Self.makeEmptyBuilderDraft()

    @State private var showError = false
    @State private var errorMessage = ""

    init(template: Template, onTemplateDeleted: (() -> Void)? = nil) {
        self.template = template
        self.onTemplateDeleted = onTemplateDeleted
        _templateName = State(initialValue: template.name)
        _draftExercises = State(initialValue: WorkoutDraftExercise.from(template: template))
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
                        onAddExercise: { addNewDraftExercise() }
                    )
                }

                Section("Вправи в шаблоні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("У шаблоні поки немає вправ.")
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

                Section {
                    Button(role: .destructive) {
                        deleteTemplate()
                    } label: {
                        Label("Видалити шаблон", systemImage: "trash")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
            }
            .navigationTitle("Редагувати шаблон")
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
                        saveChanges()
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
    private func addNewDraftExercise() -> Bool {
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

    private func saveChanges() {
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
            guard addNewDraftExercise() else { return }
        }

        for draft in draftExercises {
            if draft.trimmedName.isEmpty {
                presentError("Оберіть вправу з бази для кожного рядка шаблону.")
                return
            }
            if draft.parsedSetWeights == nil {
                presentError("Перевірте коректність ваги у вправі «\(draft.trimmedName)».")
                return
            }
        }

        let updated = WorkoutAnalytics.updateTemplate(
            template,
            name: cleanTitle,
            drafts: draftExercises,
            in: modelContext
        )

        if updated {
            dismiss()
        } else {
            presentError("Не вдалося зберегти шаблон.")
        }
    }

    private func deleteTemplate() {
        AthleteProfile.dismissKeyboard()
        modelContext.delete(template)
        try? modelContext.save()
        onTemplateDeleted?()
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
    let previewTemplate = Template(
        name: "Вибухова сила",
        exercises: [
            Exercise(exerciseName: "Взяття штанги на груди", weight: 70, sets: 4, reps: 3)
        ]
    )
    EditTemplateView(template: previewTemplate)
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
