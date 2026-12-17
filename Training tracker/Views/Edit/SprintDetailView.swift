import Charts
import Foundation
import SwiftData
import SwiftUI

struct SprintDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SprintRecord.date, order: .reverse) private var allSprints: [SprintRecord]

    @Bindable var sprintRecord: SprintRecord
    let isPersonalRecord: Bool

    @State private var distanceInput: String
    @State private var timeInput: String
    @State private var date: Date
    @State private var startType: SprintStartType
    @State private var surface: SprintSurface
    @State private var draftSplits: [SprintDraftSplit]
    @State private var notes: String

    @State private var newSplitTimeInput: String = ""
    @State private var newSplitDistanceInput: String = ""
    @State private var comparisonSprintID: UUID?

    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showDeleteConfirmation = false

    init(sprintRecord: SprintRecord, isPersonalRecord: Bool = false) {
        self.sprintRecord = sprintRecord
        self.isPersonalRecord = isPersonalRecord
        _distanceInput = State(initialValue: Self.formatDistance(sprintRecord.distance))
        _timeInput = State(initialValue: String(format: "%.2f", sprintRecord.time))
        _date = State(initialValue: sprintRecord.date)
        _startType = State(initialValue: sprintRecord.startType)
        _surface = State(initialValue: sprintRecord.surface)
        _draftSplits = State(
            initialValue: SprintDraftSplit.from(
                splits: sprintRecord.splits,
                splitDistances: sprintRecord.splitDistances
            )
        )
        _notes = State(initialValue: sprintRecord.notes ?? "")
    }

    private var parsedDistance: Double? {
        SprintStopwatch.parseDecimal(distanceInput)
    }

    private var parsedTime: Double? {
        SprintStopwatch.parseDecimal(timeInput)
    }

    private var previewSpeedMPS: Double? {
        guard let d = parsedDistance, let t = parsedTime, d > 0, t > 0 else { return nil }
        return d / t
    }

    private var extractedSplitArrays: (splits: [Double], splitDistances: [Double]?) {
        SprintDraftSplit.extractArrays(from: draftSplits)
    }

    private var currentSegments: [SprintSplitSegment] {
        guard let d = parsedDistance, let t = parsedTime, d > 0, t > 0 else { return [] }
        let extracted = extractedSplitArrays
        return SprintAnalytics.buildSegments(
            totalDistance: d,
            totalTime: t,
            splits: extracted.splits,
            splitDistances: extracted.splitDistances
        )
    }

    private var peakSegment: SprintSplitSegment? {
        SprintAnalytics.peakSegment(in: currentSegments)
    }

    private var comparableSprints: [SprintRecord] {
        guard let d = parsedDistance, d > 0 else { return [] }
        return allSprints.filter {
            $0.id != sprintRecord.id && $0.time > 0 && abs($0.distance - d) < 0.05
        }
    }

    private var fastestComparableSprint: SprintRecord? {
        comparableSprints.min { $0.time < $1.time }
    }

    private var activeComparisonID: UUID? {
        if let comparisonSprintID,
           comparableSprints.contains(where: { $0.id == comparisonSprintID }) {
            return comparisonSprintID
        }
        return fastestComparableSprint?.id
    }

    private var selectedComparisonSprint: SprintRecord? {
        guard let id = activeComparisonID else { return nil }
        return comparableSprints.first { $0.id == id }
    }

    private var comparisonResult: SprintComparisonResult? {
        guard let d = parsedDistance,
              let t = parsedTime,
              d > 0,
              t > 0,
              let reference = selectedComparisonSprint else {
            return nil
        }
        let extracted = extractedSplitArrays
        let previewRecord = SprintRecord(
            id: sprintRecord.id,
            date: date,
            distance: d,
            time: t,
            splits: extracted.splits,
            splitDistances: extracted.splitDistances,
            startType: startType,
            surface: surface
        )
        return SprintAnalytics.compare(primary: previewRecord, against: reference)
    }

    private var referenceOverlaySegments: [SprintSplitSegment] {
        guard let reference = selectedComparisonSprint else { return [] }
        let segments = SprintAnalytics.buildSegments(for: reference)
        return segments.count > 1 ? segments : []
    }

    private var velocityChartPoints: [SprintVelocityChartPoint] {
        guard currentSegments.count > 1 else { return [] }
        var points = SprintAnalytics.velocityProfilePoints(
            for: currentSegments,
            series: "Цей забіг"
        )
        if !referenceOverlaySegments.isEmpty {
            points.append(
                contentsOf: SprintAnalytics.velocityProfilePoints(
                    for: referenceOverlaySegments,
                    series: "Еталон"
                )
            )
        }
        return points
    }

    var body: some View {
        NavigationStack {
            Form {
                summarySection

                if currentSegments.count > 1 {
                    segmentsAnalysisSection
                    velocityProfileSection
                }

                if !comparableSprints.isEmpty {
                    comparisonSection
                }

                parametersSection
                splitsEditorSection
                notesSection
                deleteSection
            }
            .navigationTitle("Деталі забігу")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        saveChanges()
                    }
                }
            }
            .onAppear {
                syncComparisonSelection()
            }
            .onChange(of: distanceInput) { _, _ in
                syncComparisonSelection()
            }
            .alert("Помилка", isPresented: $showError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .confirmationDialog(
                "Видалити цей забіг?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Видалити", role: .destructive) {
                    modelContext.delete(sprintRecord)
                    try? modelContext.save()
                    dismiss()
                }
                Button("Скасувати", role: .cancel) {}
            }
        }
    }

    private var summarySection: some View {
        Section("Підсумок") {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Час")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Text(parsedTime.map { "\(SprintStopwatch.formatTime($0)) с" } ?? "—")
                            .font(.title2.bold().monospacedDigit())
                        if isPersonalRecord {
                            Label("PR", systemImage: "trophy.fill")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.orange.opacity(0.18), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("Середня швидкість")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let mps = previewSpeedMPS {
                        Text("\(mps, specifier: "%.2f") м/с • \(mps * 3.6, specifier: "%.1f") км/год")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.blue)
                    } else {
                        Text("—")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var segmentsAnalysisSection: some View {
        Section("Аналіз відрізків") {
            if let peak = peakSegment {
                HStack {
                    Label("Пікова швидкість (\(peak.rangeTitle))", systemImage: "bolt.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                    Spacer()
                    Text(String(format: "%.2f м/с • %.1f км/год", peak.speedMPS, peak.speedKMH))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.orange)
                }
            }

            ForEach(currentSegments) { segment in
                let isPeak = peakSegment?.index == segment.index
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(segment.rangeTitle)
                            .font(.subheadline.weight(.semibold))

                        if isPeak {
                            Text("Пік")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2), in: Capsule())
                                .foregroundStyle(.orange)
                        }

                        Spacer()

                        Text(String(format: "%.2f м/с • %.1f км/год", segment.speedMPS, segment.speedKMH))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.blue)
                    }

                    HStack {
                        Text("Відрізок: +\(SprintStopwatch.formatTime(segment.segmentTime)) с")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Накопичено: \(SprintStopwatch.formatTime(segment.cumulativeTime)) с")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var velocityProfileSection: some View {
        Section("Профіль швидкості") {
            let hasOverlay = !referenceOverlaySegments.isEmpty
            Chart(velocityChartPoints) { point in
                LineMark(
                    x: .value("Дистанція (м)", point.distanceMark),
                    y: .value("Швидкість (м/с)", point.speedMPS)
                )
                .foregroundStyle(by: .value("Забіг", point.series))
                .interpolationMethod(.catmullRom)

                PointMark(
                    x: .value("Дистанція (м)", point.distanceMark),
                    y: .value("Швидкість (м/с)", point.speedMPS)
                )
                .foregroundStyle(by: .value("Забіг", point.series))
            }
            .chartForegroundStyleScale([
                "Цей забіг": Color.blue,
                "Еталон": Color.orange
            ])
            .chartLegend(hasOverlay ? .visible : .hidden)
            .chartXAxisLabel("Дистанція (м)")
            .chartYAxisLabel("м/с")
            .frame(height: 200)
            .padding(.vertical, 6)
        }
    }

    private var comparisonSection: some View {
        Section("Порівняння забігів") {
            let selectionBinding = Binding<UUID>(
                get: { activeComparisonID ?? sprintRecord.id },
                set: { comparisonSprintID = $0 }
            )

            Picker("Еталон", selection: selectionBinding) {
                ForEach(comparableSprints) { candidate in
                    let prPrefix = candidate.id == fastestComparableSprint?.id ? "★ PR • " : ""
                    let dateLabel = candidate.date.formatted(date: .numeric, time: .omitted)
                    Text("\(prPrefix)\(SprintStopwatch.formatTime(candidate.time)) с (\(dateLabel))")
                        .tag(candidate.id)
                }
            }

            if let result = comparisonResult {
                let deltaColor = timeDeltaColor(result.timeDelta)

                HStack {
                    Text("Різниця часу")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(
                        String(
                            format: "%+.2f с (%+.1f%%)",
                            result.timeDelta,
                            result.percentTimeDelta
                        )
                    )
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(deltaColor)
                }

                HStack {
                    Text("Різниця сер. швидкості")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%+.2f м/с", result.speedDeltaMPS))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(deltaColor)
                }

                if !result.segmentDeltas.isEmpty {
                    ForEach(result.segmentDeltas) { segDelta in
                        let segColor = timeDeltaColor(segDelta.timeDelta)
                        HStack {
                            Text(segDelta.rangeTitle)
                                .font(.caption.weight(.medium))
                            Spacer()
                            Text(String(format: "%+.2f с", segDelta.timeDelta))
                                .font(.caption.bold().monospacedDigit())
                                .foregroundStyle(segColor)
                            Text(String(format: "(%+.2f м/с)", segDelta.speedDeltaMPS))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var parametersSection: some View {
        Section("Параметри забігу") {
            HStack {
                Text("Дистанція (м)")
                Spacer()
                TextField("30", text: $distanceInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120)
            }

            HStack {
                Text("Час (с)")
                Spacer()
                TextField("4.20", text: $timeInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120)
            }

            DatePicker("Дата", selection: $date, displayedComponents: [.date, .hourAndMinute])

            Picker("Тип старту", selection: $startType) {
                ForEach(SprintStartType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }

            Picker("Покриття", selection: $surface) {
                ForEach(SprintSurface.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
        }
    }

    private var splitsEditorSection: some View {
        Section {
            if draftSplits.isEmpty {
                Text("Сплітів немає")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(draftSplits.enumerated()), id: \.element.id) { index, split in
                    let previous = index == 0 ? 0 : draftSplits[index - 1].cumulativeTime
                    let delta = max(0, split.cumulativeTime - previous)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Спліт \(index + 1)")
                                .fontWeight(.medium)
                            if let mark = split.distanceMark {
                                Text("\(SprintSplitSegment.formatMeters(mark)) м")
                                    .font(.caption2)
                                    .foregroundStyle(.blue)
                            } else {
                                Text("Рівний поділ (авто)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer()

                        Text("+\(SprintStopwatch.formatTime(delta)) с")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text("\(SprintStopwatch.formatTime(split.cumulativeTime)) с")
                            .font(.body.monospacedDigit().weight(.semibold))
                    }
                }
                .onDelete { offsets in
                    draftSplits.remove(atOffsets: offsets)
                }
            }

            HStack(spacing: 8) {
                TextField("Час (с)", text: $newSplitTimeInput)
                    .keyboardType(.decimalPad)

                Divider()

                TextField("Відмітка, м (опц.)", text: $newSplitDistanceInput)
                    .keyboardType(.decimalPad)

                Button("Додати") {
                    addSplit()
                }
                .disabled(SprintStopwatch.parseDecimal(newSplitTimeInput) == nil)
            }
        } header: {
            Text("Спліти (відсічки часу)")
        } footer: {
            Text("Якщо відмітки метрів не вказані для всіх сплітів, дистанція автоматично ділиться на рівні відрізки.")
        }
    }

    private var notesSection: some View {
        Section("Нотатки") {
            TextField("Вітер, взуття, самопочуття...", text: $notes, axis: .vertical)
                .lineLimit(3...6)
        }
    }

    private var deleteSection: some View {
        Section {
            Button(role: .destructive) {
                showDeleteConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    Label("Видалити забіг", systemImage: "trash")
                    Spacer()
                }
            }
        }
    }

    private func syncComparisonSelection() {
        if let current = comparisonSprintID,
           comparableSprints.contains(where: { $0.id == current }) {
            return
        }
        comparisonSprintID = fastestComparableSprint?.id
    }

    private func timeDeltaColor(_ delta: Double) -> Color {
        if delta < -0.001 {
            return .green
        } else if delta > 0.001 {
            return .orange
        }
        return .secondary
    }

    private func addSplit() {
        guard let timeValue = SprintStopwatch.parseDecimal(newSplitTimeInput), timeValue > 0 else {
            errorMessage = "Введіть коректний час спліту більше 0 с."
            showError = true
            return
        }

        if let totalTime = parsedTime, totalTime > 0, timeValue >= totalTime {
            errorMessage = "Час спліту має бути меншим за загальний час забігу."
            showError = true
            return
        }

        let trimmedDistance = newSplitDistanceInput.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedMark: Double? = nil
        if !trimmedDistance.isEmpty {
            guard let mark = SprintStopwatch.parseDecimal(trimmedDistance), mark > 0 else {
                errorMessage = "Введіть коректну відмітку дистанції спліту більше 0 м."
                showError = true
                return
            }
            if let totalDistance = parsedDistance, totalDistance > 0, mark >= totalDistance {
                errorMessage = "Відмітка спліту має бути меншою за загальну дистанцію."
                showError = true
                return
            }
            parsedMark = mark
        }

        draftSplits.append(SprintDraftSplit(cumulativeTime: timeValue, distanceMark: parsedMark))
        draftSplits.sort { $0.cumulativeTime < $1.cumulativeTime }
        newSplitTimeInput = ""
        newSplitDistanceInput = ""
    }

    private func saveChanges() {
        guard let distance = parsedDistance, distance > 0 else {
            errorMessage = "Введіть коректну дистанцію більше 0 м."
            showError = true
            return
        }
        guard let time = parsedTime, time > 0 else {
            errorMessage = "Введіть коректний час забігу більше 0 с."
            showError = true
            return
        }

        let extracted = extractedSplitArrays
        if extracted.splits.contains(where: { $0 >= time }) {
            errorMessage = "Усі спліти мають бути меншими за загальний час забігу."
            showError = true
            return
        }

        if let marks = extracted.splitDistances,
           !SprintAnalytics.areValidIncreasingMarks(marks, totalDistance: distance) {
            errorMessage = "Відмітки дистанції сплітів мають зростати та бути меншими за загальну дистанцію."
            showError = true
            return
        }

        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        sprintRecord.distance = distance
        sprintRecord.time = time
        sprintRecord.date = date
        sprintRecord.startType = startType
        sprintRecord.surface = surface
        sprintRecord.splits = extracted.splits
        sprintRecord.splitDistances = extracted.splitDistances
        sprintRecord.notes = cleanNotes.isEmpty ? nil : cleanNotes

        try? modelContext.save()
        dismiss()
    }

    private static func formatDistance(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}
