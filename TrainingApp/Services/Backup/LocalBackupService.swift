import Foundation
import SwiftData

@MainActor
enum LocalBackupService {
    private static let csvHeader = "record_type,id,date,title,primary_metric,secondary_metric,notes,payload_json"

    static func defaultFilename(for format: BackupExportFormat, date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let stamp = formatter.string(from: date)
        return "TrainingTracker-Backup-\(stamp).\(format.fileExtension)"
    }

    static func buildPayload(
        from context: ModelContext,
        exportedAt: Date = Date()
    ) throws -> TrainingBackupPayload {
        let profiles = try context.fetch(FetchDescriptor<AthleteProfile>())
        let customExercises = try context.fetch(
            FetchDescriptor<CustomExercise>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
        )
        let templates = try context.fetch(
            FetchDescriptor<Template>(sortBy: [SortDescriptor(\.name, order: .forward)])
        )
        let workouts = try context.fetch(
            FetchDescriptor<WorkoutRecord>(sortBy: [SortDescriptor(\.date, order: .forward)])
        )
        let jumps = try context.fetch(
            FetchDescriptor<JumpRecord>(sortBy: [SortDescriptor(\.date, order: .forward)])
        )
        let sprints = try context.fetch(
            FetchDescriptor<SprintRecord>(sortBy: [SortDescriptor(\.date, order: .forward)])
        )

        let profileDTO = profiles.first.map { profile in
            BackupProfileDTO(
                id: profile.id,
                name: profile.name,
                heightCm: profile.heightCm,
                bodyWeightKg: profile.bodyWeightKg,
                updatedAt: profile.updatedAt
            )
        }

        let customExerciseDTOs = customExercises.map { item in
            BackupCustomExerciseDTO(
                id: item.id,
                name: item.name,
                categoryRawValue: item.category.rawValue,
                equipmentRawValue: item.equipment.rawValue,
                measurementTypeRawValue: item.measurementType.rawValue,
                createdAt: item.createdAt,
                notes: item.notes
            )
        }

        let templateDTOs = templates.map { template in
            let sortedExercises = template.execrcises
                .sorted { $0.exerciseName.localizedCaseInsensitiveCompare($1.exerciseName) == .orderedAscending }
                .map { exercise in
                    BackupExerciseDTO(
                        id: exercise.id,
                        exerciseName: exercise.exerciseName,
                        weight: exercise.weight,
                        sets: exercise.sets,
                        reps: exercise.reps,
                        setWeights: exercise.setWeights,
                        setReps: exercise.setReps,
                        equipmentRawValue: exercise.equipmentRawValue,
                        measurementTypeRawValue: exercise.measurementTypeRawValue
                    )
                }
            return BackupTemplateDTO(name: template.name, exercises: sortedExercises)
        }

        let workoutDTOs = workouts.map { workout in
            let sortedExercises = workout.exercises
                .sorted { $0.exerciseName.localizedCaseInsensitiveCompare($1.exerciseName) == .orderedAscending }
                .map { exercise in
                    BackupExerciseDTO(
                        id: exercise.id,
                        exerciseName: exercise.exerciseName,
                        weight: exercise.weight,
                        sets: exercise.sets,
                        reps: exercise.reps,
                        setWeights: exercise.setWeights,
                        setReps: exercise.setReps,
                        equipmentRawValue: exercise.equipmentRawValue,
                        measurementTypeRawValue: exercise.measurementTypeRawValue
                    )
                }
            return BackupWorkoutDTO(
                id: workout.id,
                date: workout.date,
                name: workout.name,
                totalWeight: workout.totalWeight,
                exercises: sortedExercises
            )
        }

        let jumpDTOs = jumps.map { jump in
            BackupJumpDTO(
                id: jump.id,
                date: jump.date,
                height: jump.height,
                typeRawValue: jump.type.rawValue,
                typeIdentifier: jump.resolvedJumpID,
                flightTime: jump.flightTime,
                contactTime: jump.contactTime,
                notes: jump.notes
            )
        }

        let sprintDTOs = sprints.map { sprint in
            BackupSprintDTO(
                id: sprint.id,
                date: sprint.date,
                distance: sprint.distance,
                time: sprint.time,
                splits: sprint.splits,
                splitDistances: sprint.splitDistances,
                startTypeRawValue: sprint.startType.rawValue,
                surfaceRawValue: sprint.surface.rawValue,
                notes: sprint.notes
            )
        }

        return TrainingBackupPayload(
            schemaVersion: TrainingBackupPayload.currentSchemaVersion,
            exportedAt: exportedAt,
            profile: profileDTO,
            customExercises: customExerciseDTOs,
            templates: templateDTOs,
            workouts: workoutDTOs,
            jumps: jumpDTOs,
            sprints: sprintDTOs
        )
    }

