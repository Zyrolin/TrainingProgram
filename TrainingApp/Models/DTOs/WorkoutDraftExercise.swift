import Foundation

struct WorkoutDraftExercise: Identifiable, Equatable {
    let id: UUID
    var name: String
    var equipment: EquipmentType
    var measurementType: ExerciseMeasurementType
    var setDrafts: [WorkoutDraftSet]

    init(
        id: UUID = UUID(),
        name: String,
        equipment: EquipmentType? = nil,
        measurementType: ExerciseMeasurementType? = nil,
        setDrafts: [WorkoutDraftSet]
    ) {
        self.id = id
        self.name = name

        let catalogItem = ExerciseCatalog.builtInItem(named: name)
        let resolvedEquipment = equipment ?? catalogItem?.equipment ?? .barbell
        let hasExplicitWeightInput = setDrafts.contains {
            !$0.weightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        let resolvedMeasurement: ExerciseMeasurementType
        if let measurementType {
            resolvedMeasurement = resolvedEquipment.normalizedMeasurementType(measurementType)
        } else if let catalogMeasurement = catalogItem?.measurementType {
            if hasExplicitWeightInput && !catalogMeasurement.usesWeight && resolvedEquipment.isAllowed(.weightAndReps) {
                resolvedMeasurement = .weightAndReps
            } else {
                resolvedMeasurement = resolvedEquipment.normalizedMeasurementType(catalogMeasurement)
            }
        } else {
            resolvedMeasurement = resolvedEquipment.defaultMeasurementType
        }

        self.equipment = resolvedEquipment
        self.measurementType = resolvedMeasurement

        if setDrafts.isEmpty {
            self.setDrafts = [
                WorkoutDraftSet(
                    weightInput: "",
                    reps: resolvedMeasurement.defaultTargetValue
                )
            ]
        } else {
            self.setDrafts = Array(setDrafts.prefix(30)).map { draftSet in
                WorkoutDraftSet(
                    id: draftSet.id,
                    weightInput: draftSet.weightInput,
                    reps: resolvedMeasurement.clampTargetValue(draftSet.reps),
                    isCompleted: draftSet.isCompleted
                )
            }
        }
    }

    init(
        id: UUID = UUID(),
        name: String,
        weight: Double,
        sets: Int,
        reps: Int,
        equipment: EquipmentType? = nil,
        measurementType: ExerciseMeasurementType? = nil
    ) {
        let formatted = Self.formatWeight(weight)
        self.init(
            id: id,
            name: name,
            equipment: equipment,
            measurementType: measurementType,
            setDrafts: Self.makeUniformSetDrafts(
                weightInput: formatted,
                sets: sets,
                reps: reps
            )
        )
    }

    init(
        id: UUID = UUID(),
        name: String,
        weightInput: String,
        sets: Int,
        reps: Int,
        equipment: EquipmentType? = nil,
        measurementType: ExerciseMeasurementType? = nil
    ) {
        self.init(
            id: id,
            name: name,
            equipment: equipment,
            measurementType: measurementType,
            setDrafts: Self.makeUniformSetDrafts(
                weightInput: weightInput,
                sets: sets,
                reps: reps
            )
        )
    }

    init(exercise: Exercise, overridingName: String? = nil) {
        let resolvedEquipment = exercise.resolvedEquipment
        let resolvedMeasurement = exercise.resolvedMeasurementType
        let weights = exercise.resolvedSetWeights
        let repsList = exercise.resolvedSetReps

        var builtSets: [WorkoutDraftSet] = []
        builtSets.reserveCapacity(repsList.count)

        for pair in zip(weights, repsList) {
            builtSets.append(
                WorkoutDraftSet(
                    weightInput: resolvedMeasurement.usesWeight ? Self.formatWeight(pair.0) : "",
                    reps: resolvedMeasurement.clampTargetValue(pair.1),
                    isCompleted: false
                )
            )
        }

        self.init(
            name: overridingName ?? exercise.exerciseName,
            equipment: resolvedEquipment,
            measurementType: resolvedMeasurement,
            setDrafts: builtSets
        )
    }

    /// Сумісна властивість ваги 1-го підходу: запис каскадно оновлює вагу всіх підходів із 1-го до останнього.
    var weightInput: String {
        get { setDrafts.first?.weightInput ?? "" }
        set { updateSetWeight(at: 0, to: newValue) }
    }

    /// Кількість підходів (1...30). Збільшення додає підходи з вагою та цільовим показником останнього підходу.
    var sets: Int {
        get { max(1, setDrafts.count) }
        set { updateSetCount(newValue) }
    }

    /// Цільовий показник 1-го підходу; запис встановлює однакове значення для всіх підходів.
    var reps: Int {
        get { setDrafts.first?.reps ?? measurementType.defaultTargetValue }
        set {
            let clamped = measurementType.clampTargetValue(newValue)
            for index in setDrafts.indices {
                setDrafts[index].reps = clamped
            }
        }
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Масив розпарсених ваг по кожному підходу (нулі для невагових вправ) або `nil`, якщо введено некоректне число.
    var parsedSetWeights: [Double]? {
        guard !setDrafts.isEmpty else { return nil }
        guard measurementType.usesWeight else {
            return Array(repeating: 0.0, count: setDrafts.count)
        }
        var result: [Double] = []
        result.reserveCapacity(setDrafts.count)
        for draftSet in setDrafts {
            guard let weight = draftSet.parsedWeight else {
                return nil
            }
            result.append(weight)
        }
        return result
    }

    /// Максимальна розпарсена вага серед підходів або `nil`, якщо введення некоректне.
    var parsedWeight: Double? {
        guard let weights = parsedSetWeights else { return nil }
        return weights.max() ?? 0.0
    }

    /// Тоннаж чернетки вправи в кілограмах (лише для вагових вправ).
    var volume: Double {
        guard measurementType.usesWeight, parsedSetWeights != nil else { return 0.0 }
        return setDrafts.reduce(0.0) { $0 + $1.tonnage(for: measurementType) }
    }

    var isValid: Bool {
        !trimmedName.isEmpty
            && !setDrafts.isEmpty
            && parsedSetWeights != nil
            && setDrafts.allSatisfy { $0.reps >= 1 }
    }

    var completedSetsCount: Int {
        setDrafts.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    var isExerciseCompleted: Bool {
        !setDrafts.isEmpty && setDrafts.allSatisfy(\.isCompleted)
    }

    /// Оновлює обладнання та тип вимірювання вправи з дотриманням допустимих комбінацій.
    mutating func setEquipmentAndMeasurement(
        equipment newEquipment: EquipmentType,
        measurementType proposedMeasurement: ExerciseMeasurementType?,
        resetTargetsToDefault: Bool = false
    ) {
        let oldMeasurement = measurementType
        equipment = newEquipment
        measurementType = newEquipment.normalizedMeasurementType(proposedMeasurement)

        if !measurementType.usesWeight {
            for index in setDrafts.indices {
                setDrafts[index].weightInput = ""
            }
        }

        if resetTargetsToDefault || oldMeasurement.targetUnitLabel != measurementType.targetUnitLabel {
            let defaultTarget = measurementType.defaultTargetValue
            for index in setDrafts.indices {
                setDrafts[index].reps = defaultTarget
            }
        } else {
            for index in setDrafts.indices {
                setDrafts[index].reps = measurementType.clampTargetValue(setDrafts[index].reps)
            }
        }
    }

    /// Змінює тип вимірювання в межах допустимих для поточного обладнання.
    mutating func setMeasurementType(_ newMeasurement: ExerciseMeasurementType) {
        setEquipmentAndMeasurement(
            equipment: equipment,
            measurementType: newMeasurement,
            resetTargetsToDefault: false
        )
    }

    /// Застосовує обрану вправу з каталогу або швидкої підказки, синхронізуючи обладнання, одиниці виміру та історію.
    @discardableResult
    mutating func applySelectedExercise(
        named selectedName: String,
        catalogItem: CatalogExerciseItem? = nil,
        customExercises: [CustomExercise] = [],
        history: [WorkoutRecord] = [],
        prefillFromHistory: Bool = true
    ) -> Bool {
        name = selectedName
        let resolvedCatalogItem = catalogItem
            ?? ExerciseCatalog.item(named: selectedName, customExercises: customExercises)

        if prefillFromHistory,
           let latest = WorkoutAnalytics.latestExecutedExercise(named: selectedName, in: history) {
            let historicalDraft = WorkoutDraftExercise(exercise: latest, overridingName: selectedName)
            equipment = historicalDraft.equipment
            measurementType = historicalDraft.measurementType
            setDrafts = historicalDraft.setDrafts
            return true
        }

        let targetEquipment = resolvedCatalogItem?.equipment ?? .barbell
        let targetMeasurement = targetEquipment.normalizedMeasurementType(resolvedCatalogItem?.measurementType)
        equipment = targetEquipment
        measurementType = targetMeasurement
        setDrafts = Self.makeUniformSetDrafts(
            weightInput: "",
            sets: sets,
            reps: targetMeasurement.defaultTargetValue,
            measurementType: targetMeasurement
        )
        return false
    }

    /// Каскадно оновлює вагу підходу `index` та всіх наступних підходів (`index..<setDrafts.count`).
    mutating func updateSetWeight(at index: Int, to newWeightInput: String) {
        guard setDrafts.indices.contains(index) else { return }
        for targetIndex in index..<setDrafts.count {
            setDrafts[targetIndex].weightInput = newWeightInput
        }
    }

    mutating func updateSetReps(at index: Int, to newReps: Int) {
        guard setDrafts.indices.contains(index) else { return }
        setDrafts[index].reps = measurementType.clampTargetValue(newReps)
    }

    mutating func toggleSetCompletion(at index: Int) {
        guard setDrafts.indices.contains(index) else { return }
        setDrafts[index].isCompleted.toggle()
    }

    mutating func setAllSetsCompleted(_ completed: Bool) {
        for index in setDrafts.indices {
            setDrafts[index].isCompleted = completed
        }
    }

    mutating func updateSetCount(_ newCount: Int) {
        let clamped = min(30, max(1, newCount))
        if clamped > setDrafts.count {
            let inheritedWeight = measurementType.usesWeight ? (setDrafts.last?.weightInput ?? "") : ""
            let inheritedReps = setDrafts.last?.reps ?? measurementType.defaultTargetValue
            let extraCount = clamped - setDrafts.count
            for _ in 0..<extraCount {
                setDrafts.append(
                    WorkoutDraftSet(
                        weightInput: inheritedWeight,
                        reps: inheritedReps,
                        isCompleted: false
                    )
                )
            }
        } else if clamped < setDrafts.count {
            setDrafts.removeLast(setDrafts.count - clamped)
        }
    }

    func makeExercise() -> Exercise? {
        let cleanName = trimmedName
        guard !cleanName.isEmpty,
              let weights = parsedSetWeights,
              !setDrafts.isEmpty else {
            return nil
        }

        let repsList = setDrafts.map { measurementType.clampTargetValue($0.reps) }
        guard repsList.allSatisfy({ $0 >= 1 }) else {
            return nil
        }

        let normalizedWeights = measurementType.usesWeight
            ? weights
            : Array(repeating: 0.0, count: setDrafts.count)
        let representativeWeight = measurementType.usesWeight ? (normalizedWeights.max() ?? 0.0) : 0.0
        let representativeReps = repsList.first ?? 1

        return Exercise(
            exerciseName: cleanName,
            weight: representativeWeight,
            sets: setDrafts.count,
            reps: representativeReps,
            setWeights: normalizedWeights,
            setReps: repsList,
            equipment: equipment,
            measurementType: measurementType
        )
    }

    static func makeUniformSetDrafts(
        weightInput: String = "",
        sets: Int = 3,
        reps: Int = 8,
        measurementType: ExerciseMeasurementType = .weightAndReps
    ) -> [WorkoutDraftSet] {
        let clampedSets = min(30, max(1, sets))
        let clampedReps = measurementType.clampTargetValue(reps)
        let resolvedWeightInput = measurementType.usesWeight ? weightInput : ""
        return (0..<clampedSets).map { _ in
            WorkoutDraftSet(
                weightInput: resolvedWeightInput,
                reps: clampedReps,
                isCompleted: false
            )
        }
    }

    /// Повертає підходи з останнього виконання вправи в історії (або дефолтні порожні підходи за типом вимірювання).
    static func prefilledSetDrafts(
        for exerciseName: String,
        history: [WorkoutRecord],
        customExercises: [CustomExercise] = [],
        fallbackSets: Int = 3,
        fallbackReps: Int? = nil
    ) -> (sets: [WorkoutDraftSet], didPrefillFromHistory: Bool) {
        if let latest = WorkoutAnalytics.latestExecutedExercise(named: exerciseName, in: history) {
            return (WorkoutDraftExercise(exercise: latest).setDrafts, true)
        }
        let catalogItem = ExerciseCatalog.item(named: exerciseName, customExercises: customExercises)
        let resolvedMeasurement = catalogItem?.measurementType ?? .weightAndReps
        let targetReps = fallbackReps ?? resolvedMeasurement.defaultTargetValue
        return (
            makeUniformSetDrafts(
                weightInput: "",
                sets: fallbackSets,
                reps: targetReps,
                measurementType: resolvedMeasurement
            ),
            false
        )
    }

    /// Формує чернетку тренування з шаблону, підтягуючи показники з останнього виконання кожної вправи (якщо `history` передано).
    static func from(
        template: Template,
        history: [WorkoutRecord] = []
    ) -> [WorkoutDraftExercise] {
        template.execrcises.map { templateExercise in
            if !history.isEmpty,
               let latest = WorkoutAnalytics.latestExecutedExercise(
                   named: templateExercise.exerciseName,
                   in: history
               ) {
                return WorkoutDraftExercise(
                    exercise: latest,
                    overridingName: templateExercise.exerciseName
                )
            }
            return WorkoutDraftExercise(exercise: templateExercise)
        }
    }

    /// Формує чернетку для повторення раніше виконаного тренування, підтягуючи актуальні показники з останнього виконання кожної вправи.
    static func from(
        repeatingWorkout workout: WorkoutRecord,
        history: [WorkoutRecord] = []
    ) -> [WorkoutDraftExercise] {
        workout.exercises.map { workoutExercise in
            if !history.isEmpty,
               let latest = WorkoutAnalytics.latestExecutedExercise(
                   named: workoutExercise.exerciseName,
                   in: history
               ) {
                return WorkoutDraftExercise(
                    exercise: latest,
                    overridingName: workoutExercise.exerciseName
                )
            }
            return WorkoutDraftExercise(exercise: workoutExercise)
        }
    }

    /// Точне відображення збереженого тренування для екрана редагування `EditWorkoutView`.
    static func from(workout: WorkoutRecord) -> [WorkoutDraftExercise] {
        workout.exercises.map { WorkoutDraftExercise(exercise: $0) }
    }

    static func totalVolume(for drafts: [WorkoutDraftExercise]) -> Double {
        drafts.reduce(0.0) { $0 + $1.volume }
    }

    static func completionProgress(for drafts: [WorkoutDraftExercise]) -> (
        completedSets: Int,
        totalSets: Int,
        completedExercises: Int,
        totalExercises: Int
    ) {
        let completedSets = drafts.reduce(0) { $0 + $1.completedSetsCount }
        let totalSets = drafts.reduce(0) { $0 + $1.sets }
        let completedExercises = drafts.reduce(0) { $0 + ($1.isExerciseCompleted ? 1 : 0) }
        return (completedSets, totalSets, completedExercises, drafts.count)
    }

    static func formatWeight(_ weight: Double) -> String {
        guard weight != 0 else { return "0" }
        if weight.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(weight))
        }
        return String(format: "%.1f", weight)
    }
}
