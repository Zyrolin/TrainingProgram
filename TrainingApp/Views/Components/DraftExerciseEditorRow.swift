import SwiftUI

struct DraftExerciseEditorRow: View {
    @Binding var draft: WorkoutDraftExercise
    var history: [WorkoutRecord] = []
    var prefillOnExerciseChange: Bool = false
    var showCompletionControls: Bool = false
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
            headerRow

            metadataRow

            Divider()

            Stepper("Підходи: \(draft.sets)", value: setsBinding, in: 1...30)
                .font(.subheadline)
                .frame(minHeight: 38)

            ForEach(Array(draft.setDrafts.enumerated()), id: \.element.id) { index, draftSet in
                Divider()
                setRow(index: index, draftSet: draftSet)
            }
        }
        .padding(.vertical, 6)
        .sheet(isPresented: $showCatalogPicker) {
            ExerciseCatalogPickerView { (item: CatalogExerciseItem) in
                draft.applySelectedExercise(
                    named: item.name,
                    catalogItem: item,
                    history: history,
                    prefillFromHistory: prefillOnExerciseChange
                )
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            if showCompletionControls && draft.isExerciseCompleted {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(draft.trimmedName.isEmpty ? "Оберіть вправу" : draft.name)
                    .font(.headline)
                    .foregroundStyle(
                        draft.trimmedName.isEmpty
                            ? Color.secondary
                            : (showCompletionControls && draft.isExerciseCompleted ? Color.green : Color.primary)
                    )
                    .fixedSize(horizontal: false, vertical: true)

                if showCompletionControls {
                    Button {
                        withAnimation(.snappy) {
                            draft.setAllSetsCompleted(!draft.isExerciseCompleted)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: draft.isExerciseCompleted ? "checkmark.circle.fill" : "circle.dotted")
                            Text(
                                draft.isExerciseCompleted
                                    ? "Вправу виконано (\(draft.completedSetsCount)/\(draft.sets))"
                                    : "Виконано підходів: \(draft.completedSetsCount)/\(draft.sets)"
                            )
                        }
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            draft.isExerciseCompleted
                                ? Color.green.opacity(0.20)
                                : (draft.completedSetsCount > 0 ? Color.blue.opacity(0.14) : Color(.secondarySystemFill)),
                            in: Capsule()
                        )
                        .foregroundStyle(
                            draft.isExerciseCompleted
                                ? Color.green
                                : (draft.completedSetsCount > 0 ? Color.blue : Color.secondary)
                        )
                    }
                    .buttonStyle(.borderless)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
    }

    private var metadataRow: some View {
        HStack(spacing: 8) {
            Label(draft.equipment.shortName, systemImage: draft.equipment.iconName)
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(.secondarySystemFill), in: Capsule())
                .foregroundStyle(.secondary)

            if draft.equipment.allowedMeasurementTypes.count > 1 {
                Menu {
                    ForEach(draft.equipment.allowedMeasurementTypes) { option in
                        Button {
                            draft.setMeasurementType(option)
                        } label: {
                            if option == draft.measurementType {
                                Label(option.rawValue, systemImage: "checkmark")
                            } else {
                                Text(option.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(draft.measurementType.shortName)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.14), in: Capsule())
                    .foregroundStyle(Color.accentColor)
                }
            } else {
                Text(draft.measurementType.shortName)
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(.secondarySystemFill), in: Capsule())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    private func setRow(index: Int, draftSet: WorkoutDraftSet) -> some View {
        let measurement = draft.measurementType
        let step = measurement.targetStep
        let maxTarget = measurement.maxTargetValue

        return HStack(spacing: 6) {
            if showCompletionControls {
                Button {
                    withAnimation(.snappy) {
                        draft.toggleSetCompletion(at: index)
                    }
                } label: {
                    Image(systemName: draftSet.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(draftSet.isCompleted ? Color.green : Color.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(
                    draftSet.isCompleted
                        ? "Зняти позначку виконання підходу \(index + 1)"
                        : "Позначити підхід \(index + 1) виконаним"
                )
            }

            Text("Підхід \(index + 1)")
                .font(.subheadline.weight(draftSet.isCompleted ? .semibold : .regular))
                .foregroundStyle(showCompletionControls && draftSet.isCompleted ? Color.green : Color.secondary)
                .lineLimit(1)
                .layoutPriority(1)

            Spacer(minLength: 4)

            if measurement.usesWeight {
                HStack(spacing: 3) {
                    TextField("0", text: weightBinding(for: index))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 58)

                    Text("кг")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("×")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 3) {
                Button {
                    draft.updateSetReps(at: index, to: max(1, draftSet.reps - step))
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.body)
                        .foregroundStyle(draftSet.reps > 1 ? Color.secondary : Color(.tertiaryLabel))
                        .frame(width: 24, height: 30)
                }
                .buttonStyle(.borderless)
                .disabled(draftSet.reps <= 1)
                .accessibilityLabel("Зменшити \(measurement.targetTitle.lowercased()) підходу \(index + 1)")

                TextField("1", text: targetTextBinding(for: index))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .frame(width: measurement == .weightAndReps || measurement == .repsOnly ? 44 : 52)

                Text(measurement.targetUnitLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Button {
                    let nextValue = (draftSet.reps == 1 && step > 1) ? step : min(maxTarget, draftSet.reps + step)
                    draft.updateSetReps(at: index, to: nextValue)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.body)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 24, height: 30)
                }
                .buttonStyle(.borderless)
                .disabled(draftSet.reps >= maxTarget)
                .accessibilityLabel("Збільшити \(measurement.targetTitle.lowercased()) підходу \(index + 1)")
            }
        }
        .padding(.horizontal, showCompletionControls && draftSet.isCompleted ? 6 : 0)
        .padding(.vertical, 3)
        .background(
            showCompletionControls && draftSet.isCompleted
                ? Color.green.opacity(0.12)
                : Color.clear,
            in: RoundedRectangle(cornerRadius: 8)
        )
        .frame(minHeight: 38)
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

    private func targetTextBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard draft.setDrafts.indices.contains(index) else { return "1" }
                return String(draft.setDrafts[index].reps)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                if let parsed = Int(digits), parsed >= 1 {
                    draft.updateSetReps(at: index, to: parsed)
                }
            }
        )
    }
}
