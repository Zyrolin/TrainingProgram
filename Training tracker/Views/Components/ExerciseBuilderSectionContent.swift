import Foundation
import SwiftData
import SwiftUI

/// Спільні рядки додавання нової вправи для конструкторів тренувань та шаблонів.
/// Кожен інтерактивний елемент розміщений в окремому рядку `List`/`Form`, щоб кнопки та `Stepper`-и не накладалися.
struct ExerciseBuilderSectionContent: View {
    @Environment(\.modelContext) private var modelContext

    @Binding var exerciseName: String
    @Binding var weightInput: String
    @Binding var sets: Int
    @Binding var reps: Int

    let workouts: [WorkoutRecord]
    let templates: [Template]
    let customExercises: [CustomExercise]
    let addButtonTitle: String
    let onAddExercise: () -> Void

    @State private var showCatalogPicker: Bool = false

    private var trimmedExerciseName: String {
        exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var quickSuggestions: [String] {
        ExerciseCatalog.quickSuggestions(
            query: trimmedExerciseName,
            workouts: workouts,
            templates: templates,
            customExercises: customExercises
        )
    }

    private var canSaveAsCustomExercise: Bool {
        guard !trimmedExerciseName.isEmpty else { return false }
        return !ExerciseCatalog.containsExercise(
            named: trimmedExerciseName,
            customExercises: customExercises
        )
    }

    private var totalCatalogCount: Int {
        ExerciseCatalog.mergedExercises(customExercises: customExercises).count
    }

    var body: some View {
        TextField("Назва вправи (напр. Присідання зі штангою)", text: $exerciseName)
            .frame(minHeight: 36)

        Button {
            AthleteProfile.dismissKeyboard()
            showCatalogPicker = true
        } label: {
            HStack(spacing: 8) {
                Label("Обрати з бази вправ", systemImage: "books.vertical.fill")
                    .font(.subheadline.weight(.medium))

                Spacer()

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
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $showCatalogPicker) {
            ExerciseCatalogPickerView { selectedName in
                exerciseName = selectedName
            }
        }

        if !quickSuggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickSuggestions, id: \.self) { suggestion in
                        let isSelected = WorkoutAnalytics.normalizedExerciseKey(suggestion)
                            == WorkoutAnalytics.normalizedExerciseKey(trimmedExerciseName)
                        Button {
                            exerciseName = suggestion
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

        if canSaveAsCustomExercise {
            Menu {
                ForEach(ExerciseCategory.allCases) { category in
                    Button {
                        ExerciseCatalog.addCustomExercise(
                            name: trimmedExerciseName,
                            category: category,
                            existingCustomExercises: customExercises,
                            in: modelContext
                        )
                    } label: {
                        Label(category.rawValue, systemImage: category.iconName)
                    }
                }
            } label: {
                HStack {
                    Label(
                        "Зберегти «\(trimmedExerciseName)» у власні вправи",
                        systemImage: "bookmark.badge.plus"
                    )
                    .font(.caption.weight(.medium))
                    .multilineTextAlignment(.leading)

                    Spacer()
                }
                .frame(minHeight: 34)
            }
        }

        HStack(spacing: 12) {
            Text("Вага (кг)")
            Spacer()
            TextField("0", text: $weightInput)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
                .frame(width: 96)
        }
        .frame(minHeight: 38)

        Stepper("Підходи: \(sets)", value: $sets, in: 1...30)
            .frame(minHeight: 40)

        Stepper("Повторення: \(reps)", value: $reps, in: 1...200)
            .frame(minHeight: 40)

        Button {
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
}
