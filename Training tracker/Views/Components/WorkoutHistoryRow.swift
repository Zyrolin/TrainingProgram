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
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(exercise.exerciseName)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 8)
                        Text(exercise.formattedSetsSummary)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
