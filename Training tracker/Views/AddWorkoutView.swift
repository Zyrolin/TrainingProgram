import SwiftUI
import SwiftData

struct AddWorkoutView: View {
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WorkoutRecord.date, order: .reverse) var workouts: [WorkoutRecord]

    
    @State private var weightInput: String = ""
    @State private var repsInput: String = ""
    
    
    var body: some View {
        NavigationStack {
            List {
                Section("Додати тренування") {
                    HStack {
                        TextField("Вага (кг)", text: $weightInput)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)

                        TextField("Повторення", text: $repsInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                    }

                    Button("Зберегти") {
                        saveWorkout()
                    }
                    .buttonStyle(.borderedProminent)
                }

                Section("Історія тренувань") {
                    ForEach(workouts) { workout in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(workout.date, format: .dateTime.day().month().year())
                                .font(.headline)

                            ForEach(workout.exercises) { exercise in
                                HStack {
                                    Text(exercise.exerciseName)
                                    Spacer()
                                    Text("\(exercise.weight, specifier: "%.1f") кг | \(exercise.sets)×\(exercise.reps)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Тренування")
        }
    }
    private func saveWorkout(){
        let weight = Double(weightInput) ?? 0.0
        let reps = Int(repsInput) ?? 0
        
        let squat = Exercise(exerciseName: "Присідання", weight: weight, sets: 1, reps: reps)
        let session = WorkoutRecord(id: UUID(), exercises: [squat])
        
        modelContext.insert(session)
        
    }
}


#Preview {
    AddWorkoutView()
        .modelContainer(for: [WorkoutRecord.self, Exercise.self, JumpRecord.self], inMemory: true)
}

