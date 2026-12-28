import Foundation
import SwiftData

struct ExerciseCatalog {
    private init() {}

    static let builtInResourceName = "BuiltInExercises"

    /// Вбудована офлайн-база базових силових та легкоатлетичних вправ, завантажена з локального JSON-ресурсу бандла.
    static let builtInExercises: [CatalogExerciseItem] = loadBuiltInExercises()

    /// Завантажує вбудовані вправи з `BuiltInExercises.json` у бандлі застосунку (повністю офлайн).
    static func loadBuiltInExercises(from customBundle: Bundle? = nil) -> [CatalogExerciseItem] {
        let candidateBundles: [Bundle]
        if let customBundle {
            candidateBundles = [customBundle]
        } else {
            candidateBundles = [Bundle.main, Bundle(for: WorkoutRecord.self)]
        }

        for bundle in candidateBundles {
            guard let url = bundle.url(forResource: builtInResourceName, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let decoded = try? JSONDecoder().decode([CatalogExerciseItem].self, from: data) else {
                continue
            }
            return decoded
        }

        return []
    }

    /// Шукає вбудовану вправу за назвою (без урахування регістру та діакритики).
    static func builtInItem(
        named name: String,
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> CatalogExerciseItem? {
        let targetKey = WorkoutAnalytics.normalizedExerciseKey(name)
        guard !targetKey.isEmpty else { return nil }
        return builtIn.first { WorkoutAnalytics.normalizedExerciseKey($0.name) == targetKey }
    }

    /// Шукає елемент каталогу (спочатку серед власних вправ, потім у вбудованій базі) за назвою.
    static func item(
        named name: String,
        customExercises: [CustomExercise] = [],
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> CatalogExerciseItem? {
        let targetKey = WorkoutAnalytics.normalizedExerciseKey(name)
        guard !targetKey.isEmpty else { return nil }

        if let custom = customExercises.first(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == targetKey }) {
            return CatalogExerciseItem(customExercise: custom)
        }
        return builtIn.first { WorkoutAnalytics.normalizedExerciseKey($0.name) == targetKey }
    }

    /// Об'єднує власні локальні вправи користувача з вбудованим каталогом без дублювання і без перезапису власних вправ.
    static func mergedExercises(
        customExercises: [CustomExercise],
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> [CatalogExerciseItem] {
        var seenKeys = Set<String>()
        var merged: [CatalogExerciseItem] = []
        merged.reserveCapacity(customExercises.count + builtIn.count)

        let ukLocale = Locale(identifier: "uk_UA")
        let sortedCustom = customExercises.sorted {
            $0.name.compare($1.name, locale: ukLocale) == .orderedAscending
        }

        // Власні вправи мають пріоритет: оновлення вбудованого каталогу ніколи не перезапише власну вправу.
        for custom in sortedCustom {
            let trimmed = custom.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = WorkoutAnalytics.normalizedExerciseKey(trimmed)
            guard seenKeys.insert(key).inserted else { continue }
            merged.append(CatalogExerciseItem(customExercise: custom))
        }

        for item in builtIn {
            let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
            guard !key.isEmpty, seenKeys.insert(key).inserted else { continue }
            merged.append(item)
        }

        return merged
    }

    static func filterExercises(
        customExercises: [CustomExercise],
        category: ExerciseCategory? = nil,
        equipment: EquipmentType? = nil,
        searchQuery: String = "",
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> [CatalogExerciseItem] {
        var filtered = mergedExercises(customExercises: customExercises, builtIn: builtIn)

        if let category {
            filtered = filtered.filter { $0.category == category }
        }
        if let equipment {
            filtered = filtered.filter { $0.equipment == equipment }
        }

        let normalizedQuery = WorkoutAnalytics.normalizedExerciseKey(searchQuery)
        guard !normalizedQuery.isEmpty else {
            return filtered
        }

        return filtered.filter { item in
            if WorkoutAnalytics.normalizedExerciseKey(item.name).contains(normalizedQuery) {
                return true
            }
            if WorkoutAnalytics.normalizedExerciseKey(item.category.rawValue).contains(normalizedQuery) {
                return true
            }
            if WorkoutAnalytics.normalizedExerciseKey(item.equipment.rawValue).contains(normalizedQuery)
                || WorkoutAnalytics.normalizedExerciseKey(item.equipment.shortName).contains(normalizedQuery) {
                return true
            }
            return item.aliases.contains { alias in
                WorkoutAnalytics.normalizedExerciseKey(alias).contains(normalizedQuery)
            }
        }
    }

    static func containsExercise(
        named name: String,
        customExercises: [CustomExercise],
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> Bool {
        let targetKey = WorkoutAnalytics.normalizedExerciseKey(name)
        guard !targetKey.isEmpty else { return false }

        if customExercises.contains(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == targetKey }) {
            return true
        }
        return builtIn.contains(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == targetKey })
    }

    /// Повертає текст помилки українською мовою або `nil`, якщо назва валідна для збереження власної вправи.
    static func validateCustomExerciseName(
        _ name: String,
        existingCustomExercises: [CustomExercise],
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "Введіть назву власної вправи."
        }

        let key = WorkoutAnalytics.normalizedExerciseKey(trimmed)
        if existingCustomExercises.contains(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == key }) {
            return "Власна вправа з такою назвою вже збережена."
        }
        if builtIn.contains(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == key }) {
            return "Ця вправа вже є у вбудованій базі вправ."
        }
        return nil
    }