    static func exportData(
        format: BackupExportFormat,
        from context: ModelContext,
        exportedAt: Date = Date()
    ) throws -> Data {
        switch format {
        case .json:
            return try exportJSONData(from: context, exportedAt: exportedAt)
        case .csv:
            return try exportCSVData(from: context, exportedAt: exportedAt)
        }
    }

    static func exportJSONData(
        from context: ModelContext,
        exportedAt: Date = Date()
    ) throws -> Data {
        let payload = try buildPayload(from: context, exportedAt: exportedAt)
        let encoder = makeJSONEncoder(prettyPrinted: true)
        return try encoder.encode(payload)
    }

    static func exportCSVData(
        from context: ModelContext,
        exportedAt: Date = Date()
    ) throws -> Data {
        let payload = try buildPayload(from: context, exportedAt: exportedAt)
        let compactEncoder = makeJSONEncoder(prettyPrinted: false)
        let isoFormatter = ISO8601DateFormatter()

        var lines: [String] = [csvHeader]

        if let profile = payload.profile {
            let rowJSON = String(data: try compactEncoder.encode(profile), encoding: .utf8) ?? ""
            lines.append(makeCSVLine([
                "profile",
                profile.id.uuidString,
                isoFormatter.string(from: profile.updatedAt),
                profile.name ?? "",
                profile.heightCm.map { String(format: "%.1f", $0) } ?? "",
                profile.bodyWeightKg.map { String(format: "%.1f", $0) } ?? "",
                "",
                rowJSON
            ]))
        }

        for custom in payload.customExercises {
            let rowJSON = String(data: try compactEncoder.encode(custom), encoding: .utf8) ?? ""
            let metaSummary = [custom.equipmentRawValue, custom.measurementTypeRawValue]
                .compactMap { $0 }
                .joined(separator: " | ")
            lines.append(makeCSVLine([
                "custom_exercise",
                custom.id.uuidString,
                isoFormatter.string(from: custom.createdAt),
                custom.name,
                custom.categoryRawValue,
                metaSummary,
                custom.notes ?? "",
                rowJSON
            ]))
        }

        for template in payload.templates {
            let rowJSON = String(data: try compactEncoder.encode(template), encoding: .utf8) ?? ""
            lines.append(makeCSVLine([
                "template",
                "",
                isoFormatter.string(from: exportedAt),
                template.name,
                "\(template.exercises.count)",
                "",
                "",
                rowJSON
            ]))
        }

        for workout in payload.workouts {
            let rowJSON = String(data: try compactEncoder.encode(workout), encoding: .utf8) ?? ""
            lines.append(makeCSVLine([
                "workout",
                workout.id.uuidString,
                isoFormatter.string(from: workout.date),
                workout.name,
                String(format: "%.1f", workout.totalWeight),
                "\(workout.exercises.count)",
                "",
                rowJSON
            ]))
        }

        for jump in payload.jumps {
            let rowJSON = String(data: try compactEncoder.encode(jump), encoding: .utf8) ?? ""
            lines.append(makeCSVLine([
                "jump",
                jump.id.uuidString,
                isoFormatter.string(from: jump.date),
                jump.typeIdentifier ?? jump.typeRawValue,
                String(format: "%.1f", jump.height),
                jump.contactTime.map { String(format: "%.3f", $0) } ?? "",
                jump.notes ?? "",
                rowJSON
            ]))
        }

        for sprint in payload.sprints {
            let rowJSON = String(data: try compactEncoder.encode(sprint), encoding: .utf8) ?? ""
            lines.append(makeCSVLine([
                "sprint",
                sprint.id.uuidString,
                isoFormatter.string(from: sprint.date),
                String(format: "%.1f", sprint.distance),
                String(format: "%.3f", sprint.time),
                sprint.startTypeRawValue,
                sprint.notes ?? "",
                rowJSON
            ]))
        }

        let csvString = lines.joined(separator: "\n")
        return Data(csvString.utf8)
    }

