import Charts
import Foundation
import SwiftData
import SwiftUI

struct ProgressDashboardView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \JumpRecord.date, order: .forward) private var jumpRecords: [JumpRecord]
    @Query(sort: \SprintRecord.date, order: .forward) private var sprintRecords: [SprintRecord]
    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query(sort: \Template.name, order: .forward) private var templates: [Template]
    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]
    @Query private var profiles: [AthleteProfile]

    @State private var selectedPeriod: ProgressPeriod = .month
    @State private var selectedWorkoutMetric: WorkoutChartMetric = .volume
    @State private var selectedExerciseName: String = ""
    @State private var selectedJumpID: String = JumpRegistry.defaultJump.id
    @State private var selectedJumpMetric: JumpChartMetric = .height
    @State private var selectedSprintDistance: Double = 30
    @State private var selectedSprintMetric: SprintChartMetric = .time

    @State private var selectedHistoryCategory: HistoryCategory = .workouts
    @State private var selectedHistorySprintDistanceFilter: Double? = nil

    @State private var workoutToEdit: WorkoutRecord?
    @State private var jumpRecordToEdit: JumpRecord?
    @State private var sprintToEdit: SprintRecord?

    private var availableJumps: [any JumpProtocol] {
        JumpRegistry.allJumps
    }

    private var selectedJump: any JumpProtocol {
        JumpRegistry.jump(forID: selectedJumpID)
    }

    private var currentProfile: AthleteProfile? {
        profiles.first
    }

    private var bodyWeightKg: Double? {
        currentProfile?.bodyWeightKg
    }

    private var backupDataSignature: String {
        let profileStamp = currentProfile?.updatedAt.timeIntervalSince1970 ?? 0
        return "\(workouts.count)-\(templates.count)-\(customExercises.count)-\(jumpRecords.count)-\(sprintRecords.count)-\(profileStamp)"
    }

    private var availableJumpMetrics: [JumpChartMetric] {
        JumpChartMetric.availableMetrics(for: selectedJump)
    }

    private var activeJumpMetric: JumpChartMetric {
        JumpChartMetric.normalizedMetric(selectedJumpMetric, for: selectedJump)
    }

    private var jumpSelectionBinding: Binding<String> {
        Binding(
            get: { selectedJumpID },
            set: { newJumpID in
                selectedJumpID = newJumpID
                let jump = JumpRegistry.jump(forID: newJumpID)
                selectedJumpMetric = JumpChartMetric.normalizedMetric(selectedJumpMetric, for: jump)
            }
        )
    }

    private var filteredJumps: [JumpRecord] {
        let currentJumpID = selectedJump.id
        let typeFiltered = jumpRecords.filter { $0.jumpDefinition.id == currentJumpID }
        guard let startDate = selectedPeriod.startDate else {
            return typeFiltered
        }
        return typeFiltered.filter { $0.date >= startDate }
    }

    private var availableSprintDistances: [Double] {
        let existing = Set(sprintRecords.map(\.distance))
        let merged = Set(SprintRecord.presetDistances).union(existing)
        return merged.sorted()
    }

    private var filteredSprints: [SprintRecord] {
        let distanceFiltered = sprintRecords.filter {
            abs($0.distance - selectedSprintDistance) < 0.01
        }
        guard let startDate = selectedPeriod.startDate else {
            return distanceFiltered
        }
        return distanceFiltered.filter { $0.date >= startDate }
    }

    private var jumpPRsByID: [String: JumpRecord] {
        JumpAnalytics.personalRecordsByJumpID(from: jumpRecords)
    }

    private var bestSprintIDByDistance: [Double: UUID] {
        StatusAnalytics.bestSprintsByDistance(from: sprintRecords).mapValues(\.id)
    }

    private var workoutsForHistory: [WorkoutRecord] {
        guard let startDate = selectedPeriod.startDate else { return workouts }
        return workouts.filter { $0.date >= startDate }
    }

    private var jumpRecordsForHistory: [JumpRecord] {
        let reversed = Array(jumpRecords.reversed())
        guard let startDate = selectedPeriod.startDate else { return reversed }
        return reversed.filter { $0.date >= startDate }
    }

    private var uniqueRecordedSprintDistances: [Double] {
        Array(Set(sprintRecords.map(\.distance))).sorted()
    }

    private var sprintRecordsForHistory: [SprintRecord] {
        let reversed = Array(sprintRecords.reversed())
        let periodFiltered: [SprintRecord]
        if let startDate = selectedPeriod.startDate {
            periodFiltered = reversed.filter { $0.date >= startDate }
        } else {
            periodFiltered = reversed
        }
        guard let distanceFilter = selectedHistorySprintDistanceFilter else {
            return periodFiltered
        }
        return periodFiltered.filter { abs($0.distance - distanceFilter) < 0.01 }
    }

    private var workoutsInPeriodCount: Int {
        guard let startDate = selectedPeriod.startDate else { return workouts.count }
        return workouts.filter { $0.date >= startDate }.count
    }

    private var chronologicalFilteredWorkouts: [WorkoutRecord] {
        WorkoutAnalytics.chronologicalWorkouts(workouts, startDate: selectedPeriod.startDate)
    }

    private var availableExerciseNames: [String] {
        WorkoutAnalytics.uniqueExerciseNames(from: workouts)
    }

    private var activeSelectedExerciseName: String {
        if availableExerciseNames.contains(selectedExerciseName) {
            return selectedExerciseName
        }
        return availableExerciseNames.first ?? ""
    }

    private var filteredExerciseProgress: [ExerciseProgressPoint] {
        WorkoutAnalytics.exerciseProgress(
            for: activeSelectedExerciseName,
            in: workouts,
            customExercises: customExercises,
            startDate: selectedPeriod.startDate
        )
    }

    private var activeSelectedExerciseMeasurement: ExerciseMeasurementType {
        filteredExerciseProgress.last?.measurementType
            ?? WorkoutAnalytics.resolvedMeasurementType(
                for: activeSelectedExerciseName,
                in: workouts,
                customExercises: customExercises
            )
    }

    var body: some View {
        NavigationStack {
            List {
                periodSection
                workoutProgressChartSection
                jumpProgressChartSection
                sprintProgressChartSection
                historySection
                backupSection
            }
            .navigationTitle("Прогрес")
            .profileToolbar()
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                syncSelectedExerciseIfNeeded()
                selectedJumpMetric = JumpChartMetric.normalizedMetric(selectedJumpMetric, for: selectedJump)
            }
            .onChange(of: selectedJumpID) { _, newJumpID in
                let jump = JumpRegistry.jump(forID: newJumpID)
                selectedJumpMetric = JumpChartMetric.normalizedMetric(selectedJumpMetric, for: jump)
            }
            .onChange(of: availableExerciseNames) { _, _ in
                syncSelectedExerciseIfNeeded()
            }
            .sheet(item: $workoutToEdit) { workout in
                EditWorkoutView(workout: workout)
            }
            .sheet(item: $jumpRecordToEdit) { record in
                EditJumpRecordView(jumpRecord: record)
            }
            .sheet(item: $sprintToEdit) { record in
                SprintDetailView(
                    sprintRecord: record,
                    isPersonalRecord: bestSprintIDByDistance[record.distance] == record.id
                )
            }
        }
    }

    private var periodSection: some View {
        Section {
            Picker("Період", selection: $selectedPeriod) {
                ForEach(ProgressPeriod.allCases) { period in
                    Text(period.rawValue).tag(period)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                summaryMetricPill(title: "Тренувань", value: "\(workoutsInPeriodCount)")
                summaryMetricPill(title: "Стрибків", value: "\(filteredJumpsCountAllTypes)")
                summaryMetricPill(title: "Спринтів", value: "\(filteredSprintsCountAllDistances)")
            }
            .padding(.top, 4)
        }
    }

    private var filteredJumpsCountAllTypes: Int {
        guard let startDate = selectedPeriod.startDate else { return jumpRecords.count }
        return jumpRecords.filter { $0.date >= startDate }.count
    }

    private var filteredSprintsCountAllDistances: Int {
        guard let startDate = selectedPeriod.startDate else { return sprintRecords.count }
        return sprintRecords.filter { $0.date >= startDate }.count
    }

    private func summaryMetricPill(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var workoutProgressChartSection: some View {
        Section("Динаміка силових тренувань") {
            Picker("Метрика", selection: $selectedWorkoutMetric) {
                ForEach(WorkoutChartMetric.allCases) { metric in
                    Text(metric.rawValue).tag(metric)
                }
            }
            .pickerStyle(.segmented)

            if selectedWorkoutMetric == .volume {
                if chronologicalFilteredWorkouts.isEmpty {
                    ContentUnavailableView(
                        "Немає даних для графіка",
                        systemImage: "dumbbell",
                        description: Text("За обраний період немає силових тренувань.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } else {
                    Chart(chronologicalFilteredWorkouts) { record in
                        AreaMark(
                            x: .value("Дата", record.date),
                            y: .value("Об'єм (кг)", record.totalWeight)
                        )
                        .foregroundStyle(Color.green.opacity(0.14))

                        LineMark(
                            x: .value("Дата", record.date),
                            y: .value("Об'єм (кг)", record.totalWeight)
                        )
                        .foregroundStyle(.green)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Дата", record.date),
                            y: .value("Об'єм (кг)", record.totalWeight)
                        )
                        .foregroundStyle(.green)
                    }
                    .chartYAxisLabel("кг")
                    .chartYScale(
                        domain: .automatic(
                            includesZero: chronologicalFilteredWorkouts.allSatisfy { $0.totalWeight == 0 }
                        )
                    )
                    .frame(height: 200)
                    .padding(.vertical, 6)

                    let totalPeriodVolume = chronologicalFilteredWorkouts.reduce(0.0) { $0 + $1.totalWeight }
                    HStack {
                        Text("Сумарний об'єм за період:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(totalPeriodVolume.rounded())) кг")
                            .font(.caption.bold().monospacedDigit())
                    }

                    if let maxWorkout = chronologicalFilteredWorkouts.max(by: { $0.totalWeight < $1.totalWeight }) {
                        HStack {
                            Text("Максимум за тренування:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int(maxWorkout.totalWeight.rounded())) кг")
                                .font(.caption.bold().monospacedDigit())
                        }
                    }
                }
            } else {
                if availableExerciseNames.isEmpty {
                    ContentUnavailableView(
                        "Немає записаних вправ",
                        systemImage: "dumbbell",
                        description: Text("Додайте силове тренування з вправами, щоб бачити прогрес робочої ваги.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } else {
                    Picker("Вправа", selection: $selectedExerciseName) {
                        ForEach(availableExerciseNames, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    .pickerStyle(.menu)

                    if filteredExerciseProgress.isEmpty {
                        ContentUnavailableView(
                            "Немає даних для графіка",
                            systemImage: "chart.xyaxis.line",
                            description: Text("За обраний період немає записів для вправи «\(activeSelectedExerciseName)».")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    } else {
                        let measurement = activeSelectedExerciseMeasurement
                        let seriesLabel = measurement.progressChartSeriesLabel
                        let allZero = filteredExerciseProgress.allSatisfy { $0.primaryChartValue == 0 }

                        Chart(filteredExerciseProgress) { point in
                            AreaMark(
                                x: .value("Дата", point.date),
                                y: .value(seriesLabel, point.primaryChartValue)
                            )
                            .foregroundStyle(Color.green.opacity(0.14))

                            LineMark(
                                x: .value("Дата", point.date),
                                y: .value(seriesLabel, point.primaryChartValue)
                            )
                            .foregroundStyle(.green)
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("Дата", point.date),
                                y: .value(seriesLabel, point.primaryChartValue)
                            )
                            .foregroundStyle(.green)
                        }
                        .chartYAxisLabel(measurement.progressChartUnit)
                        .chartYScale(domain: .automatic(includesZero: allZero))
                        .frame(height: 200)
                        .padding(.vertical, 6)

                        if let maxPoint = filteredExerciseProgress.max(by: { $0.primaryChartValue < $1.primaryChartValue }) {
                            HStack {
                                Text(measurement.progressChartMaxSummaryLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(measurement.formatProgressValue(maxPoint.primaryChartValue))
                                    .font(.caption.bold().monospacedDigit())
                            }
                        }
                    }
                }
            }
        }
    }

    private func syncSelectedExerciseIfNeeded() {
        if !availableExerciseNames.contains(selectedExerciseName) {
            selectedExerciseName = availableExerciseNames.first ?? ""
        }
    }

    private var jumpProgressChartSection: some View {
        Section("Динаміка стрибків") {
            let currentJump = selectedJump

            Picker("Тип стрибка", selection: jumpSelectionBinding) {
                ForEach(availableJumps, id: \.id) { jump in
                    Text(jump.shortName).tag(jump.id)
                }
            }
            .pickerStyle(.segmented)

            Picker("Метрика", selection: $selectedJumpMetric) {
                ForEach(availableJumpMetrics) { metric in
                    Text(metric.rawValue).tag(metric)
                }
            }
            .pickerStyle(.segmented)

            switch activeJumpMetric {
            case .height:
                if filteredJumps.isEmpty {
                    ContentUnavailableView(
                        "Немає даних для графіка",
                        systemImage: "chart.xyaxis.line",
                        description: Text("За обраний період немає записів \(currentJump.shortName).")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } else {
                    Chart(filteredJumps) { record in
                        AreaMark(
                            x: .value("Дата", record.date),
                            y: .value("Висота (см)", record.height)
                        )
                        .foregroundStyle(Color.blue.opacity(0.12))

                        LineMark(
                            x: .value("Дата", record.date),
                            y: .value("Висота (см)", record.height)
                        )
                        .foregroundStyle(.blue)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Дата", record.date),
                            y: .value("Висота (см)", record.height)
                        )
                        .foregroundStyle(.blue)
                    }
                    .chartYAxisLabel("см")
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 200)
                    .padding(.vertical, 6)

                    if let maxRecord = filteredJumps.max(by: { $0.height < $1.height }) {
                        HStack {
                            Text("Максимум за період:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.1f см", maxRecord.height))
                                .font(.caption.bold().monospacedDigit())
                        }
                    }
                }

            case .rsi:
                let rsiJump = currentJump as? any RSIMeasurableJump
                let rsiRecords = filteredJumps.filter { record in
                    rsiJump?.rsi(for: record) != nil
                }
                if rsiRecords.isEmpty {
                    ContentUnavailableView(
                        "Немає даних RSI",
                        systemImage: "timer",
                        description: Text("Додайте час контакту із землею до записів \(currentJump.shortName), щоб бачити динаміку RSI.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } else {
                    Chart(rsiRecords) { record in
                        let rsiValue = rsiJump?.rsi(for: record) ?? 0
                        AreaMark(
                            x: .value("Дата", record.date),
                            y: .value("RSI", rsiValue)
                        )
                        .foregroundStyle(Color.indigo.opacity(0.14))

                        LineMark(
                            x: .value("Дата", record.date),
                            y: .value("RSI", rsiValue)
                        )
                        .foregroundStyle(.indigo)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Дата", record.date),
                            y: .value("RSI", rsiValue)
                        )
                        .foregroundStyle(.indigo)
                    }
                    .chartYAxisLabel("RSI")
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 200)
                    .padding(.vertical, 6)

                    if let maxRSI = rsiRecords.compactMap({ rsiJump?.rsi(for: $0) }).max() {
                        HStack {
                            Text("Максимальний RSI за період:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.2f", maxRSI))
                                .font(.caption.bold().monospacedDigit())
                        }
                    }
                }

            case .peakPower:
                if let bodyWeightKg {
                    let powerRecords = filteredJumps.filter {
                        currentJump.peakPowerWatts(heightCm: $0.height, bodyWeightKg: bodyWeightKg) != nil
                    }
                    if powerRecords.isEmpty {
                        ContentUnavailableView(
                            "Немає даних для графіка",
                            systemImage: "bolt.slash",
                            description: Text("За обраний період немає записів \(currentJump.shortName).")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    } else {
                        Chart(powerRecords) { record in
                            let watts = currentJump.peakPowerWatts(heightCm: record.height, bodyWeightKg: bodyWeightKg) ?? 0
                            AreaMark(
                                x: .value("Дата", record.date),
                                y: .value("Потужність (Вт)", watts)
                            )
                            .foregroundStyle(Color.purple.opacity(0.14))

                            LineMark(
                                x: .value("Дата", record.date),
                                y: .value("Потужність (Вт)", watts)
                            )
                            .foregroundStyle(.purple)
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("Дата", record.date),
                                y: .value("Потужність (Вт)", watts)
                            )
                            .foregroundStyle(.purple)
                        }
                        .chartYAxisLabel("Вт")
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 200)
                        .padding(.vertical, 6)

                        let maxWatts = powerRecords
                            .compactMap { currentJump.peakPowerWatts(heightCm: $0.height, bodyWeightKg: bodyWeightKg) }
                            .max()
                        if let maxWatts {
                            HStack {
                                Text("Пікова потужність за період:")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(Int(maxWatts.rounded())) Вт")
                                    .font(.caption.bold().monospacedDigit())
                            }
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Не вказано вагу атлета",
                        systemImage: "scalemass",
                        description: Text("Вкажіть вагу тіла у профілі (іконка праворуч угорі) для розрахунку пікової потужності (Вт).")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private var sprintProgressChartSection: some View {
        Section("Динаміка спринтів") {
            Picker("Дистанція", selection: $selectedSprintDistance) {
                ForEach(availableSprintDistances, id: \.self) { distance in
                    Text("\(Int(distance)) м").tag(distance)
                }
            }
            .pickerStyle(.menu)

            Picker("Метрика", selection: $selectedSprintMetric) {
                ForEach(SprintChartMetric.allCases) { metric in
                    Text(metric.rawValue).tag(metric)
                }
            }
            .pickerStyle(.segmented)

            if filteredSprints.isEmpty {
                ContentUnavailableView(
                    "Немає даних для графіка",
                    systemImage: "figure.run",
                    description: Text("За обраний період немає забігів на \(Int(selectedSprintDistance)) м.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } else {
                Chart(filteredSprints) { record in
                    let yValue = selectedSprintMetric == .time ? record.time : record.averageSpeedMPS

                    AreaMark(
                        x: .value("Дата", record.date),
                        y: .value(selectedSprintMetric.rawValue, yValue)
                    )
                    .foregroundStyle(Color.orange.opacity(0.12))

                    LineMark(
                        x: .value("Дата", record.date),
                        y: .value(selectedSprintMetric.rawValue, yValue)
                    )
                    .foregroundStyle(.orange)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Дата", record.date),
                        y: .value(selectedSprintMetric.rawValue, yValue)
                    )
                    .foregroundStyle(.orange)
                }
                .chartYAxisLabel(selectedSprintMetric == .time ? "с" : "м/с")
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 200)
                .padding(.vertical, 6)

                if let best = filteredSprints.min(by: { $0.time < $1.time }) {
                    HStack {
                        Text("Кращий результат за період:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(SprintStopwatch.formatTime(best.time)) с (\(String(format: "%.2f", best.averageSpeedMPS)) м/с)")
                            .font(.caption.bold().monospacedDigit())
                    }
                }
            }
        }
    }

    // MARK: - Історія записів

    private var historySection: some View {
        Section("Історія записів") {
            Picker("Категорія історії", selection: $selectedHistoryCategory) {
                ForEach(HistoryCategory.allCases) { category in
                    Text(category.rawValue).tag(category)
                }
            }
            .pickerStyle(.segmented)

            switch selectedHistoryCategory {
            case .workouts:
                workoutHistoryContent
            case .jumps:
                jumpHistoryContent
            case .sprints:
                sprintHistoryContent
            }
        }
    }

    @ViewBuilder
    private var workoutHistoryContent: some View {
        if workoutsForHistory.isEmpty {
            ContentUnavailableView(
                "Немає записаних тренувань",
                systemImage: "dumbbell",
                description: Text("За обраний період немає силових тренувань.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } else {
            ForEach(workoutsForHistory) { workout in
                Button {
                    workoutToEdit = workout
                } label: {
                    WorkoutHistoryRow(workout: workout)
                }
                .buttonStyle(.borderless)
                .tint(.primary)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        deleteWorkout(workout)
                    } label: {
                        Label("Видалити", systemImage: "trash")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var jumpHistoryContent: some View {
        if jumpRecordsForHistory.isEmpty {
            ContentUnavailableView(
                "Немає замірів стрибків",
                systemImage: "figure.cross.training",
                description: Text("За обраний період немає записаних стрибків.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } else {
            ForEach(jumpRecordsForHistory) { record in
                let jump = record.jumpDefinition
                let isPR = jumpPRsByID[jump.id]?.persistentModelID == record.persistentModelID

                Button {
                    jumpRecordToEdit = record
                } label: {
                    JumpHistoryRow(
                        jumpRecord: record,
                        isPersonalRecord: isPR,
                        bodyWeightKg: bodyWeightKg
                    )
                }
                .buttonStyle(.borderless)
                .tint(.primary)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        deleteJumpRecord(record)
                    } label: {
                        Label("Видалити", systemImage: "trash")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var sprintHistoryContent: some View {
        if uniqueRecordedSprintDistances.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    sprintFilterChip(title: "Усі", distance: nil)
                    ForEach(uniqueRecordedSprintDistances, id: \.self) { distance in
                        sprintFilterChip(
                            title: "\(SprintHistoryRow.formatDistance(distance)) м",
                            distance: distance
                        )
                    }
                }
                .padding(.vertical, 2)
            }
        }

        if sprintRecordsForHistory.isEmpty {
            ContentUnavailableView(
                "Немає записаних забігів",
                systemImage: "figure.run",
                description: Text("За обраний період немає забігів.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } else {
            ForEach(sprintRecordsForHistory) { sprint in
                Button {
                    sprintToEdit = sprint
                } label: {
                    SprintHistoryRow(
                        sprint: sprint,
                        isPersonalRecord: bestSprintIDByDistance[sprint.distance] == sprint.id
                    )
                }
                .buttonStyle(.borderless)
                .tint(.primary)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        deleteSprint(sprint)
                    } label: {
                        Label("Видалити", systemImage: "trash")
                    }
                }
            }
        }
    }

    private func sprintFilterChip(title: String, distance: Double?) -> some View {
        let isSelected = selectedHistorySprintDistanceFilter == distance
        return Button {
            selectedHistorySprintDistanceFilter = distance
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.accentColor : Color(.secondarySystemFill),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Резервна копія (компактна секція в кінці)

    private var backupSection: some View {
        Section {
            BackupMenuButton(dataSignature: backupDataSignature)
        }
    }

    // MARK: - Видалення записів

    private func deleteWorkout(_ workout: WorkoutRecord) {
        withAnimation {
            modelContext.delete(workout)
            try? modelContext.save()
        }
    }

    private func deleteJumpRecord(_ record: JumpRecord) {
        withAnimation {
            modelContext.delete(record)
            try? modelContext.save()
        }
    }

    private func deleteSprint(_ sprint: SprintRecord) {
        withAnimation {
            let deletedDistance = sprint.distance
            let deletedID = sprint.id
            modelContext.delete(sprint)
            try? modelContext.save()

            if let filter = selectedHistorySprintDistanceFilter,
               abs(filter - deletedDistance) < 0.01,
               !sprintRecords.contains(where: { abs($0.distance - filter) < 0.01 && $0.id != deletedID }) {
                selectedHistorySprintDistanceFilter = nil
            }
        }
    }
}

#Preview {
    ProgressDashboardView()
        .modelContainer(
            for: [
                WorkoutRecord.self,
                Exercise.self,
                JumpRecord.self,
                Template.self,
                SprintRecord.self,
                AthleteProfile.self,
                CustomExercise.self
            ],
            inMemory: true
        )
}
