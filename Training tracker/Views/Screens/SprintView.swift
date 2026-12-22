import Foundation
import SwiftData
import SwiftUI

struct SprintView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SprintRecord.date, order: .reverse) private var sprints: [SprintRecord]

    @State private var measurementMode: SprintMeasurementMode = .stopwatch
    @State private var stopwatch = SprintStopwatch()
    @State private var audioStarter = SprintAudioStarter()
    @State private var videoAnalyzer = SprintVideoAnalyzer()

    @State private var selectedPresetDistance: Double? = 30
    @State private var customDistanceInput: String = ""
    @State private var startType: SprintStartType = .standing
    @State private var surface: SprintSurface = .track
    @State private var isAudioStartEnabled: Bool = false
    @State private var runNotes: String = ""
    @State private var splitDistancesInput: String = ""

    @State private var selectedDistanceFilter: Double? = nil
    @State private var showManualEntry = false
    @State private var sprintToEdit: SprintRecord?

    @State private var showAlert = false
    @State private var alertMessage = ""

    private var activeDistance: Double? {
        selectedPresetDistance ?? SprintStopwatch.parseDecimal(customDistanceInput)
    }

    private var uniqueDistances: [Double] {
        Array(Set(sprints.map(\.distance))).sorted()
    }

    private var filteredSprints: [SprintRecord] {
        guard let selectedDistanceFilter else { return sprints }
        return sprints.filter { $0.distance == selectedDistanceFilter }
    }

    /// Карта найкращих результатів (PR) для кожної дистанції
    private var bestRecordIDByDistance: [Double: UUID] {
        var result: [Double: SprintRecord] = [:]
        for sprint in sprints where sprint.time > 0 {
            if let currentBest = result[sprint.distance] {
                if sprint.time < currentBest.time {
                    result[sprint.distance] = sprint
                }
            } else {
                result[sprint.distance] = sprint
            }
        }
        return result.mapValues(\.id)
    }

    private var currentDistancePR: SprintRecord? {
        guard let activeDistance, activeDistance > 0 else { return nil }
        return sprints
            .filter { $0.distance == activeDistance && $0.time > 0 }
            .min(by: { $0.time < $1.time })
    }

    private var finishedRunSegments: [SprintSplitSegment] {
        guard stopwatch.state == .finished,
              !stopwatch.splits.isEmpty,
              let distance = activeDistance,
              distance > 0,
              stopwatch.finalElapsed > 0 else {
            return []
        }
        let parsedMarks = SprintAnalytics.parseSplitDistanceMarks(
            splitDistancesInput,
            expectedCount: stopwatch.splits.count,
            totalDistance: distance
        )
        return SprintAnalytics.buildSegments(
            totalDistance: distance,
            totalTime: stopwatch.finalElapsed,
            splits: stopwatch.splits,
            splitDistances: parsedMarks
        )
    }

    var body: some View {
        NavigationStack {
            List {
                setupSection
                measurementSection
                if measurementMode == .stopwatch && !stopwatch.splits.isEmpty {
                    liveSplitsSection
                }
                historySection
            }
            .navigationTitle("Спринти")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showManualEntry = true
                    } label: {
                        Label("Ручний ввід", systemImage: "plus.circle")
                    }
                    .disabled(stopwatch.isRunning || audioStarter.isRunning)
                }
            }
            .sheet(isPresented: $showManualEntry) {
                ManualSprintView(
                    initialDistance: activeDistance,
                    initialStartType: startType,
                    initialSurface: surface
                )
            }
            .sheet(item: $sprintToEdit) { record in
                SprintDetailView(
                    sprintRecord: record,
                    isPersonalRecord: bestRecordIDByDistance[record.distance] == record.id
                )
            }
            .alert("Увага", isPresented: $showAlert) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .onDisappear {
                if audioStarter.isRunning {
                    audioStarter.cancel()
                }
            }
        }
    }

    // MARK: - Налаштування забігу

    private var setupSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Дистанція")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let pr = currentDistancePR {
                        Label(
                            "PR: \(SprintStopwatch.formatTime(pr.time)) с",
                            systemImage: "trophy.fill"
                        )
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SprintRecord.presetDistances, id: \.self) { preset in
                            Button {
                                selectedPresetDistance = preset
                            } label: {
                                Text("\(Int(preset)) м")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        selectedPresetDistance == preset
                                            ? Color.accentColor
                                            : Color(.secondarySystemFill),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(selectedPresetDistance == preset ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            selectedPresetDistance = nil
                        } label: {
                            Text("Своя")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    selectedPresetDistance == nil
                                        ? Color.accentColor
                                        : Color(.secondarySystemFill),
                                    in: Capsule()
                                )
                                .foregroundStyle(selectedPresetDistance == nil ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .disabled(stopwatch.isRunning || audioStarter.isRunning)

                if selectedPresetDistance == nil {
                    TextField("Введіть дистанцію (м)", text: $customDistanceInput)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .disabled(stopwatch.isRunning || audioStarter.isRunning)
                }
            }
            .padding(.vertical, 4)

            Picker("Тип старту", selection: $startType) {
                ForEach(SprintStartType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .disabled(stopwatch.isRunning || audioStarter.isRunning)

            Picker("Покриття", selection: $surface) {
                ForEach(SprintSurface.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .disabled(stopwatch.isRunning || audioStarter.isRunning)
        } header: {
            Text("Параметри забігу")
        }
    }

    // MARK: - Замір забігу (Секундомір або Відео)

    private var measurementSection: some View {
        Section {
            Picker("Режим заміру", selection: $measurementMode) {
                ForEach(SprintMeasurementMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .disabled(stopwatch.isRunning || audioStarter.isRunning)

            switch measurementMode {
            case .stopwatch:
                stopwatchContent
            case .video:
                SprintVideoMeasurementSection(
                    analyzer: videoAnalyzer,
                    activeDistance: activeDistance,
                    splitDistancesInput: $splitDistancesInput,
                    runNotes: $runNotes
                ) { elapsed, splits in
                    if saveSprintRun(elapsed: elapsed, splits: splits) {
                        videoAnalyzer.resetMarkers()
                    }
                }
            }
        } header: {
            Text(measurementMode == .stopwatch ? "Секундомір" : "Відеоаналіз забігу")
        }
    }

    @ViewBuilder
    private var stopwatchContent: some View {
        Toggle(isOn: $isAudioStartEnabled) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Аудіо-старт")
                    .fontWeight(.medium)
                Text("«На старт» → «Увага» → випадкова пауза 1.2–2.5 с → сигнал")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .disabled(stopwatch.state != .idle || audioStarter.isRunning)

        VStack(spacing: 14) {
            if audioStarter.isRunning {
                Text(audioStarter.phase.statusText)
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(phaseColor.opacity(0.16), in: Capsule())
                    .foregroundStyle(phaseColor)
            }

            TimelineView(
                .animation(minimumInterval: 1.0 / 60.0, paused: !stopwatch.isRunning)
            ) { _ in
                let elapsed = stopwatch.elapsedTime()
                Text(SprintStopwatch.formatTime(elapsed))
                    .font(.system(size: 54, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(stopwatchColor)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            if stopwatch.state == .finished,
               let distance = activeDistance,
               distance > 0,
               stopwatch.finalElapsed > 0 {
                let speedMPS = distance / stopwatch.finalElapsed
                HStack(spacing: 16) {
                    Label(
                        String(format: "%.2f м/с", speedMPS),
                        systemImage: "speedometer"
                    )
                    Label(
                        String(format: "%.1f км/год", speedMPS * 3.6),
                        systemImage: "bolt.fill"
                    )
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.blue)
            }

            stopwatchControls
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var stopwatchControls: some View {
        if audioStarter.isRunning {
            Button(role: .destructive) {
                audioStarter.cancel()
            } label: {
                Label("Скасувати аудіо-старт", systemImage: "xmark.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        } else {
            switch stopwatch.state {
            case .idle:
                HStack(spacing: 12) {
                    Button {
                        handleStartPressed()
                    } label: {
                        Label(
                            isAudioStartEnabled ? "Аудіо-старт" : "Старт",
                            systemImage: isAudioStartEnabled ? "speaker.wave.2.fill" : "play.fill"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isAudioStartEnabled ? .orange : .green)

                    Button {
                        showManualEntry = true
                    } label: {
                        Label("Вручну", systemImage: "square.and.pencil")
                            .font(.subheadline.weight(.semibold))
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                }

            case .running:
                HStack(spacing: 12) {
                    Button {
                        stopwatch.recordSplit()
                    } label: {
                        Label("Спліт", systemImage: "flag.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)

                    Button {
                        stopwatch.stop()
                    } label: {
                        Label("Стоп", systemImage: "stop.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }

            case .finished:
                VStack(spacing: 10) {
                    if !stopwatch.splits.isEmpty {
                        TextField(
                            "Відмітки сплітів у м через пробіл, напр. 10 20 (опц.)",
                            text: $splitDistancesInput
                        )
                        .textFieldStyle(.roundedBorder)
                    }

                    TextField("Нотатка до забігу (необов'язково)", text: $runNotes)
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 12) {
                        Button {
                            stopwatch.reset()
                            runNotes = ""
                            splitDistancesInput = ""
                        } label: {
                            Label("Скинути", systemImage: "arrow.counterclockwise")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            if saveSprintRun(elapsed: stopwatch.finalElapsed, splits: stopwatch.splits) {
                                stopwatch.reset()
                            }
                        } label: {
                            Label("Зберегти забіг", systemImage: "checkmark.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                    }
                }
            }
        }
    }

    private var liveSplitsSection: some View {
        Section("Спліти поточного забігу") {
            if finishedRunSegments.count > 1 {
                let peak = SprintAnalytics.peakSegment(in: finishedRunSegments)
                ForEach(finishedRunSegments) { segment in
                    HStack {
                        Text(segment.rangeTitle)
                            .fontWeight(.medium)
                        if peak?.index == segment.index {
                            Text("Пік")
                                .font(.caption2.bold())
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.orange.opacity(0.2), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                        Spacer()
                        Text("+\(SprintStopwatch.formatTime(segment.segmentTime)) с")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f м/с", segment.speedMPS))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                }
            } else {
                ForEach(Array(stopwatch.splits.enumerated()), id: \.offset) { index, split in
                    let previous = index == 0 ? 0 : stopwatch.splits[index - 1]
                    let delta = max(0, split - previous)
                    HStack {
                        Text("Спліт \(index + 1)")
                            .fontWeight(.medium)
                        Spacer()
                        Text("+\(SprintStopwatch.formatTime(delta)) с")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text("\(SprintStopwatch.formatTime(split)) с")
                            .font(.body.monospacedDigit().weight(.semibold))
                    }
                }
            }
        }
    }

    // MARK: - Історія забігів

    private var historySection: some View {
        Section {
            if sprints.isEmpty {
                ContentUnavailableView(
                    "Немає записаних забігів",
                    systemImage: "figure.run",
                    description: Text("Запустіть секундомір, проаналізуйте відео або додайте результат вручну.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                if uniqueDistances.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            filterChip(title: "Усі", distance: nil)
                            ForEach(uniqueDistances, id: \.self) { distance in
                                filterChip(
                                    title: "\(Self.formatDistance(distance)) м",
                                    distance: distance
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                ForEach(filteredSprints) { sprint in
                    Button {
                        sprintToEdit = sprint
                    } label: {
                        sprintRow(sprint)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete(perform: deleteSprints)
            }
        } header: {
            Text("Історія забігів")
        }
    }

    private func filterChip(title: String, distance: Double?) -> some View {
        let isSelected = selectedDistanceFilter == distance
        return Button {
            selectedDistanceFilter = distance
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

    private func sprintRow(_ sprint: SprintRecord) -> some View {
        let isPR = bestRecordIDByDistance[sprint.distance] == sprint.id
        let segments = SprintAnalytics.buildSegments(for: sprint)
        let peak = segments.count > 1 ? SprintAnalytics.peakSegment(in: segments) : nil

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text("\(Self.formatDistance(sprint.distance)) м")
                    .font(.headline)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.blue)

                if isPR {
                    Label("PR", systemImage: "trophy.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.18), in: Capsule())
                        .foregroundStyle(.orange)
                }

                Spacer()

                Text("\(SprintStopwatch.formatTime(sprint.time)) с")
                    .font(.title3.bold().monospacedDigit())
            }

            HStack {
                Text(
                    String(
                        format: "%.2f м/с • %.1f км/год",
                        sprint.averageSpeedMPS,
                        sprint.averageSpeedKMH
                    )
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)

                Spacer()

                Text(sprint.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(sprint.startType.rawValue)
                Text("•")
                Text(sprint.surface.rawValue)
                if let peak {
                    Text("•")
                    Text(String(format: "Пік: %.2f м/с (%@)", peak.speedMPS, peak.rangeTitle))
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !sprint.splits.isEmpty {
                let splitsText = sprint.splits
                    .map { SprintStopwatch.formatTime($0) }
                    .joined(separator: " • ")
                Text("Спліти: \(splitsText)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.indigo)
            }

            if let notes = sprint.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Допоміжні методи

    private var phaseColor: Color {
        switch audioStarter.phase {
        case .idle: .secondary
        case .onYourMarks: .blue
        case .set: .orange
        case .waitingForSignal: .red
        }
    }

    private var stopwatchColor: Color {
        switch stopwatch.state {
        case .idle: .primary
        case .running: .green
        case .finished: .blue
        }
    }

    private func handleStartPressed() {
        guard let distance = activeDistance, distance > 0 else {
            alertMessage = "Вкажіть коректну дистанцію більше 0 м перед стартом."
            showAlert = true
            return
        }

        if isAudioStartEnabled {
            audioStarter.startSequence {
                stopwatch.start()
            }
        } else {
            stopwatch.start()
        }
    }

    @discardableResult
    private func saveSprintRun(elapsed: Double, splits: [Double]) -> Bool {
        guard let distance = activeDistance, distance > 0 else {
            alertMessage = "Вкажіть коректну дистанцію більше 0 м."
            showAlert = true
            return false
        }
        guard elapsed > 0 else {
            alertMessage = "Час забігу має бути більше 0 с."
            showAlert = true
            return false
        }

        let trimmedSplitMarks = splitDistancesInput.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedSplitMarks: [Double]? = nil
        if !trimmedSplitMarks.isEmpty && !splits.isEmpty {
            guard let marks = SprintAnalytics.parseSplitDistanceMarks(
                trimmedSplitMarks,
                expectedCount: splits.count,
                totalDistance: distance
            ) else {
                alertMessage = "Вкажіть \(splits.count) зростаючі відмітки дистанції (менші за \(Self.formatDistance(distance)) м) або залиште поле порожнім для рівного поділу."
                showAlert = true
                return false
            }
            parsedSplitMarks = marks
        }

        let cleanNotes = runNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SprintRecord(
            distance: distance,
            time: elapsed,
            splits: splits,
            splitDistances: parsedSplitMarks,
            startType: startType,
            surface: surface,
            notes: cleanNotes.isEmpty ? nil : cleanNotes
        )

        modelContext.insert(record)
        try? modelContext.save()

        runNotes = ""
        splitDistancesInput = ""
        return true
    }

    private func deleteSprints(offsets: IndexSet) {
        let itemsToDelete = offsets.map { filteredSprints[$0] }
        for item in itemsToDelete {
            modelContext.delete(item)
        }
        try? modelContext.save()

        if let filter = selectedDistanceFilter,
           !sprints.contains(where: { sprint in
               sprint.distance == filter && !itemsToDelete.contains(where: { $0.id == sprint.id })
           }) {
            selectedDistanceFilter = nil
        }
    }

    private static func formatDistance(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}

#Preview {
    SprintView()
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
