import Charts
import Foundation
import SwiftData
import SwiftUI

struct ProgressDashboardView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \JumpRecord.date, order: .forward) private var jumpRecords: [JumpRecord]
    @Query(sort: \SprintRecord.date, order: .forward) private var sprintRecords: [SprintRecord]
    @Query(sort: \WorkoutRecord.date, order: .reverse) private var workouts: [WorkoutRecord]
    @Query private var profiles: [AthleteProfile]

    @State private var selectedPeriod: ProgressPeriod = .month
    @State private var selectedWorkoutMetric: WorkoutChartMetric = .volume
    @State private var selectedExerciseName: String = ""
    @State private var selectedJumpID: String = JumpRegistry.defaultJump.id
    @State private var selectedJumpMetric: JumpChartMetric = .height
    @State private var selectedSprintDistance: Double = 30
    @State private var selectedSprintMetric: SprintChartMetric = .time

    @State private var weightInput: String = ""
    @State private var showWeightSavedBanner = false
    @State private var showWeightError = false
    @State private var weightBannerTask: Task<Void, Never>?
    @FocusState private var isWeightFieldFocused: Bool

    private let summarySprintDistances: [Double] = [10, 30, 60, 100]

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

    private var cnsReadiness: CNSReadinessSummary? {
        JumpAnalytics.cnsReadiness(from: jumpRecords)
    }

    private var eurSummary: EURSummary? {
        JumpAnalytics.eccentricUtilizationRatio(
            from: jumpRecords,
            startDate: selectedPeriod.startDate
        ) ?? JumpAnalytics.eccentricUtilizationRatio(from: jumpRecords)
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
            startDate: selectedPeriod.startDate
        )
    }

    var body: some View {
        NavigationStack {
            List {
                periodSection
                personalRecordsSection
                workoutProgressChartSection
                jumpProgressChartSection
                sprintProgressChartSection
                if let readiness = cnsReadiness {
                    cnsSummarySection(readiness)
                }
                if let eur = eurSummary {
                    eurSummarySection(eur)
                }
                athleteProfileSection
            }
            .navigationTitle("Прогрес")
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                if weightInput.isEmpty, let weight = bodyWeightKg {
                    weightInput = String(format: "%.1f", weight)
                }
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
            .onChange(of: bodyWeightKg) { _, newValue in
                if !isWeightFieldFocused, let newValue {
                    weightInput = String(format: "%.1f", newValue)
                }
            }
            .alert("Помилка", isPresented: $showWeightError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text("Введіть коректну вагу тіла в кілограмах.")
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

    private var personalRecordsSection: some View {
        Section("Особисті рекорди (PR)") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Стрибки")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(availableJumps, id: \.id) { jump in
                        let record = jumpPRsByID[jump.id]
                        VStack(alignment: .leading, spacing: 2) {
                            Text(jump.shortName)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)

                            if let record {
                                Text(jump.formattedHeight(for: record))
                                    .font(.headline.monospacedDigit())

                                if let rsiJump = jump as? any RSIMeasurableJump,
                                   let rsiValue = rsiJump.rsi(for: record) {
                                    Text(rsiJump.formattedRSI(rsiValue))
                                        .font(.caption.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(.indigo)
                                }

                                if let bodyWeightKg,
                                   let watts = jump.peakPowerWatts(heightCm: record.height, bodyWeightKg: bodyWeightKg) {
                                    Text("\(Int(watts.rounded())) Вт")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Text("—")
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                Divider()

                Text("Спринти")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(summarySprintDistances, id: \.self) { distance in
                        let best = bestSprint(for: distance)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(Int(distance)) м")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                            if let best {
                                Text("\(SprintStopwatch.formatTime(best.time)) с")
                                    .font(.headline.monospacedDigit())
                                Text(String(format: "%.2f м/с", best.averageSpeedMPS))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("—")
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(.vertical, 4)
        }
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
                    .chartYScale(domain: .automatic(includesZero: false))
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
                        Chart(filteredExerciseProgress) { point in
                            AreaMark(
                                x: .value("Дата", point.date),
                                y: .value("Вага (кг)", point.maxWeight)
                            )
                            .foregroundStyle(Color.green.opacity(0.14))

                            LineMark(
                                x: .value("Дата", point.date),
                                y: .value("Вага (кг)", point.maxWeight)
                            )
                            .foregroundStyle(.green)
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("Дата", point.date),
                                y: .value("Вага (кг)", point.maxWeight)
                            )
                            .foregroundStyle(.green)
                        }
                        .chartYAxisLabel("кг")
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 200)
                        .padding(.vertical, 6)

                        if let maxPoint = filteredExerciseProgress.max(by: { $0.maxWeight < $1.maxWeight }) {
                            HStack {
                                Text("Максимальна вага за період:")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.1f кг", maxPoint.maxWeight))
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

            // Для всіх стрибків доступні вкладки Висота (см) і Потужність (Вт),
            // а для тих, у кого можна обчислити RSI (RSIMeasurableJump, напр. DJ), додається нова вкладка RSI.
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
                        description: Text("Збережіть вагу тіла в секції «Профіль атлета» нижче для розрахунку пікової потужності (Вт).")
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

    private func cnsSummarySection(_ readiness: CNSReadinessSummary) -> some View {
        Section("Стан ЦНС") {
            HStack(spacing: 12) {
                Image(systemName: readiness.level.iconName)
                    .font(.title2)
                    .foregroundStyle(readiness.level.color)

                VStack(alignment: .leading, spacing: 2) {
                    Text(readiness.level.title)
                        .font(.headline)
                        .foregroundStyle(readiness.level.color)
                    Text(readiness.level.recommendation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(String(format: "%+.1f%%", readiness.percentDeviation))
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(readiness.level.color)
            }
        }
    }

    private func eurSummarySection(_ eur: EURSummary) -> some View {
        Section("Індекс пружності EUR (CMJ / SJ)") {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(eur.level.title)
                        .font(.headline)
                        .foregroundStyle(eur.level.color)
                    Spacer()
                    Text(String(format: "%.2f (%+.1f%%)", eur.ratio, eur.percentGain))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(eur.level.color)
                }

                Text(eur.level.recommendation)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(String(format: "Кращий CMJ: %.1f см • Кращий SJ: %.1f см", eur.bestCMJ, eur.bestSJ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var athleteProfileSection: some View {
        Section("Профіль атлета (Sayers)") {
            HStack {
                Text("Вага тіла (кг)")
                Spacer()
                TextField("Напр. 75.0", text: $weightInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 110)
                    .textFieldStyle(.roundedBorder)
                    .focused($isWeightFieldFocused)
            }

            HStack {
                Button("Зберегти вагу") {
                    saveBodyWeight()
                }
                .buttonStyle(.borderedProminent)

                Spacer()

                if showWeightSavedBanner {
                    Label("Збережено", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else if let bodyWeightKg {
                    Text("Поточна: \(bodyWeightKg, specifier: "%.1f") кг")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Text("Вага тіла використовується для розрахунку пікової потужності стрибка (Вт) за формулою Sayers.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func bestSprint(for distance: Double) -> SprintRecord? {
        sprintRecords
            .filter { abs($0.distance - distance) < 0.01 }
            .min { $0.time < $1.time }
    }

    private func saveBodyWeight() {
        isWeightFieldFocused = false
        showWeightSavedBanner = false
        weightBannerTask?.cancel()

        switch AthleteProfile.saveBodyWeight(
            from: weightInput,
            existingProfile: currentProfile,
            in: modelContext
        ) {
        case .saved(let savedWeight):
            weightInput = String(format: "%.1f", savedWeight)
            showWeightSavedBanner = true
            weightBannerTask = Task {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                showWeightSavedBanner = false
            }
        case .invalidInput:
            Task { @MainActor in
                showWeightError = true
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