    static func writeTemporaryExportFile(
        format: BackupExportFormat,
        from context: ModelContext,
        exportedAt: Date = Date()
    ) throws -> URL {
        let data = try exportData(format: format, from: context, exportedAt: exportedAt)
        let filename = defaultFilename(for: format, date: exportedAt)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    @discardableResult
    static func importData(
        _ data: Data,
        into context: ModelContext
    ) throws -> BackupImportSummary {
        let trimmedText = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmedText.isEmpty else {
            throw CocoaError(.coderReadCorrupt)
        }

        let payload: TrainingBackupPayload
        if trimmedText.hasPrefix("{") {
            let decoder = makeJSONDecoder()
            payload = try decoder.decode(TrainingBackupPayload.self, from: Data(trimmedText.utf8))
        } else {
            payload = try decodeCSVPayload(from: trimmedText)
        }

        return try applyPayload(payload, into: context)
    }

    // MARK: - Застосування імпортованих даних із дедуплікацією

    private static func applyPayload(
        _ payload: TrainingBackupPayload,
        into context: ModelContext
    ) throws -> BackupImportSummary {
        var summary = BackupImportSummary()

        // 1. Профіль атлета
        if let profileDTO = payload.profile,
           (profileDTO.name != nil || profileDTO.heightCm != nil || profileDTO.bodyWeightKg != nil) {
            let existingProfiles = try context.fetch(FetchDescriptor<AthleteProfile>())
            if let existing = existingProfiles.first {
                var changed = false
                if existing.name == nil, let importedName = AthleteProfile.normalizeName(profileDTO.name) {
                    existing.name = importedName
                    changed = true
                } else if profileDTO.updatedAt > existing.updatedAt,
                          let importedName = AthleteProfile.normalizeName(profileDTO.name),
                          existing.name != importedName {
                    existing.name = importedName
                    changed = true
                }

                if existing.heightCm == nil, let importedHeight = profileDTO.heightCm, importedHeight > 0 {
                    existing.heightCm = importedHeight
                    changed = true
                } else if profileDTO.updatedAt > existing.updatedAt,
                          let importedHeight = profileDTO.heightCm,
                          importedHeight > 0,
                          existing.heightCm != importedHeight {
                    existing.heightCm = importedHeight
                    changed = true
                }

                if existing.bodyWeightKg == nil, let importedWeight = profileDTO.bodyWeightKg, importedWeight > 0 {
                    existing.bodyWeightKg = importedWeight
                    changed = true
                } else if profileDTO.updatedAt > existing.updatedAt,
                          let importedWeight = profileDTO.bodyWeightKg,
                          importedWeight > 0,
                          existing.bodyWeightKg != importedWeight {
                    existing.bodyWeightKg = importedWeight
                    changed = true
                }

                if changed {
                    existing.updatedAt = max(existing.updatedAt, profileDTO.updatedAt)
                    summary.profileUpdated = true
                }
            } else {
                let created = AthleteProfile(
                    id: profileDTO.id,
                    name: profileDTO.name,
                    heightCm: profileDTO.heightCm,
                    bodyWeightKg: profileDTO.bodyWeightKg,
                    updatedAt: profileDTO.updatedAt
                )
                context.insert(created)
                summary.profileUpdated = true
            }
        }

        // 2. Власні вправи користувача
        let existingCustomExercises = try context.fetch(FetchDescriptor<CustomExercise>())
        var customIDs = Set(existingCustomExercises.map(\.id))
        var normalizedCustomNames = Set(existingCustomExercises.map { WorkoutAnalytics.normalizedExerciseKey($0.name) })
        let builtInNames = Set(ExerciseCatalog.builtInExercises.map { WorkoutAnalytics.normalizedExerciseKey($0.name) })

        for dto in payload.customExercises {
            let normalized = WorkoutAnalytics.normalizedExerciseKey(dto.name)
            guard !normalized.isEmpty else { continue }
            if customIDs.contains(dto.id) || normalizedCustomNames.contains(normalized) || builtInNames.contains(normalized) {
                summary.duplicatesSkipped = summary.duplicatesSkipped + 1
                continue
            }
            let category = ExerciseCategory(rawValue: dto.categoryRawValue) ?? .legs
            let equipment = dto.equipmentRawValue.flatMap(EquipmentType.init(rawValue:)) ?? .barbell
            let measurement = dto.measurementTypeRawValue.flatMap(ExerciseMeasurementType.init(rawValue:))
            let created = CustomExercise(
                id: dto.id,
                name: dto.name.trimmingCharacters(in: .whitespacesAndNewlines),
                category: category,
                equipment: equipment,
                measurementType: equipment.normalizedMeasurementType(measurement),
                createdAt: dto.createdAt,
                notes: dto.notes
            )
            context.insert(created)
            customIDs.insert(created.id)
            normalizedCustomNames.insert(normalized)
            summary.customExercisesImported += 1
        }

        // 3. Шаблони тренувань
        let existingTemplates = try context.fetch(FetchDescriptor<Template>())
        var existingTemplateNames = Set(existingTemplates.map { WorkoutAnalytics.normalizedExerciseKey($0.name) })

        for dto in payload.templates {
            let normalizedName = WorkoutAnalytics.normalizedExerciseKey(dto.name)
            guard !normalizedName.isEmpty else { continue }
            if existingTemplateNames.contains(normalizedName) {
                summary.duplicatesSkipped += 1
                continue
            }
            let exercises = dto.exercises.map { ex in
                Exercise(
                    exerciseName: ex.exerciseName,
                    weight: ex.weight,
                    sets: ex.sets,
                    reps: ex.reps,
                    setWeights: ex.setWeights,
                    setReps: ex.setReps,
                    equipment: ex.equipmentRawValue.flatMap(EquipmentType.init(rawValue:)),
                    measurementType: ex.measurementTypeRawValue.flatMap(ExerciseMeasurementType.init(rawValue:))
                )
            }
            let template = Template(name: dto.name.trimmingCharacters(in: .whitespacesAndNewlines), exercises: exercises)
            context.insert(template)
            existingTemplateNames.insert(normalizedName)
            summary.templatesImported += 1
        }

        // 4. Силові тренування
        let existingWorkouts = try context.fetch(FetchDescriptor<WorkoutRecord>())
        var workoutIDs = Set(existingWorkouts.map(\.id))

        for dto in payload.workouts {
            if workoutIDs.contains(dto.id) {
                summary.duplicatesSkipped += 1
                continue
            }
            let exercises = dto.exercises.map { ex in
                Exercise(
                    exerciseName: ex.exerciseName,
                    weight: ex.weight,
                    sets: ex.sets,
                    reps: ex.reps,
                    setWeights: ex.setWeights,
                    setReps: ex.setReps,
                    equipment: ex.equipmentRawValue.flatMap(EquipmentType.init(rawValue:)),
                    measurementType: ex.measurementTypeRawValue.flatMap(ExerciseMeasurementType.init(rawValue:))
                )
            }
            let resolvedTotalWeight = exercises.isEmpty
                ? dto.totalWeight
                : WorkoutRecord.calculateTotalWeight(for: exercises)
            let workout = WorkoutRecord(
                id: dto.id,
                exercises: exercises,
                date: dto.date,
                name: dto.name,
                totalWeight: resolvedTotalWeight
            )
            context.insert(workout)
            workoutIDs.insert(dto.id)
            summary.workoutsImported += 1
        }

        // 5. Стрибки
        let existingJumps = try context.fetch(FetchDescriptor<JumpRecord>())
        var jumpIDs = Set(existingJumps.map(\.id))

        for dto in payload.jumps {
            if jumpIDs.contains(dto.id) {
                summary.duplicatesSkipped += 1
                continue
            }
            let resolvedJump = JumpRegistry.jump(forID: dto.typeIdentifier ?? dto.typeRawValue)
            let legacyType = JumpType(rawValue: dto.typeRawValue) ?? resolvedJump.legacyJumpType
            let record = JumpRecord(
                date: dto.date,
                id: dto.id,
                height: dto.height,
                type: legacyType,
                flightTime: dto.flightTime,
                contactTime: dto.contactTime,
                notes: dto.notes,
                typeIdentifier: dto.typeIdentifier ?? resolvedJump.id
            )
            context.insert(record)
            jumpIDs.insert(dto.id)
            summary.jumpsImported += 1
        }

        // 6. Спринти
        let existingSprints = try context.fetch(FetchDescriptor<SprintRecord>())
        var sprintIDs = Set(existingSprints.map(\.id))

        for dto in payload.sprints {
            if sprintIDs.contains(dto.id) {
                summary.duplicatesSkipped += 1
                continue
            }
            let startType = SprintStartType(rawValue: dto.startTypeRawValue) ?? .standing
            let surface = SprintSurface(rawValue: dto.surfaceRawValue) ?? .track
            let record = SprintRecord(
                id: dto.id,
                date: dto.date,
                distance: dto.distance,
                time: dto.time,
                splits: dto.splits,
                splitDistances: dto.splitDistances,
                startType: startType,
                surface: surface,
                notes: dto.notes
            )
            context.insert(record)
            sprintIDs.insert(dto.id)
            summary.sprintsImported += 1
        }

        try context.save()
        return summary
    }

    // MARK: - JSON та CSV серіалізація

    private static func makeJSONEncoder(prettyPrinted: Bool) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if prettyPrinted {
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        } else {
            encoder.outputFormatting = [.sortedKeys]
        }
        return encoder
    }

