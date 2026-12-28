import Foundation

struct AssistantContextSnapshot {
    let athleteName: String?
    let bodyWeightKg: Double?
    let totalWorkoutsCount: Int
    let totalJumpsCount: Int
    let totalSprintsCount: Int
    let templatesCount: Int
    let workoutsLast7Days: Int
    let jumpsLast7Days: Int
    let sprintsLast7Days: Int
    let daysSinceLastWorkout: Int?
    let latestWorkoutName: String?
    let latestWorkoutExerciseNames: [String]
    let cnsReadiness: CNSReadinessSummary?
    let eurSummary: EURSummary?
    let bestDropJumpRSI: Double?
    let bestCMJHeightCm: Double?
    let bestSJHeightCm: Double?
    let bestSprintSummary: String?
    let categoryCountsLast14Days: [ExerciseCategory: Int]
    let latestWeightByExerciseKey: [String: Double]
    let recentExerciseKeysLast7Days: Set<String>
    let currentSessionExerciseNames: [String]
    let currentSessionCategories: [ExerciseCategory]
    let existingTemplateNames: [String]
    let catalogExercises: [CatalogExerciseItem]

    static func build(
        workouts: [WorkoutRecord],
        jumps: [JumpRecord],
        sprints: [SprintRecord],
        templates: [Template] = [],
        customExercises: [CustomExercise] = [],
        profile: AthleteProfile? = nil,
        currentDraftExercises: [WorkoutDraftExercise] = [],
        builtInCatalog: [CatalogExerciseItem] = ExerciseCatalog.builtInExercises,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> AssistantContextSnapshot {
        let mergedCatalog = ExerciseCatalog.mergedExercises(
            customExercises: customExercises,
            builtIn: builtInCatalog
        )
        var catalogByKey: [String: CatalogExerciseItem] = [:]
        for item in mergedCatalog {
            let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
            if !key.isEmpty && catalogByKey[key] == nil {
                catalogByKey[key] = item
            }
        }

        let sortedWorkouts = workouts.sorted { $0.date > $1.date }
        let activity = StatusAnalytics.activitySummary(
            workouts: sortedWorkouts,
            jumps: jumps,
            sprints: sprints,
            now: now,
            calendar: calendar
        )

        let daysSinceLastWorkout: Int?
        if let lastWorkoutDate = sortedWorkouts.first?.date {
            let fromDay = calendar.startOfDay(for: lastWorkoutDate)
            let toDay = calendar.startOfDay(for: now)
            daysSinceLastWorkout = max(0, calendar.dateComponents([.day], from: fromDay, to: toDay).day ?? 0)
        } else {
            daysSinceLastWorkout = nil
        }

        let fourteenDaysAgo = calendar.date(byAdding: .day, value: -14, to: now) ?? now
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now

        var categoryCounts: [ExerciseCategory: Int] = [:]
        for category in ExerciseCategory.allCases {
            categoryCounts[category] = 0
        }

        var recentKeys7Days = Set<String>()
        var latestWeights: [String: Double] = [:]

        for workout in sortedWorkouts {
            let in14Days = workout.date >= fourteenDaysAgo && workout.date <= now
            let in7Days = workout.date >= sevenDaysAgo && workout.date <= now

            for exercise in workout.exercises {
                let key = WorkoutAnalytics.normalizedExerciseKey(exercise.exerciseName)
                guard !key.isEmpty else { continue }

                if latestWeights[key] == nil,
                   exercise.resolvedMeasurementType.usesWeight,
                   exercise.maxSetWeight > 0 {
                    latestWeights[key] = exercise.maxSetWeight
                }

                if in7Days {
                    recentKeys7Days.insert(key)
                }

                if in14Days, let cat = catalogByKey[key]?.category {
                    categoryCounts[cat, default: 0] += 1
                }
            }
        }

        let cns = JumpAnalytics.cnsReadiness(from: jumps)
        let eur = JumpAnalytics.eccentricUtilizationRatio(from: jumps)

        let bestCMJ = jumps
            .filter { $0.jumpDefinition.isCountermovementJump && $0.height > 0 }
            .map(\.height)
            .max()
        let bestSJ = jumps
            .filter { $0.jumpDefinition.isSquatJump && $0.height > 0 }
            .map(\.height)
            .max()
        let bestRSI = jumps.compactMap(\.rsi).max()

        let bestSprints = StatusAnalytics.bestSprintsByDistance(from: sprints)
        let sprintSummary: String?
        if let fastestEntry = bestSprints.sorted(by: { $0.key < $1.key }).first {
            let record = fastestEntry.value
            let distText = record.distance.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(record.distance))"
                : String(format: "%.1f", record.distance)
            sprintSummary = String(
                format: "%@ м за %.2f с (%.2f м/с)",
                distText,
                record.time,
                record.averageSpeedMPS
            )
        } else {
            sprintSummary = nil
        }

        let cleanDraftNames = currentDraftExercises
            .map(\.trimmedName)
            .filter { !$0.isEmpty }
        let draftCategories = cleanDraftNames.compactMap { name -> ExerciseCategory? in
            let key = WorkoutAnalytics.normalizedExerciseKey(name)
            return catalogByKey[key]?.category
        }

        let latestWorkout = sortedWorkouts.first
        let latestWorkoutExercises = latestWorkout?.exercises
            .map { $0.exerciseName.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []

        let cleanAthleteName: String?
        if let trimmed = profile?.name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
            cleanAthleteName = trimmed
        } else {
            cleanAthleteName = nil
        }

        return AssistantContextSnapshot(
            athleteName: cleanAthleteName,
            bodyWeightKg: profile?.bodyWeightKg,
            totalWorkoutsCount: workouts.count,
            totalJumpsCount: jumps.count,
            totalSprintsCount: sprints.count,
            templatesCount: templates.count,
            workoutsLast7Days: activity.workoutsInWindow,
            jumpsLast7Days: activity.jumpsInWindow,
            sprintsLast7Days: activity.sprintsInWindow,
            daysSinceLastWorkout: daysSinceLastWorkout,
            latestWorkoutName: latestWorkout?.name,
            latestWorkoutExerciseNames: latestWorkoutExercises,
            cnsReadiness: cns,
            eurSummary: eur,
            bestDropJumpRSI: bestRSI,
            bestCMJHeightCm: bestCMJ,
            bestSJHeightCm: bestSJ,
            bestSprintSummary: sprintSummary,
            categoryCountsLast14Days: categoryCounts,
            latestWeightByExerciseKey: latestWeights,
            recentExerciseKeysLast7Days: recentKeys7Days,
            currentSessionExerciseNames: cleanDraftNames,
            currentSessionCategories: draftCategories,
            existingTemplateNames: templates.map(\.name),
            catalogExercises: mergedCatalog
        )
    }

