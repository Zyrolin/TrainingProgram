import SwiftData
import SwiftUI

struct ManualSprintView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var selectedPreset: Double?
    @State private var customDistanceInput: String
    @State private var timeInput: String = ""
    @State private var date: Date = Date()
    @State private var startType: SprintStartType
    @State private var surface: SprintSurface
    @State private var splits: [Double] = []
    @State private var newSplitInput: String = ""
    @State private var notes: String = ""

    @State private var showError = false
    @State private var errorMessage = ""

    init(
        initialDistance: Double? = 30,
        initialStartType: SprintStartType = .standing,
        initialSurface: SprintSurface = .track
    ) {
        if let initialDistance, SprintRecord.presetDistances.contains(initialDistance) {
            _selectedPreset = State(initialValue: initialDistance)
            _customDistanceInput = State(initialValue: "")
        } else if let initialDistance {
            _selectedPreset = State(initialValue: nil)
            let formatted = initialDistance.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(initialDistance))
                : String(format: "%.1f", initialDistance)
            _customDistanceInput = State(initialValue: formatted)
        } else {
            _selectedPreset = State(initialValue: 30)
            _customDistanceInput = State(initialValue: "")
        }
        _startType = State(initialValue: initialStartType)
        _surface = State(initialValue: initialSurface)
    }

    private var activeDistance: Double? {
        selectedPreset ?? SprintStopwatch.parseDecimal(customDistanceInput)
    }

    private var parsedTime: Double? {
        SprintStopwatch.parseDecimal(timeInput)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Дистанція") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(SprintRecord.presetDistances, id: \.self) { preset in
                                Button {
                                    selectedPreset = preset
                                } label: {
                                    Text("\(Int(preset)) м")
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            selectedPreset == preset
                                                ? Color.accentColor
                                                : Color(.secondarySystemFill),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(selectedPreset == preset ? .white : .primary)
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                selectedPreset = nil
                            } label: {
                                Text("Своя")
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        selectedPreset == nil
                                            ? Color.accentColor
                                            : Color(.secondarySystemFill),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(selectedPreset == nil ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 2)
                    }

                    if selectedPreset == nil {
                        HStack {
                            Text("Власна дистанція (м)")
                            Spacer()
                            TextField("45", text: $customDistanceInput)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
                    }
                }

                Section("Результат") {
                    HStack {
                        Text("Час (с)")
                        Spacer()
                        TextField("4.15", text: $timeInput)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }

                    if let distance = activeDistance, let time = parsedTime, distance > 0, time > 0 {
                        let mps = distance / time
                        HStack {
                            Text("Середня швидкість")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(mps, specifier: "%.2f") м/с • \(mps * 3.6, specifier: "%.1f") км/год")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.blue)
                        }
                    }

                    DatePicker("Дата", selection: $date, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Умови") {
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

                Section("Спліти (необов'язково)") {
                    ForEach(Array(splits.enumerated()), id: \.offset) { index, split in
                        HStack {
                            Text("Спліт \(index + 1)")
                            Spacer()
                            Text("\(SprintStopwatch.formatTime(split)) с")
                                .monospacedDigit()
                        }
                    }
                    .onDelete { offsets in
                        splits.remove(atOffsets: offsets)
                    }

                    HStack {
                        TextField("Наприклад, 1.85", text: $newSplitInput)
                            .keyboardType(.decimalPad)
                        Button("Додати") {
                            addSplit()
                        }
                        .disabled(SprintStopwatch.parseDecimal(newSplitInput) == nil)
                    }
                }

                Section("Нотатки") {
                    TextField("Коментар до забігу...", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("Ручний ввід забігу")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        saveRecord()
                    }
                }
            }
            .alert("Помилка", isPresented: $showError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func addSplit() {
        guard let split = SprintStopwatch.parseDecimal(newSplitInput), split > 0 else {
            errorMessage = "Введіть коректний час спліту більше 0."
            showError = true
            return
        }
        splits.append(split)
        splits.sort()
        newSplitInput = ""
    }

    private func saveRecord() {
        guard let distance = activeDistance, distance > 0 else {
            errorMessage = "Оберіть або введіть коректну дистанцію (більше 0 м)."
            showError = true
            return
        }
        guard let time = parsedTime, time > 0 else {
            errorMessage = "Введіть коректний час забігу (більше 0 с)."
            showError = true
            return
        }

        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SprintRecord(
            date: date,
            distance: distance,
            time: time,
            splits: splits.sorted(),
            startType: startType,
            surface: surface,
            notes: cleanNotes.isEmpty ? nil : cleanNotes
        )

        modelContext.insert(record)
        try? modelContext.save()
        dismiss()
    }
}