    private static func makeJSONDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func makeCSVLine(_ fields: [String]) -> String {
        fields.map(escapeCSVField).joined(separator: ",")
    }

    private static func escapeCSVField(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    private static func decodeCSVPayload(from text: String) throws -> TrainingBackupPayload {
        let rows = parseCSVRows(text)
        guard rows.count >= 1 else {
            throw CocoaError(.coderReadCorrupt)
        }

        let header = rows[0]
        guard header.first == "record_type" else {
            throw CocoaError(.coderReadCorrupt)
        }

        let decoder = makeJSONDecoder()
        let isoFormatter = ISO8601DateFormatter()

        var profile: BackupProfileDTO?
        var customExercises: [BackupCustomExerciseDTO] = []
        var templates: [BackupTemplateDTO] = []
        var workouts: [BackupWorkoutDTO] = []
        var jumps: [BackupJumpDTO] = []
        var sprints: [BackupSprintDTO] = []

        for row in rows.dropFirst() {
            guard !row.isEmpty else { continue }
            let recordType = row[0].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !recordType.isEmpty else { continue }

            let payloadJSON = row.count >= 8 ? row[7] : ""

            switch recordType {
            case "profile":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    profile = try decoder.decode(BackupProfileDTO.self, from: data)
                } else if row.count >= 6 {
                    let id = UUID(uuidString: row[1]) ?? UUID()
                    let updatedAt = isoFormatter.date(from: row[2]) ?? Date()
                    let name = AthleteProfile.normalizeName(row[3])
                    let height = SprintStopwatch.parseDecimal(row[4])
                    let weight = SprintStopwatch.parseDecimal(row[5])
                    profile = BackupProfileDTO(
                        id: id,
                        name: name,
                        heightCm: height,
                        bodyWeightKg: weight,
                        updatedAt: updatedAt
                    )
                }

            case "custom_exercise":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    customExercises.append(try decoder.decode(BackupCustomExerciseDTO.self, from: data))
                } else if row.count >= 5 {
                    let id = UUID(uuidString: row[1]) ?? UUID()
                    let createdAt = isoFormatter.date(from: row[2]) ?? Date()
                    let metaParts = (row.count >= 6 ? row[5] : "")
                        .split(separator: "|")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    let equipmentRaw = metaParts.first.flatMap { $0.isEmpty ? nil : $0 }
                    let measurementRaw = metaParts.count >= 2 && !metaParts[1].isEmpty ? metaParts[1] : nil
                    let notes = row.count >= 7 && !row[6].isEmpty ? row[6] : nil
                    customExercises.append(
                        BackupCustomExerciseDTO(
                            id: id,
                            name: row[3],
                            categoryRawValue: row[4],
                            equipmentRawValue: equipmentRaw,
                            measurementTypeRawValue: measurementRaw,
                            createdAt: createdAt,
                            notes: notes
                        )
                    )
                }

            case "template":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    templates.append(try decoder.decode(BackupTemplateDTO.self, from: data))
                }

            case "workout":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    workouts.append(try decoder.decode(BackupWorkoutDTO.self, from: data))
                }

