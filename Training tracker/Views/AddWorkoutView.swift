import SwiftData
import SwiftUI

struct AddWorkoutView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \WorkoutRecord.date, order: .reverse) var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) var templates: [Template]

    @State private var selectedTemplate: Template?
    @State private var showAddTemplate = false
    @State private var customWorkoutName: String = ""
    @State private var weightInput: String = ""
    @State private var repsInput: String = ""
    @State private var setsInput: Int = 1

    var body: some View {
        NavigationStack {
            List {
                Section("Шаблони тренувань") {
                    Picker("Шаблон", selection: $selectedTemplate) {
                        Text("Не використовувати").tag(nil as Template?)
                        ForEach(templates) { template in
                            Text(template.name).tag(template as Template?)
                        }
                    }

                    if let selectedTemplate {
                        if selectedTemplate.execrcises.isEmpty {
                            Text("Шаблон без вправ")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(selectedTemplate.execrcises) { exercise in
                                HStack {
                                    Text(exercise.exerciseName)
                                        .font(.subheadline)
                                    Spacer()
                                    Text("\(exercise.weight, specifier: "%.1f") кг • \(exercise.sets)×\(exercise.reps)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        Button(role: .destructive) {
                            deleteTemplate(selectedTemplate)
                        } label: {
                            Label("Видалити обраний шаблон", systemImage: "trash")
                                .font(.subheadline)
                        }
                    }

                    Button {
                        showAddTemplate = true
                    } label: {
                        Label("Додати шаблон", systemImage: "plus.circle")
                    }
                }

                Section("Швидке тренування") {
                    if selectedTemplate == nil {
                        TextField("Назва тренування (необов'язково)", text: $customWorkoutName)

                        HStack {
                            TextField("Вага (кг)", text: $weightInput)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)

                            TextField("Повторення", text: $repsInput)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                        }

                        Stepper("Підходів: \(setsInput)", value: $setsInput, in: 1...20)
                    }

                    Button {
                        saveWorkout()
                    } label: {
                        Label("Розпочати тренування", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Section("Історія тренувань") {
                    if workouts.isEmpty {
                        ContentUnavailableView(
                            "Немає записаних тренувань",
                            systemImage: "dumbbell",
                            description: Text("Оберіть шаблон або додайте швидке тренування вище.")
                        )
                        .frame(maxWidth: .infinity)
                    } else {
                        ForEach(workouts) { workout in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(workout.name)
                                        .font(.headline)
                                    Spacer()
                                    Text(workout.date, format: .dateTime.day().month().year())
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                ForEach(workout.exercises) { exercise in
                                    HStack {
                                        Text(exercise.exerciseName)
                                            .font(.subheadline)
                                        Spacer()
                                        Text("\(exercise.weight, specifier: "%.1f") кг | \(exercise.sets)×\(exercise.reps)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .onDelete(perform: deleteWorkouts)
                    }
                }
            }
            .navigationTitle("Тренування")
            .sheet(isPresented: $showAddTemplate) {
                AddTemplateView { newTemplate in
                    selectedTemplate = newTemplate
                }
            }
        }
    }

    private func saveWorkout() {
        let workoutName: String
        let workoutExercises: [Exercise]

        if let template = selectedTemplate {
            workoutName = template.name
            workoutExercises = template.execrcises.map {
                Exercise(
                    exerciseName: $0.exerciseName,
                    weight: $0.weight,
                    sets: $0.sets,
                    reps: $0.reps
                )
            }
        } else {
            let trimmed = customWorkoutName.trimmingCharacters(in: .whitespacesAndNewlines)
            workoutName = trimmed.isEmpty ? "Тренування без шаблону" : trimmed
            let weight = SprintStopwatch.parseDecimal(weightInput) ?? 0.0
            let reps = Int(repsInput.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
            if weight > 0 || reps > 0 {
                workoutExercises = [
                    Exercise(exerciseName: "Присідання", weight: weight, sets: setsInput, reps: reps)
                ]
            } else {
                workoutExercises = []
            }
        }

        let session = WorkoutRecord(
            id: UUID(),
            exercises: workoutExercises,
            name: workoutName
        )

        modelContext.insert(session)
        try? modelContext.save()

        customWorkoutName = ""
        weightInput = ""
        repsInput = ""
        setsInput = 1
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
                AthleteProfile.self
            ],
            inMemory: true
        )
}
