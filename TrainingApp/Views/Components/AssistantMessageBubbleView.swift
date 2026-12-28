import Foundation
import SwiftUI

struct AssistantMessageBubbleView: View {
    let message: AssistantChatMessage
    let addedExerciseNames: Set<String>
    let onAddExerciseToSession: ((AssistantRecommendedExercise) -> Void)?
    let onSavePlanAsTemplate: ((AssistantWorkoutPlan, String) -> Void)?
    let onApplyPlanToWorkout: ((AssistantWorkoutPlan, String) -> Void)?

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == .user {
                Spacer(minLength: 40)
                userBubble
            } else {
                assistantBubble
                Spacer(minLength: 20)
            }
        }
    }

    private var userBubble: some View {
        Text(message.text)
            .font(.subheadline)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
    }

    private var assistantBubble: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.blue)
                Text("Офлайн-тренер")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text(message.text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if !message.recommendedExercises.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(message.recommendedExercises) { item in
                        recommendedExerciseCard(item)
                    }
                }
            }

            if let plan = message.generatedPlan {
                AssistantPlanCardView(
                    plan: plan,
                    savedTemplateName: message.savedTemplateName,
                    onSaveAsTemplate: { customTitle in
                        onSavePlanAsTemplate?(plan, customTitle)
                    },
                    onApplyToWorkout: onApplyPlanToWorkout.map { handler in
                        { customTitle in
                            handler(plan, customTitle)
                        }
                    }
                )
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func recommendedExerciseCard(_ item: AssistantRecommendedExercise) -> some View {
        let normalizedKey = WorkoutAnalytics.normalizedExerciseKey(item.exerciseName)
        let isAlreadyAdded = addedExerciseNames.contains(normalizedKey)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.exerciseName)
                        .font(.subheadline.weight(.semibold))
                    HStack(spacing: 6) {
                        Label(item.equipment.shortName, systemImage: item.equipment.iconName)
                        Text("•")
                        Text(item.category.shortName)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Text(item.formattedPrescription)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.blue)
            }

            if !item.rationale.isEmpty {
                Text(item.rationale)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let onAddExerciseToSession {
                HStack {
                    Spacer()
                    if isAlreadyAdded {
                        Label("У тренуванні", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            onAddExerciseToSession(item)
                        } label: {
                            Label("Додати до сесії", systemImage: "plus.circle.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
        .padding(10)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