    var undertrainedCategories: [ExerciseCategory] {
        ExerciseCategory.allCases.sorted { lhs, rhs in
            let lCount = categoryCountsLast14Days[lhs, default: 0]
            let rCount = categoryCountsLast14Days[rhs, default: 0]
            if lCount != rCount {
                return lCount < rCount
            }
            return lhs.rawValue < rhs.rawValue
        }
    }

    func catalogItem(matching rawName: String) -> CatalogExerciseItem? {
        let key = WorkoutAnalytics.normalizedExerciseKey(rawName)
        guard !key.isEmpty else { return nil }

        if let exact = catalogExercises.first(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == key }) {
            return exact
        }
        if let aliasMatch = catalogExercises.first(where: { item in
            item.aliases.contains { WorkoutAnalytics.normalizedExerciseKey($0) == key }
        }) {
            return aliasMatch
        }
        return catalogExercises.first { item in
            let itemKey = WorkoutAnalytics.normalizedExerciseKey(item.name)
            return itemKey.contains(key) || key.contains(itemKey)
        }
    }

    func suggestedWorkingWeight(for item: CatalogExerciseItem) -> Double? {
        guard item.measurementType.usesWeight else { return nil }
        let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
        if let historical = latestWeightByExerciseKey[key], historical > 0 {
            if cnsReadiness?.level == .highFatigue {
                return roundToNearestStep(historical * 0.85, step: 2.5)
            }
            return historical
        }
        return nil
    }

    private func roundToNearestStep(_ value: Double, step: Double) -> Double {
        guard step > 0 else { return value }
        return (value / step).rounded() * step
    }
}
