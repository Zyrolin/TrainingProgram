import SwiftUI

/// Рядок історії силового тренування (назва, тоннаж, дата, вправи).
struct WorkoutHistoryRow: View {
    let workout: WorkoutRecord

    var body: some View {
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
}
