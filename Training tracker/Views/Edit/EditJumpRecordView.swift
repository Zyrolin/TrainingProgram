import Foundation
import SwiftData
import SwiftUI

struct EditJumpRecordView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [AthleteProfile]
    @Bindable var jumpRecord: JumpRecord

    @State private var selectedJumpID: String = JumpRegistry.defaultJump.id
    @State private var heightText: String = ""
    @State private var flightTimeText: String = ""
    @State private var contactTimeText: String = ""
    @State private var notesText: String = ""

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

    var body: some View {
        NavigationStack {
            Form {
                Section("Деталі стрибка") {
                    Picker("Тип стрибка", selection: $selectedJumpID) {
                        ForEach(availableJumps, id: \.id) { jump in
                            Text(jump.title).tag(jump.id)
                        }
                    }

                    HStack {
                        Text("Висота стрибка (см)")
                        Spacer()
                        TextField("0.0", text: $heightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }

                    DatePicker("Дата", selection: $jumpRecord.date, displayedComponents: [.date, .hourAndMinute])
                }

                Section(selectedJump is any GroundContactJump ? "Час польоту та контакту" : "Час польоту") {
                    HStack {
                        Text("Час польоту (с)")
                        Spacer()
                        TextField("Напр. 0.54", text: $flightTimeText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }

                    if let flight = SprintStopwatch.parseDecimal(flightTimeText), flight > 0 {
                        let computedHeight = JumpRecord.heightFromFlightTime(flight)
                        Button {
                            heightText = String(format: "%.1f", computedHeight)
                        } label: {
                            Label(
                                String(format: "Перерахувати висоту за польотом (%.1f см)", computedHeight),
                                systemImage: "function"
                            )
                        }
                    }

                    if selectedJump is any GroundContactJump {
                        HStack {
                            Text("Час контакту (с)")
                            Spacer()
                            TextField("Напр. 0.20", text: $contactTimeText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
                    }

                    // Перевірка за інтерфейсом: виводимо або RSI, або висоту стрибка
                    if let rsiJump = selectedJump as? any RSIMeasurableJump {
                        if let height = SprintStopwatch.parseDecimal(heightText),
                           let contact = SprintStopwatch.parseDecimal(contactTimeText),
                           let rsiValue = rsiJump.calculateRSI(heightCm: height, contactTime: contact) {
                            LabeledContent("Індекс реактивної сили (RSI)") {
                                Text(rsiJump.formattedRSI(rsiValue))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.indigo)
                            }
                        }
                    } else if let height = SprintStopwatch.parseDecimal(heightText), height > 0 {
                        LabeledContent("Результат стрибка") {
                            Text(String(format: "%.1f см", height))
                                .font(.headline.monospacedDigit())
                        }
                    }
                }

                if let weight = bodyWeightKg,
                   let height = SprintStopwatch.parseDecimal(heightText),
                   let watts = selectedJump.peakPowerWatts(heightCm: height, bodyWeightKg: weight) {
                    Section("Потужність (Sayers)") {
                        LabeledContent("Пікова потужність") {
                            Text("\(Int(watts.rounded())) Вт")
                                .font(.headline.monospacedDigit())
                        }
                    }
                }

                Section("Нотатки") {
                    TextField("Коментар до заміру", text: $notesText, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Редагувати запис")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                selectedJumpID = jumpRecord.jumpDefinition.id
                heightText = String(format: "%.1f", jumpRecord.height)
                if let flight = jumpRecord.flightTime {
                    flightTimeText = String(format: "%.3f", flight)
                }
                if let contact = jumpRecord.contactTime {
                    contactTimeText = String(format: "%.3f", contact)
                }
                notesText = jumpRecord.notes ?? ""
            }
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
        }
    }

    private func saveChanges() {
        guard let parsedHeight = SprintStopwatch.parseDecimal(heightText), parsedHeight > 0 else {
            errorMessage = "Введіть коректну висоту стрибка."
            showError = true
            return
        }

        let trimmedFlight = flightTimeText.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedFlight: Double?
        if trimmedFlight.isEmpty {
            parsedFlight = nil
        } else if let value = SprintStopwatch.parseDecimal(trimmedFlight), value > 0 {
            parsedFlight = value
        } else {
            errorMessage = "Введіть коректний час польоту в секундах."
            showError = true
            return
        }

        let jump = selectedJump
        let parsedContact: Double?
        if let groundJump = jump as? any GroundContactJump {
            let trimmedContact = contactTimeText.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedContact.isEmpty {
                if jump is any RSIMeasurableJump {
                    errorMessage = "Введіть час контакту із землею (більше 0 с) для розрахунку RSI."
                    showError = true
                    return
                }
                parsedContact = nil
            } else if let value = SprintStopwatch.parseDecimal(trimmedContact),
                      groundJump.isValidContactTime(value) {
                parsedContact = value
            } else {
                errorMessage = "Введіть коректний час контакту в секундах."
                showError = true
                return
            }
        } else {
            parsedContact = nil
        }

        jumpRecord.height = parsedHeight
        jumpRecord.flightTime = parsedFlight
        jumpRecord.applyJumpDefinition(jump)
        jumpRecord.contactTime = parsedContact

        let trimmedNotes = notesText.trimmingCharacters(in: .whitespacesAndNewlines)
        jumpRecord.notes = trimmedNotes.isEmpty ? nil : trimmedNotes

        try? modelContext.save()
        dismiss()
    }
}
