import Foundation
import SwiftData
import SwiftUI

struct AddJumpRecordView: View {
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [AthleteProfile]

    @State private var measurementMode: JumpMeasurementMode = .manual
    @State private var selectedJumpID: String = JumpRegistry.defaultJump.id

    @State private var heightInput: String = ""
    @State private var flightTimeInput: String = ""
    @State private var contactTimeInput: String = ""
    @State private var notesInput: String = ""

    @State private var flightStopwatch = SprintStopwatch()
    @State private var videoAnalyzer = JumpVideoAnalyzer()

    @State private var lastSavedJump: JumpRecord?
    @State private var showError = false
    @State private var errorMessage = ""

    private var availableJumps: [any JumpProtocol] {
        JumpRegistry.allJumps
    }

    private var selectedJump: any JumpProtocol {
        JumpRegistry.jump(forID: selectedJumpID)
    }

    private var bodyWeightKg: Double? {
        profiles.first?.bodyWeightKg
    }

    private var parsedFlightTimeInput: Double? {
        guard let value = SprintStopwatch.parseDecimal(flightTimeInput), value > 0 else {
            return nil
        }
        return value
    }

    private var parsedContactTimeInput: Double? {
        guard let value = SprintStopwatch.parseDecimal(contactTimeInput), value > 0 else {
            return nil
        }
        return value
    }

    private var previewFlightHeightCm: Double? {
        guard let flight = parsedFlightTimeInput else { return nil }
        return JumpRecord.heightFromFlightTime(flight)
    }

