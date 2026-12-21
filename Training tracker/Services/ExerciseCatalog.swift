import Foundation
import SwiftData

struct ExerciseCatalog {
    private init() {}

    /// Вбудована офлайн-база базових силових та легкоатлетичних вправ (постачається разом із застосунком).
    static let builtInExercises: [CatalogExerciseItem] = [
        // MARK: - Ноги та сідниці
        CatalogExerciseItem(
            id: "builtin.back_squat",
            name: "Присідання зі штангою на спині",
            category: .legs,
            aliases: ["присідання", "присід", "back squat", "squat"]
        ),
        CatalogExerciseItem(
            id: "builtin.front_squat",
            name: "Фронтальні присідання зі штангою",
            category: .legs,
            aliases: ["фронтальний присід", "front squat"]
        ),
        CatalogExerciseItem(
            id: "builtin.bulgarian_split_squat",
            name: "Болгарські спліт-присідання",
            category: .legs,
            aliases: ["болгарські випади", "спліт присід", "bulgarian split squat"]
        ),
        CatalogExerciseItem(
            id: "builtin.dumbbell_lunges",
            name: "Випади з гантелями",
            category: .legs,
            aliases: ["випади", "lunges"]
        ),
        CatalogExerciseItem(
            id: "builtin.barbell_lunges",
            name: "Випади зі штангою",
            category: .legs,
            aliases: ["випади", "barbell lunges"]
        ),
        CatalogExerciseItem(
            id: "builtin.leg_press",
            name: "Жим ногами в тренажері",
            category: .legs,
            aliases: ["жим платформи", "leg press"]
        ),
        CatalogExerciseItem(
            id: "builtin.romanian_deadlift",
            name: "Румунська станова тяга",
            category: .legs,
            aliases: ["румунська тяга", "румунка", "мертва тяга", "rdl"]
        ),
        CatalogExerciseItem(
            id: "builtin.hip_thrust",
            name: "Підйом тазу зі штангою (сідничний місток)",
            category: .legs,
            aliases: ["сідничний міст", "хіп траст", "hip thrust"]
        ),
        CatalogExerciseItem(
            id: "builtin.box_step_up",
            name: "Зашагування на тумбу з обтяженням",
            category: .legs,
            aliases: ["кроки на тумбу", "step up"]
        ),
        CatalogExerciseItem(
            id: "builtin.leg_extension",
            name: "Розгинання ніг у тренажері",
            category: .legs,
            aliases: ["квадрицепс", "leg extension"]
        ),
        CatalogExerciseItem(
            id: "builtin.leg_curl",
            name: "Згинання ніг у тренажері",
            category: .legs,
            aliases: ["біцепс стегна", "leg curl"]
        ),
        CatalogExerciseItem(
            id: "builtin.standing_calf_raise",
            name: "Підйом на носки стоячи",
            category: .legs,
            aliases: ["литки", "ікри", "calf raise"]
        ),
        CatalogExerciseItem(
            id: "builtin.nordic_hamstring_curl",
            name: "Нордичні згинання ніг",
            category: .legs,
            aliases: ["нордік", "nordic curl", "біцепс стегна"]
        ),

        // MARK: - Спина та тяги
        CatalogExerciseItem(
            id: "builtin.conventional_deadlift",
            name: "Класична станова тяга",
            category: .back,
            aliases: ["станова тяга", "тяга", "deadlift"]
        ),
        CatalogExerciseItem(
            id: "builtin.sumo_deadlift",
            name: "Станова тяга сумо",
            category: .back,
            aliases: ["сумо", "sumo deadlift"]
        ),
        CatalogExerciseItem(
            id: "builtin.pull_ups",
            name: "Підтягування прямим хватом",
            category: .back,
            aliases: ["підтягування", "турнік", "pull ups"]
        ),
        CatalogExerciseItem(
            id: "builtin.chin_ups",
            name: "Підтягування зворотним хватом",
            category: .back,
            aliases: ["підтягування", "chin ups"]
        ),
        CatalogExerciseItem(
            id: "builtin.barbell_bent_over_row",
            name: "Тяга штанги в нахилі",
            category: .back,
            aliases: ["тяга в нахилі", "barbell row"]
        ),
        CatalogExerciseItem(
            id: "builtin.one_arm_dumbbell_row",
            name: "Тяга гантелі однією рукою в нахилі",
            category: .back,
            aliases: ["тяга гантелі", "dumbbell row"]
        ),
        CatalogExerciseItem(
            id: "builtin.lat_pulldown",
            name: "Вертикальна тяга верхнього блоку",
            category: .back,
            aliases: ["верхній блок", "тяга блоку до грудей", "lat pulldown"]
        ),
        CatalogExerciseItem(
            id: "builtin.seated_cable_row",
            name: "Горизонтальна тяга нижнього блоку",
            category: .back,
            aliases: ["нижній блок", "горизонтальна тяга", "seated row"]
        ),
        CatalogExerciseItem(
            id: "builtin.good_morning",
            name: "Нахили зі штангою на плечах (Good Morning)",
            category: .back,
            aliases: ["гуд морнінг", "нахили зі штангою"]
        ),
        CatalogExerciseItem(
            id: "builtin.back_extension",
            name: "Гіперекстензія",
            category: .back,
            aliases: ["розгинання спини", "hyperextension"]
        ),

        // MARK: - Груди та плечі
        CatalogExerciseItem(
            id: "builtin.barbell_bench_press",
            name: "Жим штанги лежачи",
            category: .chestAndShoulders,
            aliases: ["жим лежачи", "жим", "bench press"]
        ),
        CatalogExerciseItem(
            id: "builtin.dumbbell_bench_press",
            name: "Жим гантелей лежачи",
            category: .chestAndShoulders,
            aliases: ["жим гантелей", "dumbbell press"]
        ),
        CatalogExerciseItem(
            id: "builtin.incline_barbell_press",
            name: "Жим штанги на похилій лаві",
            category: .chestAndShoulders,
            aliases: ["жим під кутом", "похилий жим", "incline bench"]
        ),
        CatalogExerciseItem(
            id: "builtin.incline_dumbbell_press",
            name: "Жим гантелей на похилій лаві",
            category: .chestAndShoulders,
            aliases: ["жим гантелей під кутом", "incline dumbbell"]
        ),
        CatalogExerciseItem(
            id: "builtin.parallel_bar_dips",
            name: "Віджимання на брусах",
            category: .chestAndShoulders,
            aliases: ["бруси", "dips"]
        ),
        CatalogExerciseItem(
            id: "builtin.push_ups",
            name: "Віджимання від підлоги",
            category: .chestAndShoulders,
            aliases: ["віджимання", "push ups"]
        ),
        CatalogExerciseItem(
            id: "builtin.overhead_press",
            name: "Армійський жим штанги стоячи",
            category: .chestAndShoulders,
            aliases: ["жим стоячи", "армійський жим", "ohp", "overhead press"]
        ),
        CatalogExerciseItem(
            id: "builtin.seated_dumbbell_shoulder_press",
            name: "Жим гантелей сидячи",
            category: .chestAndShoulders,
            aliases: ["жим на плечі", "shoulder press"]
        ),
        CatalogExerciseItem(
            id: "builtin.lateral_raises",
            name: "Махи гантелями в сторони",
            category: .chestAndShoulders,
            aliases: ["середня дельта", "розведення в сторони", "lateral raise"]
        ),
        CatalogExerciseItem(
            id: "builtin.rear_delt_fly",
            name: "Розведення гантелей у нахилі",
            category: .chestAndShoulders,
            aliases: ["задня дельта", "rear delt"]
        ),

        // MARK: - Вибухова сила та СФП
        CatalogExerciseItem(
            id: "builtin.power_clean",
            name: "Взяття штанги на груди",
            category: .explosiveAndTrack,
            aliases: ["взяття на груди", "клін", "power clean"]
        ),
        CatalogExerciseItem(
            id: "builtin.hang_power_clean",
            name: "Взяття штанги на груди з вису",
            category: .explosiveAndTrack,
            aliases: ["взяття з вису", "hang clean"]
        ),
        CatalogExerciseItem(
            id: "builtin.push_press",
            name: "Швунг жимовий",
            category: .explosiveAndTrack,
            aliases: ["поштовх штанги", "швунг", "push press"]
        ),
        CatalogExerciseItem(
            id: "builtin.hang_snatch",
            name: "Ривок штанги з вису",
            category: .explosiveAndTrack,
            aliases: ["ривок", "hang snatch", "snatch"]
        ),
        CatalogExerciseItem(
            id: "builtin.barbell_jump_squat",
            name: "Вистрибування зі штангою",
            category: .explosiveAndTrack,
            aliases: ["стрибки зі штангою", "jump squat"]
        ),
        CatalogExerciseItem(
            id: "builtin.half_squat_jumps",
            name: "Вистрибування з напівприсіду",
            category: .explosiveAndTrack,
            aliases: ["вистрибування", "пліометрика"]
        ),
        CatalogExerciseItem(
            id: "builtin.sled_push",
            name: "Штовхання саней",
            category: .explosiveAndTrack,
            aliases: ["сани", "sled push", "prowler"]
        ),
        CatalogExerciseItem(
            id: "builtin.sled_pull",
            name: "Тяга саней у спринті",
            category: .explosiveAndTrack,
            aliases: ["тяга саней", "sled pull", "біг з санями"]
        ),
        CatalogExerciseItem(
            id: "builtin.resisted_high_knees",
            name: "Високе піднімання стегна з опором",
            category: .explosiveAndTrack,
            aliases: ["сбу", "біг з гумою", "high knees"]
        ),
        CatalogExerciseItem(
            id: "builtin.medball_throw",
            name: "Кидок медболу",
            category: .explosiveAndTrack,
            aliases: ["медбол", "набивний м'яч", "medball"]
        ),
        CatalogExerciseItem(
            id: "builtin.hurdle_hops",
            name: "Стрибки через бар'єри",
            category: .explosiveAndTrack,
            aliases: ["бар'єри", "пліометрика", "hurdle hops"]
        ),

        // MARK: - Руки та кор
        CatalogExerciseItem(
            id: "builtin.barbell_bicep_curl",
            name: "Підйом штанги на біцепс",
            category: .armsAndCore,
            aliases: ["біцепс", "згинання рук зі штангою", "bicep curl"]
        ),
        CatalogExerciseItem(
            id: "builtin.hammer_curl",
            name: "Молоткові згинання рук з гантелями",
            category: .armsAndCore,
            aliases: ["молотки", "біцепс", "hammer curl"]
        ),
        CatalogExerciseItem(
            id: "builtin.skull_crushers",
            name: "Французький жим лежачи",
            category: .armsAndCore,
            aliases: ["трицепс", "французький жим", "skull crusher"]
        ),
        CatalogExerciseItem(
            id: "builtin.tricep_pushdown",
            name: "Розгинання рук на верхньому блоці",
            category: .armsAndCore,
            aliases: ["трицепс на блоці", "канат", "pushdown"]
        ),
        CatalogExerciseItem(
            id: "builtin.plank",
            name: "Планка",
            category: .armsAndCore,
            aliases: ["кор", "прес", "plank"]
        ),
        CatalogExerciseItem(
            id: "builtin.side_plank",
            name: "Бічна планка",
            category: .armsAndCore,
            aliases: ["бокова планка", "косі м'язи", "side plank"]
        ),
        CatalogExerciseItem(
            id: "builtin.hanging_leg_raise",
            name: "Підйом ніг у висі",
            category: .armsAndCore,
            aliases: ["прес на турніку", "підйом ніг", "leg raise"]
        ),
        CatalogExerciseItem(
            id: "builtin.ab_wheel_rollout",
            name: "Ролик для пресу",
            category: .armsAndCore,
            aliases: ["колесо для пресу", "ab wheel"]
        ),
        CatalogExerciseItem(
            id: "builtin.crunches",
            name: "Скручування на прес",
            category: .armsAndCore,
            aliases: ["прес", "скручування", "crunches"]
        )
    ]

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
        searchQuery: String = "",
        builtIn: [CatalogExerciseItem] = builtInExercises
    ) -> [CatalogExerciseItem] {
        let allItems = mergedExercises(customExercises: customExercises, builtIn: builtIn)
        let categoryFiltered: [CatalogExerciseItem]
        if let category {
            categoryFiltered = allItems.filter { $0.category == category }
        } else {
            categoryFiltered = allItems
        }

        let normalizedQuery = WorkoutAnalytics.normalizedExerciseKey(searchQuery)
        guard !normalizedQuery.isEmpty else {
            return categoryFiltered
        }

        return categoryFiltered.filter { item in
            if WorkoutAnalytics.normalizedExerciseKey(item.name).contains(normalizedQuery) {
                return true
            }
            if WorkoutAnalytics.normalizedExerciseKey(item.category.rawValue).contains(normalizedQuery) {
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
                // Якщо текст уже повністю збігається з єдиним варіантом — не показуємо зайвий дублікат-чіп, окрім коли є й інші збіги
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
