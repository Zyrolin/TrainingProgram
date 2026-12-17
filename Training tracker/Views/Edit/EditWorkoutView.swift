import Foundation
import SwiftData
import SwiftUI

struct EditWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]

    let workout: WorkoutRecord

    @State private var workoutName: String
    @State private var workoutDate: Date
    @State private var draftExercises: [WorkoutDraftExercise]

    @State private var newExerciseName: String = ""
    @State private var newExerciseWeight: String = ""
    @State private var newExerciseSets: Int = 3
    @State private var newExerciseReps: Int = 8

    @State private var showError = false
    @State private var errorMessage = ""

    init(workout: WorkoutRecord) {
        self.workout = workout
        _workoutName = State(initialValue: workout.name)
        _workoutDate = State(initialValue: workout.date)
        _draftExercises = State(initialValue: WorkoutDraftExercise.from(workout: workout))
    }

    private var suggestedExerciseNames: [String] {
        WorkoutAnalytics.uniqueExerciseNames(from: workouts, templates: templates)
    }

    private var draftTotalVolume: Double {
        WorkoutDraftExercise.totalVolume(for: draftExercises)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Параметри тренування") {
                    TextField("Назва тренування", text: $workoutName)

                    DatePicker(
                        "Дата та час",
                        selection: $workoutDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    HStack {
                        Text("Загальний об'єм")
                        Spacer()
                        Text("\(Int(draftTotalVolume.rounded())) кг")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.blue)
                    }
                }

                Section("Додати нову вправу") {
                    TextField("Назва вправи (напр. Жим лежачи)", text: $newExerciseName)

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

                Section("Вправи в тренуванні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("Немає вправ. Додайте хоча б одну вправу перед збереженням.")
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
                        deleteWorkout()
                    } label: {
                        Label("Видалити тренування", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Редагувати тренування")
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

        let hasPendingName = !newExerciseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPendingWeight = !newExerciseWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if hasPendingName || hasPendingWeight {
            guard addNewDraftExercise() else { return }
        }

        guard !draftExercises.isEmpty else {
            presentError("Додайте хоча б одну вправу до тренування.")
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

        let updated = WorkoutAnalytics.updateWorkout(
            workout,
            name: workoutName,
            date: workoutDate,
            drafts: draftExercises,
            in: modelContext
        )

        if updated {
            dismiss()
        } else {
            presentError("Не вдалося зберегти зміни тренування.")
        }
    }

    private func deleteWorkout() {
        AthleteProfile.dismissKeyboard()
        modelContext.delete(workout)
        try? modelContext.save()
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
    let previewWorkout = WorkoutRecord(
        exercises: [
            Exercise(exerciseName: "Присідання", weight: 100, sets: 4, reps: 5)
        ],
        name: "Силове тренування"
    )
    EditWorkoutView(workout: previewWorkout)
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
