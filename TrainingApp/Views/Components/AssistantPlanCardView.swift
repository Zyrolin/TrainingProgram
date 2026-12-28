import Foundation
import SwiftUI

struct AssistantPlanCardView: View {
    let plan: AssistantWorkoutPlan
    let savedTemplateName: String?
    let onSaveAsTemplate: (String) -> Void
    let onApplyToWorkout: ((String) -> Void)?

    @State private var editableTitle: String

    init(
        plan: AssistantWorkoutPlan,
        savedTemplateName: String?,
        onSaveAsTemplate: @escaping (String) -> Void,
        onApplyToWorkout: ((String) -> Void)? = nil
    ) {
        self.plan = plan
        self.savedTemplateName = savedTemplateName
        self.onSaveAsTemplate = onSaveAsTemplate
        self.onApplyToWorkout = onApplyToWorkout
        _editableTitle = State(initialValue: plan.title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "list.clipboard.fill")
                    .foregroundStyle(.blue)
                Text("Згенерований план тренування")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(plan.exercises.count) впр. • \(plan.totalSetsCount) підх.")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            TextField("Назва шаблону", text: $editableTitle)
                .font(.subheadline.weight(.semibold))
                .textFieldStyle(.roundedBorder)
                .disabled(savedTemplateName != nil)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(plan.exercises.enumerated()), id: \.element.id) { index, item in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(index + 1). \(item.exerciseName)")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(item.formattedPrescription)
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.blue)
                        }

                        HStack(spacing: 6) {
                            Label(item.equipment.shortName, systemImage: item.equipment.iconName)
                            Text("•")
                            Text(item.category.shortName)
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                        if !item.rationale.isEmpty {
                            Text(item.rationale)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if index < plan.exercises.count - 1 {
                        Divider()
                    }
                }
            }
            .padding(10)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))

            if let savedTemplateName {
                Label("Шаблон «\(savedTemplateName)» збережено", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.green)
                    .padding(.top, 2)
            } else {
                Button {
                    onSaveAsTemplate(editableTitle)
                } label: {
                    Label("Зберегти як шаблон", systemImage: "bookmark.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }

            if let onApplyToWorkout {
                Button {
                    onApplyToWorkout(editableTitle)
                } label: {
                    Label("Застосувати в поточне тренування", systemImage: "arrow.down.doc.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
