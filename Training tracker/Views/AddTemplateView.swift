import Foundation
import SwiftData
import SwiftUI

struct AddTemplateView: View {
    private struct DraftExercise: Identifiable {
        let id = UUID()
        var name: String
        var weight: Double
        var sets: Int
        var reps: Int
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var onTemplateSaved: ((Template) -> Void)?

    @State private var templateName: String = ""
    @State private var draftExercises: [DraftExercise] = []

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
                }

                Section("Додати вправу до шаблону") {
                    TextField("Назва вправи (напр. Присідання)", text: $exerciseNameInput)

                    HStack {
                        Text("Вага (кг)")
                        Spacer()
                        TextField("0", text: $exerciseWeightInput)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 100)
                    }

                    Stepper("Підходи: \(exerciseSets)", value: $exerciseSets, in: 1...20)
                    Stepper("Повторення: \(exerciseReps)", value: $exerciseReps, in: 1...100)

                    Button {
                        addDraftExercise()
                    } label: {
                        Label("Додати вправу", systemImage: "plus.circle.fill")
                    }
                    .disabled(exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Вправи в шаблоні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("Поки що немає вправ. Можна додати вище або зберегти порожній шаблон.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(draftExercises) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.headline)
                                    Text("\(item.sets) × \(item.reps)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(item.weight, specifier: "%.1f") кг")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") {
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

    private func addDraftExercise() {
        let cleanName = exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            errorMessage = "Введіть назву вправи."
            showError = true
            return
        }

        let weightText = exerciseWeightInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let weight: Double
        if weightText.isEmpty {
            weight = 0
        } else if let parsed = SprintStopwatch.parseDecimal(weightText), parsed >= 0 {
            weight = parsed
        } else {
            errorMessage = "Введіть коректну вагу вправі."
            showError = true
            return
        }

        draftExercises.append(
            DraftExercise(
                name: cleanName,
                weight: weight,
                sets: exerciseSets,
                reps: exerciseReps
            )
        )

        exerciseNameInput = ""
        exerciseWeightInput = ""
    }

    private func saveTemplate() {
        let cleanTitle = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            errorMessage = "Введіть назву шаблону."
            showError = true
            return
        }

        // Якщо користувач ввів назву вправи, але забув натиснути «Додати вправу» — додаємо автоматично
        if !exerciseNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            addDraftExercise()
            if showError { return }
        }

        let exercises = draftExercises.map {
            Exercise(
                exerciseName: $0.name,
                weight: $0.weight,
                sets: $0.sets,
                reps: $0.reps
            )
        }

        let template = Template(name: cleanTitle, exercises: exercises)
        modelContext.insert(template)
        try? modelContext.save()

        onTemplateSaved?(template)
        dismiss()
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
                AthleteProfile.self
            ],
            inMemory: true
        )
}