            case "jump":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    jumps.append(try decoder.decode(BackupJumpDTO.self, from: data))
                } else if row.count >= 5, let height = SprintStopwatch.parseDecimal(row[4]) {
                    let id = UUID(uuidString: row[1]) ?? UUID()
                    let date = isoFormatter.date(from: row[2]) ?? Date()
                    let jumpDef = JumpRegistry.jump(forID: row[3])
                    let contact = row.count >= 6 ? SprintStopwatch.parseDecimal(row[5]) : nil
                    let notes = row.count >= 7 && !row[6].isEmpty ? row[6] : nil
                    jumps.append(
                        BackupJumpDTO(
                            id: id,
                            date: date,
                            height: height,
                            typeRawValue: jumpDef.legacyJumpType.rawValue,
                            typeIdentifier: jumpDef.id,
                            flightTime: nil,
                            contactTime: contact,
                            notes: notes
                        )
                    )
                }

            case "sprint":
                if !payloadJSON.isEmpty, let data = payloadJSON.data(using: .utf8) {
                    sprints.append(try decoder.decode(BackupSprintDTO.self, from: data))
                } else if row.count >= 5,
                          let distance = SprintStopwatch.parseDecimal(row[3]),
                          let time = SprintStopwatch.parseDecimal(row[4]) {
                    let id = UUID(uuidString: row[1]) ?? UUID()
                    let date = isoFormatter.date(from: row[2]) ?? Date()
                    let startRaw = row.count >= 6 && !row[5].isEmpty ? row[5] : SprintStartType.standing.rawValue
                    let notes = row.count >= 7 && !row[6].isEmpty ? row[6] : nil
                    sprints.append(
                        BackupSprintDTO(
                            id: id,
                            date: date,
                            distance: distance,
                            time: time,
                            splits: [],
                            splitDistances: nil,
                            startTypeRawValue: startRaw,
                            surfaceRawValue: SprintSurface.track.rawValue,
                            notes: notes
                        )
                    )
                }

            default:
                continue
            }
        }

        return TrainingBackupPayload(
            schemaVersion: TrainingBackupPayload.currentSchemaVersion,
            exportedAt: Date(),
            profile: profile,
            customExercises: customExercises,
            templates: templates,
            workouts: workouts,
            jumps: jumps,
            sprints: sprints
        )
    }

    private static func parseCSVRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var insideQuotes = false

        let characters = Array(text)
        var index = 0

        while index < characters.count {
            let char = characters[index]

            if insideQuotes {
                if char == "\"" {
                    if index + 1 < characters.count, characters[index + 1] == "\"" {
                        currentField.append("\"")
                        index += 2
                        continue
                    } else {
                        insideQuotes = false
                    }
                } else {
                    currentField.append(char)
                }
            } else {
                if char == "\"" {
                    insideQuotes = true
                } else if char == "," {
                    currentRow.append(currentField)
                    currentField = ""
                } else if char == "\r" {
                    if index + 1 < characters.count, characters[index + 1] == "\n" {
                        index += 1
                    }
                    currentRow.append(currentField)
                    rows.append(currentRow)
                    currentRow = []
                    currentField = ""
                } else if char == "\n" {
                    currentRow.append(currentField)
                    rows.append(currentRow)
                    currentRow = []
                    currentField = ""
                } else {
                    currentField.append(char)
                }
            }

            index += 1
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            rows.append(currentRow)
        }

        return rows
    }
}
