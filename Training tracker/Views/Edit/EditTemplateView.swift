import Foundation
import SwiftData
import SwiftUI

struct EditTemplateView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]

    let template: Template
    var onTemplateDeleted: (() -> Void)?

    @State private var templateName: String
    @State private var draftExercises: [WorkoutDraftExercise]

    @State private var newExerciseName: String = ""
    @State private var newExerciseWeight: String = ""
    @State private var newExerciseSets: Int = 3
    @State private var newExerciseReps: Int = 8

    @State private var showError = false
    @State private var errorMessage = ""

    init(template: Template, onTemplateDeleted: (() -> Void)? = nil) {
        self.template = template
        self.onTemplateDeleted = onTemplateDeleted
        _templateName = State(initialValue: template.name)
        _draftExercises = State(initialValue: WorkoutDraftExercise.from(template: template))
    }

    private var suggestedExerciseNames: [String] {
        WorkoutAnalytics.uniqueExerciseNames(from: workouts, templates: templates)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Назва шаблону") {
                    TextField("Наприклад: Вибухова сила / Ноги", text: $templateName)
                }

                Section("Додати вправу до шаблону") {
                    TextField("Назва вправи (напр. Присідання)", text: $newExerciseName)

                    if !suggestedExerciseNames.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(suggestedExerciseNames, id: \.self) { suggestion in
                                    Button {
                                        newExerciseName = suggestion
                                    } label: {
                                        Text(suggestion)
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Color(.secondarySystemFill), in: Capsule())
                                            .foregroundStyle(.primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    HStack {
                        Text("Вага (кг)")
                        Spacer()
                        TextField("0", text: $newExerciseWeight)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                    }

                    Stepper("Підходи: \(newExerciseSets)", value: $newExerciseSets, in: 1...30)
                    Stepper("Повторення: \(newExerciseReps)", value: $newExerciseReps, in: 1...200)

                    Button {
                        addNewDraftExercise()
                    } label: {
                        Label("Додати вправу", systemImage: "plus.circle.fill")
                    }
                    .disabled(newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Вправи в шаблоні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("У шаблоні поки немає вправ.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach($draftExercises) { $draft in
                            DraftExerciseEditorRow(draft: $draft)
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
                    }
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
        let cleanName = newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            presentError("Введіть назву вправи.")
            return false
        }

        let candidate = WorkoutDraftExercise(
            name: cleanName,
            weightInput: newExerciseWeight,
            sets: newExerciseSets,
            reps: newExerciseReps
        )
        guard candidate.parsedWeight != nil else {
            presentError("Введіть коректну вагу в кілограмах.")
            return false
        }

        draftExercises.append(candidate)
        newExerciseName = ""
        newExerciseWeight = ""
        return true
    }

    private func saveChanges() {
        AthleteProfile.dismissKeyboard()

        let cleanTitle = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            presentError("Введіть назву шаблону.")
            return
        }

        let hasPendingName = !newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPendingWeight = !newExerciseWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasPendingName || hasPendingWeight {
            guard addNewDraftExercise() else { return }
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
            Exercise(exerciseName: "Взяття на груди", weight: 70, sets: 4, reps: 3)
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
                AthleteProfile.self
            ],
            inMemory: true
        )
}
