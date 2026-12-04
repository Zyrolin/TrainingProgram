import SwiftData
import SwiftUI

struct EditJumpRecordView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var profiles: [AthleteProfile]
    @Bindable var jumpRecord: JumpRecord

    @State private var heightText: String = ""
    @State private var flightTimeText: String = ""
    @State private var contactTimeText: String = ""
    @State private var notesText: String = ""

    @State private var showError = false
    @State private var errorMessage = ""

    private var bodyWeightKg: Double? {
        profiles.first?.bodyWeightKg
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Деталі стрибка") {
                    Picker("Тип стрибка", selection: $jumpRecord.type) {
                        ForEach(JumpType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }

                    HStack {
                        Text("Висота (см)")
                        Spacer()
                        TextField("0.0", text: $heightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }

                    DatePicker("Дата", selection: $jumpRecord.date, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Час польоту та контакту") {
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
                                String(format: "Перерахувати висоту (%.1f см)", computedHeight),
                                systemImage: "function"
                            )
                        }
                    }

                    HStack {
                        Text("Час контакту (с)")
                        Spacer()
                        TextField("Напр. 0.21", text: $contactTimeText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }

                    if let flight = SprintStopwatch.parseDecimal(flightTimeText),
                       let contact = SprintStopwatch.parseDecimal(contactTimeText),
                       flight > 0,
                       contact > 0 {
                        LabeledContent("RSI (польот / контакт)") {
                            Text(String(format: "%.2f", flight / contact))
                                .monospacedDigit()
                        }
                    }
                }

                if let weight = bodyWeightKg,
                   let height = SprintStopwatch.parseDecimal(heightText),
                   let watts = JumpRecord.peakPowerWatts(heightCm: height, type: jumpRecord.type, bodyWeightKg: weight) {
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

        let trimmedContact = contactTimeText.trimmingCharacters(in: .whitespacesAndNewlines)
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

        jumpRecord.height = parsedHeight
        jumpRecord.flightTime = parsedFlight
        jumpRecord.contactTime = parsedContact
        let trimmedNotes = notesText.trimmingCharacters(in: .whitespacesAndNewlines)
        jumpRecord.notes = trimmedNotes.isEmpty ? nil : trimmedNotes

        try? modelContext.save()
        dismiss()
    }
}