    var body: some View {
        NavigationStack {
            List {
                measurementSection
                if let saved = lastSavedJump {
                    lastSavedSection(saved)
                }
            }
            .navigationTitle("Стрибки")
            .profileToolbar()
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: measurementMode) { _, _ in
                if flightStopwatch.isRunning {
                    flightStopwatch.reset()
                }
            }
            .onChange(of: selectedJumpID) { _, newJumpID in
                let jump = JumpRegistry.jump(forID: newJumpID)
                if !(jump is any GroundContactJump) {
                    contactTimeInput = ""
                }
                if !jump.supportedMeasurementModes.contains(measurementMode),
                   let fallbackMode = jump.supportedMeasurementModes.first {
                    measurementMode = fallbackMode
                }
            }
            .alert("Помилка", isPresented: $showError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private var measurementSection: some View {
        Section("Новий замір") {
            let currentJump = selectedJump

            Picker("Режим", selection: $measurementMode) {
                ForEach(currentJump.supportedMeasurementModes) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Picker("Тип стрибка", selection: $selectedJumpID) {
                ForEach(availableJumps, id: \.id) { jump in
                    Text(jump.title).tag(jump.id)
                }
            }

            // Поле часу контакту показується лише для стрибків, які реалізують GroundContactJump
            if let groundJump = currentJump as? any GroundContactJump {
                TextField(groundJump.contactTimePlaceholder, text: $contactTimeInput)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
            }

            switch measurementMode {
            case .manual:
                manualModeContent(for: currentJump)
            case .flightTime:
                flightTimeModeContent(for: currentJump)
            case .video:
                JumpVideoMeasurementSection(
                    analyzer: videoAnalyzer,
                    selectedJump: currentJump,
                    contactTimeSeconds: parsedContactTimeInput,
                    bodyWeightKg: bodyWeightKg
                ) { heightCm, flightTime in
                    if saveJumpRecord(height: heightCm, flightTime: flightTime) {
                        videoAnalyzer.resetMarkers()
                    }
                }
            }

            TextField("Нотатка (необов'язково)", text: $notesInput)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func lastSavedSection(_ jumpRecord: JumpRecord) -> some View {
        let jump = jumpRecord.jumpDefinition
        return Section("Збережений замір") {
            HStack(alignment: .top) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(jump.title) — \(jump.formattedHeight(for: jumpRecord))")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                        HStack(spacing: 10) {
                            if let rsiJump = jump as? any RSIMeasurableJump,
                               let rsiValue = rsiJump.rsi(for: jumpRecord) {
                                Text(rsiJump.formattedRSI(rsiValue))
                                    .foregroundStyle(.indigo)
                            }
                            if let bodyWeightKg,
                               let watts = jump.peakPowerWatts(heightCm: jumpRecord.height, bodyWeightKg: bodyWeightKg) {
                                Text("\(Int(watts.rounded())) Вт")
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                Spacer()

                Button {
                    withAnimation {
                        lastSavedJump = nil
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Приховати збережений замір")
            }
        }
    }

    @ViewBuilder
    private func manualModeContent(for jump: any JumpProtocol) -> some View {
        TextField("Висота стрибка (см)", text: $heightInput)
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)

        if let height = SprintStopwatch.parseDecimal(heightInput), height > 0 {
            if let rsiJump = jump as? any RSIMeasurableJump {
                if let rsiValue = rsiJump.calculateRSI(heightCm: height, contactTime: parsedContactTimeInput) {
                    Text("Розрахований індекс: \(rsiJump.formattedRSI(rsiValue))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.indigo)
                } else {
                    Text("Вкажіть час контакту із землею вище, щоб додатково обчислити RSI.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let weight = bodyWeightKg,
               let watts = jump.peakPowerWatts(heightCm: height, bodyWeightKg: weight) {
                Text("Пікова потужність (Sayers): \(Int(watts.rounded())) Вт")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        Button {
            saveManualJumpRecord()
        } label: {
            Label("Додати запис", systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
    }

    @ViewBuilder
    private func flightTimeModeContent(for jump: any JumpProtocol) -> some View {
        HStack(spacing: 10) {
            if !flightStopwatch.isRunning {
                Button {
                    flightStopwatch.start()
                } label: {
                    Label("Відрив", systemImage: "arrow.up.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.green)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { _ in
                    Text("\(SprintStopwatch.formatPreciseSeconds(flightStopwatch.elapsedTime())) с")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.orange)
                }

                Button {
                    if let elapsed = flightStopwatch.stopAndReset(minimumInterval: 0.01) {
                        flightTimeInput = SprintStopwatch.formatPreciseSeconds(elapsed)
                    }
                } label: {
                    Label("Приземлення", systemImage: "arrow.down.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }

        TextField("Час польоту, с", text: $flightTimeInput)
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)

        if let flight = parsedFlightTimeInput, let heightCm = previewFlightHeightCm {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "Розрахована висота: %.1f см", heightCm))
                        .font(.subheadline.weight(.semibold))
                    Text("h = (9.81 × \(flight, specifier: "%.3f")²) / 8")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if let rsiJump = jump as? any RSIMeasurableJump {
                        if let rsiValue = rsiJump.calculateRSI(heightCm: heightCm, contactTime: parsedContactTimeInput) {
                            Text("Розрахований індекс: \(rsiJump.formattedRSI(rsiValue))")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.indigo)
                        } else {
                            Text("Додайте час контакту вище для розрахунку RSI")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                if let weight = bodyWeightKg,
                   let watts = jump.peakPowerWatts(heightCm: heightCm, bodyWeightKg: weight) {
                    Text("\(Int(watts.rounded())) Вт")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }

        Button {
            saveFlightTimeJumpRecord()
        } label: {
            Label("Зберегти за часом польоту", systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(previewFlightHeightCm == nil || flightStopwatch.isRunning)
    }

    private func saveManualJumpRecord() {
        guard let height = SprintStopwatch.parseDecimal(heightInput), height > 0 else {
            errorMessage = "Введіть коректну висоту стрибка."
            showError = true
            return
        }
        if saveJumpRecord(height: height, flightTime: nil) {
            heightInput = ""
        }
    }

    private func saveFlightTimeJumpRecord() {
        guard let flight = parsedFlightTimeInput,
              let height = previewFlightHeightCm else {
            errorMessage = "Введіть коректний час польоту в секундах."
            showError = true
            return
        }
        if saveJumpRecord(height: height, flightTime: flight) {
            flightTimeInput = ""
        }
    }

    @discardableResult
    private func saveJumpRecord(height: Double, flightTime: Double?) -> Bool {
        AthleteProfile.dismissKeyboard()

        let jump = selectedJump
        let parsedContact: Double?

        if let groundJump = jump as? any GroundContactJump {
            let trimmedContact = contactTimeInput.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedContact.isEmpty {
                parsedContact = nil
            } else if let value = SprintStopwatch.parseDecimal(trimmedContact),
                      groundJump.isValidContactTime(value) {
                parsedContact = value
            } else {
                errorMessage = "Введіть коректний час контакту в секундах."
                showError = true
                return false
            }
        } else {
            parsedContact = nil
        }

        let trimmedNotes = notesInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let jumpRecord = JumpRecord(
            date: Date(),
            id: UUID(),
            height: height,
            jump: jump,
            flightTime: flightTime,
            contactTime: parsedContact,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes
        )

        modelContext.insert(jumpRecord)
        try? modelContext.save()

        withAnimation {
            lastSavedJump = jumpRecord
        }

        contactTimeInput = ""
        notesInput = ""
        return true
    }
}

#Preview {
    AddJumpRecordView()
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
