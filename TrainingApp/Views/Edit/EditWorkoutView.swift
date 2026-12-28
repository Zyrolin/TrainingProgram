import Foundation
import SwiftData
import SwiftUI

struct EditWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    let workout: WorkoutRecord

    @State private var workoutName: String
    @State private var workoutDate: Date
    @State private var draftExercises: [WorkoutDraftExercise]
    @State private var builderDraft: WorkoutDraftExercise = Self.makeEmptyBuilderDraft()

    @State private var showError = false
    @State private var errorMessage = ""

    init(workout: WorkoutRecord) {
        self.workout = workout
        _workoutName = State(initialValue: workout.name)
        _workoutDate = State(initialValue: workout.date)
        _draftExercises = State(initialValue: WorkoutDraftExercise.from(workout: workout))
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

    private var draftTotalVolume: Double {
        WorkoutDraftExercise.totalVolume(for: draftExercises)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Параметри тренування") {
                    TextField("Назва тренування", text: $workoutName)
                        .frame(minHeight: 36)

                    DatePicker(
                        "Дата та час",
                        selection: $workoutDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .frame(minHeight: 36)

                    HStack {
                        Text("Загальний об'єм")
                        Spacer()
                        Text("\(Int(draftTotalVolume.rounded())) кг")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.blue)
                    }
                    .frame(minHeight: 36)
                }

                Section("Додати нову вправу") {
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

                Section("Вправи в тренуванні (\(draftExercises.count))") {
                    if draftExercises.isEmpty {
                        Text("Немає вправ. Додайте хоча б одну вправу перед збереженням.")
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
                        deleteWorkout()
                    } label: {
                        Label("Видалити тренування", systemImage: "trash")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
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

        let hasPendingName = !builderDraft.trimmedName.isEmpty
        let hasPendingWeight = builderDraft.measurementType.usesWeight && builderDraft.setDrafts.contains {
            !$0.weightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if hasPendingName || hasPendingWeight {
            guard addNewDraftExercise() else { return }
        }

        guard !draftExercises.isEmpty else {
            presentError("Додайте хоча б одну вправу до тренування.")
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
            Exercise(exerciseName: "Присідання зі штангою на спині", weight: 100, sets: 4, reps: 5)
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
                AthleteProfile.self,
                CustomExercise.self
            ],
            inMemory: true
        )
}
