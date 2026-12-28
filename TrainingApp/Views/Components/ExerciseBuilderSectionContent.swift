import Foundation
import SwiftData
import SwiftUI

/// Спільні рядки додавання нової вправи для конструкторів тренувань та шаблонів.
/// Назва вправи обирається з офлайн-каталогу (або створюється там як `CustomExercise`) чи зі швидких підказок.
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
                        Text("\(builderDraft.equipment.shortName) • \(builderDraft.measurementType.rawValue)")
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
            ExerciseCatalogPickerView { (item: CatalogExerciseItem) in
                selectCatalogItem(item)
            }
        }

        if !quickSuggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickSuggestions, id: \.self) { suggestion in
                        let isSelected = WorkoutAnalytics.normalizedExerciseKey(suggestion)
                            == WorkoutAnalytics.normalizedExerciseKey(trimmedExerciseName)
                        Button {
                            selectExerciseName(suggestion)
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

        if !trimmedExerciseName.isEmpty {
            exerciseMetadataBar
        }

        Stepper("Підходи: \(builderDraft.sets)", value: setsBinding, in: 1...30)
            .frame(minHeight: 40)

        ForEach(Array(builderDraft.setDrafts.enumerated()), id: \.element.id) { index, draftSet in
            VStack(alignment: .leading, spacing: 3) {
                setInputRow(index: index, draftSet: draftSet)

                if index == 0 && builderDraft.sets > 1 && builderDraft.measurementType.usesWeight {
                    Text("Зміна ваги підходу автоматично оновлює всі наступні підходи")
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

    private var exerciseMetadataBar: some View {
        HStack(spacing: 8) {
            Label(builderDraft.equipment.shortName, systemImage: builderDraft.equipment.iconName)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Color(.secondarySystemFill), in: Capsule())
                .foregroundStyle(.secondary)

            Spacer(minLength: 4)

            if builderDraft.equipment.allowedMeasurementTypes.count > 1 {
                Menu {
                    ForEach(builderDraft.equipment.allowedMeasurementTypes) { option in
                        Button {
                            builderDraft.setMeasurementType(option)
                        } label: {
                            if option == builderDraft.measurementType {
                                Label(option.rawValue, systemImage: "checkmark")
                            } else {
                                Text(option.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: builderDraft.measurementType.iconName)
                        Text(builderDraft.measurementType.shortName)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.14), in: Capsule())
                    .foregroundStyle(Color.accentColor)
                }
            } else {
                Label(builderDraft.measurementType.shortName, systemImage: builderDraft.measurementType.iconName)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemFill), in: Capsule())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 30)
    }

    private func setInputRow(index: Int, draftSet: WorkoutDraftSet) -> some View {
        let measurement = builderDraft.measurementType
        let step = measurement.targetStep
        let maxTarget = measurement.maxTargetValue

        return HStack(spacing: 6) {
            Text("Підхід \(index + 1)")
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .layoutPriority(1)

            Spacer(minLength: 4)

            if measurement.usesWeight {
                HStack(spacing: 3) {
                    TextField("0", text: weightBinding(for: index))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 62)

                    Text("кг")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("×")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 4) {
                Button {
                    builderDraft.updateSetReps(at: index, to: max(1, draftSet.reps - step))
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.body)
                        .foregroundStyle(draftSet.reps > 1 ? Color.secondary : Color(.tertiaryLabel))
                        .frame(width: 26, height: 30)
                }
                .buttonStyle(.borderless)
                .disabled(draftSet.reps <= 1)
                .accessibilityLabel("Зменшити \(measurement.targetTitle.lowercased()) підходу \(index + 1)")

                TextField("1", text: targetTextBinding(for: index))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .frame(width: measurement == .weightAndReps || measurement == .repsOnly ? 46 : 54)

                Text(measurement.targetUnitLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Button {
                    let nextValue = (draftSet.reps == 1 && step > 1) ? step : min(maxTarget, draftSet.reps + step)
                    builderDraft.updateSetReps(at: index, to: nextValue)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.body)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 26, height: 30)
                }
                .buttonStyle(.borderless)
                .disabled(draftSet.reps >= maxTarget)
                .accessibilityLabel("Збільшити \(measurement.targetTitle.lowercased()) підходу \(index + 1)")
            }
        }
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

    private func targetTextBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard builderDraft.setDrafts.indices.contains(index) else { return "1" }
                return String(builderDraft.setDrafts[index].reps)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                if let parsed = Int(digits), parsed >= 1 {
                    builderDraft.updateSetReps(at: index, to: parsed)
                }
            }
        )
    }

    private func selectCatalogItem(_ item: CatalogExerciseItem) {
        didPrefillFromHistory = builderDraft.applySelectedExercise(
            named: item.name,
            catalogItem: item,
            customExercises: customExercises,
            history: workouts,
            prefillFromHistory: prefillFromHistory
        )
    }

    private func selectExerciseName(_ selectedName: String) {
        didPrefillFromHistory = builderDraft.applySelectedExercise(
            named: selectedName,
            customExercises: customExercises,
            history: workouts,
            prefillFromHistory: prefillFromHistory
        )
    }
}
