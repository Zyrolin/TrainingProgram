import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
nonisolated struct FoundationModelAssistantPayload {
    @Guide(description: "Лаконічна відповідь тренера українською мовою з урахуванням історії тренувань, стрибків і спринтів")
    var coachReply: String

    @Guide(description: "Встановіть true, якщо користувач просить скласти план або шаблон тренування")
    var shouldCreatePlan: Bool

    @Guide(description: "Назва плану тренування українською мовою (або порожній рядок, якщо план не потрібен)")
    var planTitle: String

    @Guide(description: "Короткий опис мети плану тренування українською мовою")
    var planSummary: String

    @Guide(description: "Список рекомендованих вправ (від 3 до 5 вправ виключно з наданого каталогу)")
    var exercises: [FoundationModelExerciseSpec]
}
#endif
