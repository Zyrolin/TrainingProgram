import Foundation
import SwiftUI

struct WatchExerciseSetsView: View {
    let store: WatchWorkoutStore
    let exerciseID: UUID

    private var exercise: WatchWorkoutExerciseItem? {
        store.snapshot.exercises.first { $0.id == exerciseID }
    }

    var body: some View {
        if let exercise {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.footnote.weight(.semibold))
                        Text("\(exercise.equipmentShortName) • \(exercise.completedSetsCount)/\(exercise.sets.count) вик.")
                            .font(.caption2)
                            .foregroundStyle(exercise.isCompleted ? Color.green : Color.secondary)
                    }
                }

                Section("Підходи") {
                    ForEach(exercise.sets) { setItem in
                        Button {
                            store.toggleSetCompletion(
                                exerciseID: exercise.id,
                                setID: setItem.id
                            )
                        } label: {
                            HStack(spacing: 8) {
                                Image(
                                    systemName: setItem.isCompleted
                                        ? "checkmark.circle.fill"
                                        : "circle"
                                )
                                .font(.body.weight(.semibold))
                                .foregroundStyle(setItem.isCompleted ? Color.green : Color.secondary)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Підхід \(setItem.index)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(setItem.isCompleted ? Color.green : Color.primary)

                                    Text(
                                        setItem.formattedPrescription(
                                            usesWeight: exercise.usesWeight,
                                            unitLabel: exercise.measurementUnitLabel
                                        )
                                    )
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                }

                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    Button {
                        store.setExerciseCompletion(
                            exerciseID: exercise.id,
                            isCompleted: !exercise.isCompleted
                        )
                    } label: {
                        Label(
                            exercise.isCompleted ? "Зняти всі позначки" : "Виконати всі підходи",
                            systemImage: exercise.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.seal.fill"
                        )
                        .font(.caption.weight(.semibold))
                    }
                    .tint(exercise.isCompleted ? .orange : .green)
                }
            }
            .navigationTitle("Підходи")
        } else {
            ContentUnavailableView(
                "Вправу оновлено",
                systemImage: "checkmark.circle",
                description: Text("Поверніться до списку тренування.")
            )
        }
    }
}
