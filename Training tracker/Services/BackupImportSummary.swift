import Foundation

struct BackupImportSummary: Equatable {
    var profileUpdated: Bool = false
    var customExercisesImported: Int = 0
    var templatesImported: Int = 0
    var workoutsImported: Int = 0
    var jumpsImported: Int = 0
    var sprintsImported: Int = 0
    var duplicatesSkipped: Int = 0

    var totalImportedItems: Int {
        (profileUpdated ? 1 : 0)
            + customExercisesImported
            + templatesImported
            + workoutsImported
            + jumpsImported
            + sprintsImported
    }

    var localizedSummary: String {
        if totalImportedItems == 0 {
            if duplicatesSkipped > 0 {
                return "Нових записів не додано (пропущено дублікатів: \(duplicatesSkipped))."
            }
            return "Файл резервної копії не містить нових записів."
        }

        var parts: [String] = []
        if workoutsImported > 0 {
            parts.append("тренувань: \(workoutsImported)")
        }
        if templatesImported > 0 {
            parts.append("шаблонів: \(templatesImported)")
        }
        if jumpsImported > 0 {
            parts.append("стрибків: \(jumpsImported)")
        }
        if sprintsImported > 0 {
            parts.append("спринтів: \(sprintsImported)")
        }
        if customExercisesImported > 0 {
            parts.append("власних вправ: \(customExercisesImported)")
        }
        if profileUpdated {
            parts.append("профіль оновлено")
        }

        var message = "Імпортовано — " + parts.joined(separator: ", ") + "."
        if duplicatesSkipped > 0 {
            message += " Пропущено дублікатів: \(duplicatesSkipped)."
        }
        return message
    }
}
