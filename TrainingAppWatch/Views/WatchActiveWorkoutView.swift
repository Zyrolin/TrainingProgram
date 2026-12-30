import Foundation
import SwiftUI

struct WatchActiveWorkoutView: View {
    let store: WatchWorkoutStore

    var body: some View {
        NavigationStack {
            if store.snapshot.hasActiveContent {
                activeWorkoutList
                    .navigationTitle("Тренування")
            } else {
                idleWaitingView
                    .navigationTitle("Тренування")
            }
        }
    }

    private var activeWorkoutList: some View {
        List {
            Section {
                sessionHeaderCard
            }

            if store.snapshot.exercises.isEmpty {
                Section {
                    Text("Додайте вправи на iPhone — вони з'являться тут автоматично.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Вправи (\(store.snapshot.completedExercisesCount)/\(store.snapshot.exercises.count))") {
                    ForEach(store.snapshot.exercises) { exercise in
                        NavigationLink {
                            WatchExerciseSetsView(store: store, exerciseID: exercise.id)
                        } label: {
                            HStack(spacing: 8) {
                                Image(
                                    systemName: exercise.isCompleted
                                        ? "checkmark.circle.fill"
                                        : "circle.dotted"
                                )
                                .foregroundStyle(exercise.isCompleted ? Color.green : Color.secondary)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(exercise.name)
                                        .font(.footnote.weight(.semibold))
                                        .lineLimit(2)

                                    Text("Підходи: \(exercise.completedSetsCount)/\(exercise.sets.count)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(exercise.isCompleted ? Color.green : Color.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }

            Section {
                if store.isStandaloneSession {
                    Button(role: .destructive) {
                        store.finishStandaloneWorkout()
                    } label: {
                        Label("Завершити автономне", systemImage: "stop.circle.fill")
                            .font(.caption.weight(.semibold))
                    }
                } else {
                    Button {
                        store.requestRefreshFromPhone()
                    } label: {
                        Label("Оновити з iPhone", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.medium))
                    }
                }
            }
        }
    }

    private var sessionHeaderCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(store.snapshot.isTimerActive ? Color.green : Color.blue)
                    .frame(width: 7, height: 7)

                Text(store.snapshot.workoutTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                Spacer()

                Text(store.isStandaloneSession ? "Годинник" : (store.isPhoneReachable ? "iPhone" : "Офлайн"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if store.snapshot.isTimerActive {
                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    Text(
                        WatchActiveWorkoutSnapshot.formatElapsedTime(
                            store.snapshot.elapsedSeconds(at: context.date)
                        )
                    )
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(.green)
                }
            }

            if store.snapshot.totalSetsCount > 0 {
                ProgressView(
                    value: Double(store.snapshot.completedSetsCount),
                    total: Double(max(1, store.snapshot.totalSetsCount))
                )
                .tint(.green)

                Text("Виконано підходів: \(store.snapshot.completedSetsCount)/\(store.snapshot.totalSetsCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var idleWaitingView: some View {
        ScrollView {
            VStack(spacing: 10) {
                Image(systemName: "applewatch.and.arrow.forward")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .padding(.top, 4)

                Text("Очікування сесії")
                    .font(.headline)
                    .multilineTextAlignment(.center)

                Text("Почніть тренування або додайте вправи на iPhone, щоб відмічати підходи на зап'ясті.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    store.requestRefreshFromPhone()
                } label: {
                    Label("Оновити з iPhone", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Button {
                    store.startStandaloneQuickWorkout()
                } label: {
                    Label("Автономне тренування", systemImage: "play.fill")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .tint(.green)
            }
            .padding(.horizontal, 4)
        }
    }
}
