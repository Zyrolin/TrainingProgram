import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
nonisolated struct FoundationModelExerciseSpec {
    @Guide(description: "Точна назва вправи українською мовою зі списку доступного каталогу")
    var exerciseName: String

    @Guide(description: "Кількість підходів від 2 до 6")
    var sets: Int

    @Guide(description: "Кількість повторів, секунд утримання або метрів дистанції")
    var targetValue: Int

    @Guide(description: "Коротке пояснення українською, навіщо ця вправа потрібна атлету")
    var rationale: String
}
#endif
