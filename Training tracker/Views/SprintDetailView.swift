import SwiftData
import SwiftUI

struct SprintDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var sprintRecord: SprintRecord
    let isPersonalRecord: Bool

    @State private var distanceInput: String
    @State private var timeInput: String
    @State private var date: Date
    @State private var startType: SprintStartType
    @State private var surface: SprintSurface
    @State private var splits: [Double]
    @State private var notes: String

    @State private var newSplitInput: String = ""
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
        _splits = State(initialValue: sprintRecord.splits.sorted())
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

    var body: some View {
        NavigationStack {
            Form {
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

                Section("Спліти (відсічки часу)") {
                    if splits.isEmpty {
                        Text("Сплітів немає")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(splits.enumerated()), id: \.offset) { index, split in
                            let previous = index == 0 ? 0 : splits[index - 1]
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
                        .onDelete { offsets in
                            splits.remove(atOffsets: offsets)
                        }
                    }

                    HStack {
                        TextField("Додати спліт (с)", text: $newSplitInput)
                            .keyboardType(.decimalPad)
                        Button("Додати") {
                            addSplit()
                        }
                        .disabled(SprintStopwatch.parseDecimal(newSplitInput) == nil)
                    }
                }

                Section("Нотатки") {
                    TextField("Вітер, взуття, самопочуття...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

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

    private func addSplit() {
        guard let value = SprintStopwatch.parseDecimal(newSplitInput), value > 0 else {
            errorMessage = "Введіть коректний час спліту більше 0."
            showError = true
            return
        }
        splits.append(value)
        splits.sort()
        newSplitInput = ""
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

        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        sprintRecord.distance = distance
        sprintRecord.time = time
        sprintRecord.date = date
        sprintRecord.startType = startType
        sprintRecord.surface = surface
        sprintRecord.splits = splits.sorted()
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