    @discardableResult
    static func addCustomExercise(
        name: String,
        category: ExerciseCategory,
        equipment: EquipmentType = .barbell,
        measurementType: ExerciseMeasurementType? = nil,
        notes: String? = nil,
        existingCustomExercises: [CustomExercise],
        builtIn: [CatalogExerciseItem] = builtInExercises,
        in modelContext: ModelContext
    ) -> CustomExercise? {
        guard validateCustomExerciseName(
            name,
            existingCustomExercises: existingCustomExercises,
            builtIn: builtIn
        ) == nil else {
            return nil
        }

        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let custom = CustomExercise(
            name: cleanName,
            category: category,
            equipment: equipment,
            measurementType: equipment.normalizedMeasurementType(measurementType),
            notes: (cleanNotes?.isEmpty == false) ? cleanNotes : nil
        )
        modelContext.insert(custom)
        try? modelContext.save()
        return custom
    }

    static func deleteCustomExercise(
        _ customExercise: CustomExercise,
        in modelContext: ModelContext
    ) {
        modelContext.delete(customExercise)
        try? modelContext.save()
    }

    /// Формує швидкі підказки назв вправ: спочатку власні та раніше використані, далі вбудовані; фільтрує за введеним текстом.
    static func quickSuggestions(
        query: String = "",
        workouts: [WorkoutRecord] = [],
        templates: [Template] = [],
        customExercises: [CustomExercise] = [],
        builtIn: [CatalogExerciseItem] = builtInExercises,
        limit: Int = 14
    ) -> [String] {
        guard limit > 0 else { return [] }

        let normalizedQuery = WorkoutAnalytics.normalizedExerciseKey(query)
        var seenKeys = Set<String>()
        var result: [String] = []

        func appendIfMatching(_ candidateName: String, aliases: [String] = []) {
            guard result.count < limit else { return }
            let trimmed = candidateName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let candidateKey = WorkoutAnalytics.normalizedExerciseKey(trimmed)
            guard !candidateKey.isEmpty, !seenKeys.contains(candidateKey) else { return }

            if !normalizedQuery.isEmpty {
                let matchesName = candidateKey.contains(normalizedQuery)
                let matchesAlias = aliases.contains {
                    WorkoutAnalytics.normalizedExerciseKey($0).contains(normalizedQuery)
                }
                guard matchesName || matchesAlias else { return }
            }

            seenKeys.insert(candidateKey)
            result.append(trimmed)
        }

        let ukLocale = Locale(identifier: "uk_UA")
        let sortedCustom = customExercises.sorted {
            $0.name.compare($1.name, locale: ukLocale) == .orderedAscending
        }
        for custom in sortedCustom {
            appendIfMatching(custom.name)
        }

        let historyNames = WorkoutAnalytics.uniqueExerciseNames(from: workouts, templates: templates)
        for name in historyNames {
            appendIfMatching(name)
        }

        for item in builtIn {
            appendIfMatching(item.name, aliases: item.aliases)
        }

        return result
    }
}
