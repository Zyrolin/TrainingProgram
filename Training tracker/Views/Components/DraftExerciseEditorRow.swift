import SwiftUI

struct DraftExerciseEditorRow: View {
    @Binding var draft: WorkoutDraftExercise
    var onDelete: (() -> Void)? = nil

    @State private var showCatalogPicker: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Назва вправи", text: $draft.name)
                    .font(.headline)
                    .frame(minHeight: 36)

                Button {
                    AthleteProfile.dismissKeyboard()
                    showCatalogPicker = true
                } label: {
                    Image(systemName: "books.vertical")
                        .font(.subheadline)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Обрати назву з бази вправ")

                if let onDelete {
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("Видалити вправу")
                }
            }

            Divider()

            HStack(spacing: 10) {
                Text("Вага (кг)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                TextField("0", text: $draft.weightInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 92)
            }
            .frame(minHeight: 38)

            Divider()

            Stepper("Підходи: \(draft.sets)", value: $draft.sets, in: 1...30)
                .font(.subheadline)
                .frame(minHeight: 40)

            Divider()

            Stepper("Повторення: \(draft.reps)", value: $draft.reps, in: 1...200)
                .font(.subheadline)
                .frame(minHeight: 40)

            if draft.volume > 0 {
                Divider()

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
        .padding(.vertical, 6)
        .sheet(isPresented: $showCatalogPicker) {
            ExerciseCatalogPickerView { selectedName in
                draft.name = selectedName
            }
        }
    }
}
