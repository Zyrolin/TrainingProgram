import Foundation
import SwiftData
import SwiftUI

/// Спільні рядки додавання нової вправи для конструкторів тренувань та шаблонів.
/// Назва вправи не вводиться вручну текстовим полем — вона обирається з офлайн-каталогу (або створюється там як `CustomExercise`) чи зі швидких підказок.
struct ExerciseBuilderSectionContent: View {
    @Binding var builderDraft: WorkoutDraftExercise

    let workouts: [WorkoutRecord]
    let templates: [Template]
    let customExercises: [CustomExercise]
    let addButtonTitle: String
    var prefillFromHistory: Bool = true
    let onAddExercise: () -> Void

    @State private var showCatalogPicker: Bool = false
    @State private var didPrefillFromHistory: Bool = false

    private var trimmedExerciseName: String {
        builderDraft.trimmedName
    }

    private var quickSuggestions: [String] {
        ExerciseCatalog.quickSuggestions(
            query: "",
            workouts: workouts,
            templates: templates,
            customExercises: customExercises
        )
    }

    private var totalCatalogCount: Int {
        ExerciseCatalog.mergedExercises(customExercises: customExercises).count
    }

    private var setsBinding: Binding<Int> {
        Binding(
            get: { builderDraft.sets },
            set: { newCount in
                builderDraft.updateSetCount(newCount)
            }
        )
    }

    var body: some View {
        Button {
            AthleteProfile.dismissKeyboard()
            showCatalogPicker = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: trimmedExerciseName.isEmpty ? "books.vertical.fill" : "checkmark.circle.fill")
                    .foregroundStyle(trimmedExerciseName.isEmpty ? Color.accentColor : Color.green)
                    .font(.body.weight(.semibold))

                VStack(alignment: .leading, spacing: 2) {
                    Text(trimmedExerciseName.isEmpty ? "Обрати вправу з бази" : trimmedExerciseName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)

                    if trimmedExerciseName.isEmpty {
                        Text("Каталог або створення власної вправи")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if didPrefillFromHistory {
                        Text("Підтягнуто з останнього виконання")
                            .font(.caption2)
                            .foregroundStyle(.green)
                    } else {
                        Text("Натисніть, щоб змінити вправу")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                Text("\(totalCatalogCount)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(.secondarySystemFill), in: Capsule())
                    .foregroundStyle(.secondary)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $showCatalogPicker) {
            ExerciseCatalogPickerView { selectedName in
                selectExercise(selectedName)
            }
        }

        if !quickSuggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickSuggestions, id: \.self) { suggestion in
                        let isSelected = WorkoutAnalytics.normalizedExerciseKey(suggestion)
                            == WorkoutAnalytics.normalizedExerciseKey(trimmedExerciseName)
                        Button {
                            selectExercise(suggestion)
                        } label: {
                            Text(suggestion)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? Color.accentColor.opacity(0.18) : Color(.secondarySystemFill),
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                        }
                        .buttonStyle(.borderless)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.vertical, 4)
            }
        }

        Stepper("Підходи: \(builderDraft.sets)", value: setsBinding, in: 1...30)
            .frame(minHeight: 40)

        ForEach(Array(builderDraft.setDrafts.enumerated()), id: \.element.id) { index, draftSet in
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Підхід \(index + 1)")
                        .font(.subheadline.weight(.medium))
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

                if index == 0 && builderDraft.sets > 1 {
                    Text("Вага 1-го підходу автоматично дублюється в інші")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 40)
        }

        Button {
            didPrefillFromHistory = false
            onAddExercise()
        } label: {
            Label(addButtonTitle, systemImage: "plus.circle.fill")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(.bordered)
        .tint(.accentColor)
        .disabled(trimmedExerciseName.isEmpty)
        .padding(.vertical, 2)
    }

    private func weightBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard builderDraft.setDrafts.indices.contains(index) else { return "" }
                return builderDraft.setDrafts[index].weightInput
            },
            set: { newValue in
                builderDraft.updateSetWeight(at: index, to: newValue)
            }
        )
    }

    private func repsBinding(for index: Int) -> Binding<Int> {
        Binding(
            get: {
                guard builderDraft.setDrafts.indices.contains(index) else { return 8 }
                return builderDraft.setDrafts[index].reps
            },
            set: { newValue in
                builderDraft.updateSetReps(at: index, to: newValue)
            }
        )
    }

    private func selectExercise(_ selectedName: String) {
        builderDraft.name = selectedName
        guard prefillFromHistory else {
            didPrefillFromHistory = false
            return
        }

        let prefill = WorkoutDraftExercise.prefilledSetDrafts(
            for: selectedName,
            history: workouts,
            fallbackSets: builderDraft.sets,
            fallbackReps: builderDraft.reps
        )
        if prefill.didPrefillFromHistory {
            builderDraft.setDrafts = prefill.sets
            didPrefillFromHistory = true
        } else {
            didPrefillFromHistory = false
        }
    }
}
