import Foundation
import SwiftData
import SwiftUI

struct AddJumpRecordView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \JumpRecord.date, order: .reverse) var jumpRecords: [JumpRecord]
    @Query private var profiles: [AthleteProfile]

    @State private var measurementMode: JumpMeasurementMode = .manual
    @State private var jumpTypeInput: JumpType = .contermovementJump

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

    private var currentProfile: AthleteProfile? {
        profiles.first
    }

    private var bodyWeightKg: Double? {
        currentProfile?.bodyWeightKg
    }

    private var personalRecordsByType: [JumpType: JumpRecord] {
        JumpAnalytics.personalRecordsByType(from: jumpRecords)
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
                ForEach(JumpType.allCases) { type in
                    let pr = personalRecordsByType[type]
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(type.shortName)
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
                            Text(String(format: "%.1f см", pr.height))
                                .font(.headline.monospacedDigit())
                            if let bodyWeightKg, let watts = pr.peakPowerWatts(bodyWeightKg: bodyWeightKg) {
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
            Picker("Режим", selection: $measurementMode) {
                ForEach(JumpMeasurementMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Picker("Тип стрибка", selection: $jumpTypeInput) {
                ForEach(JumpType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }

            switch measurementMode {
            case .manual:
                manualModeContent
            case .flightTime:
                flightTimeModeContent
            case .video:
                JumpVideoMeasurementSection(
                    analyzer: videoAnalyzer,
                    bodyWeightKg: bodyWeightKg
                ) { heightCm, flightTime in
                    saveJumpRecord(height: heightCm, flightTime: flightTime)
                    videoAnalyzer.resetMarkers()
                }
            }

            if jumpTypeInput == .dropJump || !contactTimeInput.isEmpty {
                TextField("Час контакту (с, необов'язково)", text: $contactTimeInput)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
            }

            TextField("Нотатка (необов'язково)", text: $notesInput)
                .textFieldStyle(.roundedBorder)
        }
    }

    @ViewBuilder
    private var manualModeContent: some View {
        TextField("Висота (см)", text: $heightInput)
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)

        if let height = SprintStopwatch.parseDecimal(heightInput),
           height > 0,
           let weight = bodyWeightKg,
           let watts = JumpRecord.peakPowerWatts(heightCm: height, type: jumpTypeInput, bodyWeightKg: weight) {
            Text("Пікова потужність (Sayers): \(Int(watts.rounded())) Вт")
                .font(.caption)
                .foregroundStyle(.secondary)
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
    private var flightTimeModeContent: some View {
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "Розрахована висота: %.1f см", heightCm))
                        .font(.subheadline.weight(.semibold))
                    Text("h = (9.81 × \(flight, specifier: "%.3f")²) / 8")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let weight = bodyWeightKg,
                   let watts = JumpRecord.peakPowerWatts(heightCm: heightCm, type: jumpTypeInput, bodyWeightKg: weight) {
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
                    let isPR = personalRecordsByType[jumpRecord.type]?.persistentModelID == jumpRecord.persistentModelID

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
                            Text(jumpRecord.type.rawValue)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(String(format: "%.1f см", jumpRecord.height))
                                .font(.headline.monospacedDigit())
                        }

                        HStack(spacing: 12) {
                            if let flight = jumpRecord.flightTime {
                                Text(String(format: "Політ: %.3f с", flight))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if let rsi = jumpRecord.rsi {
                                Text(String(format: "RSI: %.2f", rsi))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if let bodyWeightKg, let watts = jumpRecord.peakPowerWatts(bodyWeightKg: bodyWeightKg) {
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
        saveJumpRecord(height: height, flightTime: nil)
        heightInput = ""
    }

    private func saveFlightTimeJumpRecord() {
        guard let flight = parsedFlightTimeInput,
              let height = previewFlightHeightCm else {
            errorMessage = "Введіть коректний час польоту в секундах."
            showError = true
            return
        }
        saveJumpRecord(height: height, flightTime: flight)
        flightTimeInput = ""
    }

    private func saveJumpRecord(height: Double, flightTime: Double?) {
        let trimmedContact = contactTimeInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedContact: Double?
        if trimmedContact.isEmpty {
            parsedContact = nil
        } else if let value = SprintStopwatch.parseDecimal(trimmedContact), value > 0 {
            parsedContact = value
        } else {
            errorMessage = "Введіть коректний час контакту в секундах."
            showError = true
            return
        }

        let trimmedNotes = notesInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let jumpRecord = JumpRecord(
            date: Date(),
            id: UUID(),
            height: height,
            type: jumpTypeInput,
            flightTime: flightTime,
            contactTime: parsedContact,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes
        )

        modelContext.insert(jumpRecord)
        try? modelContext.save()

        contactTimeInput = ""
        notesInput = ""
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
