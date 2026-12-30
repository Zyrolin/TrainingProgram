import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
nonisolated struct FoundationModelAssistantPayload {
    @Guide(description: "Лаконічна відповідь тренера українською мовою з урахуванням історії тренувань, стрибків і спринтів")
    var coachReply: String

    @Guide(description: "Назва плану тренування українською мовою (заповнюйте лише якщо запит просив план тренування)")
    var planTitle: String

    @Guide(description: "Короткий опис мети плану тренування українською мовою")
    var planSummary: String

    @Guide(description: "Список рекомендованих вправ виключно з наданого каталогу (від 3 до 5 вправ)")
    var exercises: [FoundationModelExerciseSpec]
}
#endif
