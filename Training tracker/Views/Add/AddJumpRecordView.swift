import Foundation
import SwiftData
import SwiftUI

struct AddJumpRecordView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \JumpRecord.date, order: .reverse) var jumpRecords: [JumpRecord]
    @Query private var profiles: [AthleteProfile]

    @State private var measurementMode: JumpMeasurementMode = .manual
    @State private var selectedJumpID: String = JumpRegistry.defaultJump.id

    @State private var heightInput: String = ""
    @State private var flightTimeInput: String = ""
    @State private var contactTimeInput: String = ""
    @State private var notesInput: String = ""

    @State private var quickTimerTakeoffTimestamp: CFAbsoluteTime?
    @State private var videoAnalyzer = JumpVideoAnalyzer()

    @State private var jumpRecordToEdit: JumpRecord?
    @State private var showWeightSheet = false
    @State private var weightInput: String = ""
    @State private var showWeightSheetError = false
    @FocusState private var isWeightSheetFieldFocused: Bool

    @State private var showError = false
    @State private var errorMessage = ""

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

    private var personalRecordsByJumpID: [String: JumpRecord] {
        JumpAnalytics.personalRecordsByJumpID(from: jumpRecords)
    }

    private var cnsReadiness: CNSReadinessSummary? {
        JumpAnalytics.cnsReadiness(from: jumpRecords)
    }

    private var eurSummary: EURSummary? {
        JumpAnalytics.eccentricUtilizationRatio(from: jumpRecords)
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
                analyticsSection
                measurementSection
                historySection
            }
            .navigationTitle("Стрибки")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        weightInput = bodyWeightKg.map { String(format: "%.1f", $0) } ?? ""
                        showWeightSheet = true
                    } label: {
                        if let weight = bodyWeightKg, weight > 0 {
                            Label("\(weight, specifier: "%.0f") кг", systemImage: "scalemass")
                        } else {
                            Label("Вага", systemImage: "scalemass")
                        }
                    }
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
            .sheet(item: $jumpRecordToEdit) { record in
                EditJumpRecordView(jumpRecord: record)
            }
            .sheet(isPresented: $showWeightSheet) {
                weightEditorSheet
            }
            .alert("Помилка", isPresented: $showError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private var analyticsSection: some View {
        Section("Аналітика та PR") {
            if let readiness = cnsReadiness {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: readiness.level.iconName)
                        .font(.title2)
                        .foregroundStyle(readiness.level.color)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Готовність ЦНС (CMJ)")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(String(format: "%+.1f%%", readiness.percentDeviation))
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundStyle(readiness.level.color)
                        }

                        Text(readiness.level.title)
                            .font(.headline)
                            .foregroundStyle(readiness.level.color)

                        Text(readiness.level.recommendation)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(
                            String(
                                format: "Останній: %.1f см • Середній (%d дн.): %.1f см",
                                readiness.latestCMJ,
                                readiness.windowDays,
                                readiness.baselineAverage
                            )
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundStyle(.secondary)
                    Text("Додайте щонайменше 2 заміри CMJ, щоб відстежувати готовність та втому ЦНС.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            if let eur = eurSummary {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label("Індекс пружності EUR (CMJ / SJ)", systemImage: "spring")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(String(format: "%.2f (%+.1f%%)", eur.ratio, eur.percentGain))
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(eur.level.color)
                    }

                    Text(eur.level.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(eur.level.color)

                    Text(eur.level.recommendation)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(String(format: "Кращий CMJ: %.1f см • Кращий SJ: %.1f см", eur.bestCMJ, eur.bestSJ))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(availableJumps, id: \.id) { jump in
                    let pr = personalRecordsByJumpID[jump.id]
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(jump.shortName)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if pr != nil {
                                Text("PR")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.yellow.opacity(0.25), in: Capsule())
                            }
                        }

                        if let pr {
                            // Перевірка за інтерфейсом: виводимо або RSI, або висоту стрибка
                            if let rsiJump = jump as? any RSIMeasurableJump {
                                Text(rsiJump.formattedPrimaryMetric(for: pr))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.indigo)
                            } else {
                                Text(jump.formattedPrimaryMetric(for: pr))
                                    .font(.headline.monospacedDigit())
                            }

                            if let bodyWeightKg,
                               let watts = jump.peakPowerWatts(heightCm: pr.height, bodyWeightKg: bodyWeightKg) {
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
                    .padding(10)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(.vertical, 4)

            if bodyWeightKg == nil {
                Button {
                    weightInput = ""
                    showWeightSheet = true
                } label: {
                    Label("Вказати вагу атлета для розрахунку потужності (Вт)", systemImage: "scalemass")
                        .font(.caption)
                }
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
                    Text("Вкажіть час контакту із землею вище для розрахунку RSI.")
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
            if quickTimerTakeoffTimestamp == nil {
                Button {
                    quickTimerTakeoffTimestamp = CFAbsoluteTimeGetCurrent()
                } label: {
                    Label("Відрив", systemImage: "arrow.up.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.green)
            } else {
                Button {
                    if let start = quickTimerTakeoffTimestamp {
                        let elapsed = max(0.01, CFAbsoluteTimeGetCurrent() - start)
                        flightTimeInput = String(format: "%.3f", elapsed)
                    }
                    quickTimerTakeoffTimestamp = nil
                } label: {
                    Label("Приземлення", systemImage: "arrow.down.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }

        TextField("Час польоту (с, напр. 0.54)", text: $flightTimeInput)
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)

        if let flight = parsedFlightTimeInput, let heightCm = previewFlightHeightCm {
            HStack {
                // Перевірка за інтерфейсом: виводимо або розрахований RSI, або висоту стрибка
                if let rsiJump = jump as? any RSIMeasurableJump {
                    VStack(alignment: .leading, spacing: 2) {
                        if let rsiValue = rsiJump.calculateRSI(heightCm: heightCm, contactTime: parsedContactTimeInput) {
                            Text("Розрахований індекс: \(rsiJump.formattedRSI(rsiValue))")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.indigo)
                        } else {
                            Text("Вкажіть час контакту вище для розрахунку RSI")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.orange)
                        }
                        Text("Політ: \(flight, specifier: "%.3f") с")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(format: "Розрахована висота: %.1f см", heightCm))
                            .font(.subheadline.weight(.semibold))
                        Text("h = (9.81 × \(flight, specifier: "%.3f")²) / 8")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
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
        .disabled(previewFlightHeightCm == nil)
    }

    private var historySection: some View {
        Section("Історія замірів") {
            if jumpRecords.isEmpty {
                ContentUnavailableView(
                    "Поки немає замірів",
                    systemImage: "figure.cross.training",
                    description: Text("Оберіть режим вище та збережіть перший стрибок.")
                )
                .frame(maxWidth: .infinity)
            } else {
                ForEach(jumpRecords) { jumpRecord in
                    let jump = jumpRecord.jumpDefinition
                    let isPR = personalRecordsByJumpID[jump.id]?.persistentModelID == jumpRecord.persistentModelID

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(jumpRecord.date, format: .dateTime.day().month().year())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            if isPR {
                                Text("PR")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.yellow.opacity(0.28), in: Capsule())
                            }
                        }

                        HStack {
                            Text(jump.title)
                                .font(.subheadline.weight(.medium))
                            Spacer()

                            // Перевірка за інтерфейсом: для стрибків із контактом виводимо RSI, для звичайних — висоту
                            if let rsiJump = jump as? any RSIMeasurableJump {
                                Text(rsiJump.formattedPrimaryMetric(for: jumpRecord))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.indigo)
                            } else {
                                Text(jump.formattedPrimaryMetric(for: jumpRecord))
                                    .font(.headline.monospacedDigit())
                            }
                        }

                        HStack(spacing: 12) {
                            if let flight = jumpRecord.flightTime {
                                Text(String(format: "Політ: %.3f с", flight))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if jump is any GroundContactJump, let contact = jumpRecord.contactTime {
                                Text(String(format: "Контакт: %.3f с", contact))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if let bodyWeightKg,
                               let watts = jump.peakPowerWatts(heightCm: jumpRecord.height, bodyWeightKg: bodyWeightKg) {
                                Text("\(Int(watts.rounded())) Вт")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let notes = jumpRecord.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        jumpRecordToEdit = jumpRecord
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            deleteJumpRecord(jumpRecord)
                        } label: {
                            Label("Видалити", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private var weightEditorSheet: some View {
        NavigationStack {
            Form {
                Section("Параметри атлета") {
                    HStack {
                        Text("Вага тіла (кг)")
                        Spacer()
                        TextField("Напр. 75.5", text: $weightInput)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                            .focused($isWeightSheetFieldFocused)
                    }

                    Text("Використовується для оцінки пікової потужності стрибка за формулою Sayers.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Вага атлета")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") {
                        isWeightSheetFieldFocused = false
                        showWeightSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        saveBodyWeight()
                    }
                }
            }
            .alert("Помилка", isPresented: $showWeightSheetError) {
                Button("Зрозуміло", role: .cancel) {}
            } message: {
                Text("Введіть коректну вагу в кілограмах.")
            }
        }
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
        let jump = selectedJump
        let parsedContact: Double?

        if let groundJump = jump as? any GroundContactJump {
            let trimmedContact = contactTimeInput.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedContact.isEmpty {
                if jump is any RSIMeasurableJump {
                    errorMessage = "Введіть час контакту із землею (більше 0 с) для розрахунку RSI."
                    showError = true
                    return false
                }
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

        contactTimeInput = ""
        notesInput = ""
        return true
    }

    private func saveBodyWeight() {
        isWeightSheetFieldFocused = false
        switch AthleteProfile.saveBodyWeight(
            from: weightInput,
            existingProfile: currentProfile,
            in: modelContext
        ) {
        case .saved:
            showWeightSheet = false
        case .invalidInput:
            Task { @MainActor in
                showWeightSheetError = true
            }
        }
    }

    private func deleteJumpRecord(_ jumpRecord: JumpRecord) {
        withAnimation {
            modelContext.delete(jumpRecord)
            try? modelContext.save()
        }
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
