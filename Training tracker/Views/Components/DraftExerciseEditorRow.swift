import SwiftUI

struct DraftExerciseEditorRow: View {
    @Binding var draft: WorkoutDraftExercise
    var history: [WorkoutRecord] = []
    var prefillOnExerciseChange: Bool = false
    var onDelete: (() -> Void)? = nil

    @State private var showCatalogPicker: Bool = false

    private var setsBinding: Binding<Int> {
        Binding(
            get: { draft.sets },
            set: { newCount in
                draft.updateSetCount(newCount)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(draft.trimmedName.isEmpty ? "Оберіть вправу" : draft.name)
                    .font(.headline)
                    .foregroundStyle(draft.trimmedName.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: 34)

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
                .accessibilityLabel("Обрати вправу з бази")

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

            Stepper("Підходи: \(draft.sets)", value: setsBinding, in: 1...30)
                .font(.subheadline)
                .frame(minHeight: 38)

            ForEach(Array(draft.setDrafts.enumerated()), id: \.element.id) { index, draftSet in
                Divider()

                HStack(spacing: 8) {
                    Text("Підхід \(index + 1)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        TextField("0", text: weightBinding(for: index))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 68)

                        Text("кг")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text("×")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)

                    Text("\(draftSet.reps)")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .frame(minWidth: 26, alignment: .trailing)

                    Stepper(
                        "Повторення підходу \(index + 1)",
                        value: repsBinding(for: index),
                        in: 1...200
                    )
                    .labelsHidden()
                    .fixedSize()
                }
                .frame(minHeight: 38)
            }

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
                if prefillOnExerciseChange {
                    let prefill = WorkoutDraftExercise.prefilledSetDrafts(
                        for: selectedName,
                        history: history,
                        fallbackSets: draft.sets,
                        fallbackReps: draft.reps
                    )
                    if prefill.didPrefillFromHistory {
                        draft.setDrafts = prefill.sets
                    }
                }
            }
        }
    }

    private func weightBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard draft.setDrafts.indices.contains(index) else { return "" }
                return draft.setDrafts[index].weightInput
            },
            set: { newValue in
                draft.updateSetWeight(at: index, to: newValue)
            }
        )
    }

    private func repsBinding(for index: Int) -> Binding<Int> {
        Binding(
            get: {
                guard draft.setDrafts.indices.contains(index) else { return 8 }
                return draft.setDrafts[index].reps
            },
            set: { newValue in
                draft.updateSetReps(at: index, to: newValue)
            }
        )
    }
}
