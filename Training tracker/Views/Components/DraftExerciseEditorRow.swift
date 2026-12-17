import SwiftUI

struct DraftExerciseEditorRow: View {
    @Binding var draft: WorkoutDraftExercise

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Назва вправи", text: $draft.name)
                    .font(.headline)

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    TextField("0", text: $draft.weightInput)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)

                    Text("кг")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Stepper("Підходи: \(draft.sets)", value: $draft.sets, in: 1...30)
                .font(.subheadline)

            Stepper("Повторення: \(draft.reps)", value: $draft.reps, in: 1...200)
                .font(.subheadline)

            if draft.volume > 0 {
                HStack {
                    Text("Об'єм вправи:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(draft.volume.rounded())) кг")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
