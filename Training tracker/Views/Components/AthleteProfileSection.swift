import Foundation
import SwiftData
import SwiftUI

struct AthleteProfileSection: View {
    @Environment(\.modelContext) private var modelContext

    let profile: AthleteProfile?
    let workouts: [WorkoutRecord]
    let healthKitService: HealthKitService

    @State private var nameInput: String = ""
    @State private var heightInput: String = ""
    @State private var weightInput: String = ""

    @State private var showProfileSavedBanner = false
    @State private var profileErrorMessage: String?
    @State private var showProfileErrorAlert = false
    @State private var savedBannerTask: Task<Void, Never>?

    private enum Field: Hashable {
        case name
        case height
        case weight
    }

    @FocusState private var focusedField: Field?

    var body: some View {
        Section("Профіль атлета та Apple Здоров'я") {
            HStack {
                Text("Ім'я")
                Spacer()
                TextField("Напр. Петро", text: $nameInput)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 180)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .name)
            }

            HStack {
                Text("Зріст (см)")
                Spacer()
                TextField("Напр. 182.0", text: $heightInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 130)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .height)
            }

            HStack {
                Text("Вага тіла (кг)")
                Spacer()
                TextField("Напр. 75.0", text: $weightInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 130)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .weight)
            }

            if let summaryText = profileSummaryText {
                HStack {
                    Image(systemName: "person.text.rectangle")
                        .foregroundStyle(.blue)
                    Text(summaryText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Button {
                    saveProfile()
                } label: {
                    Label("Зберегти профіль", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(.borderedProminent)

                Spacer()

                if showProfileSavedBanner {
                    Label("Збережено", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Apple Здоров'я (HealthKit)", systemImage: "heart.text.square.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.pink)
                    Spacer()
                    if healthKitService.isSyncing {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                Button {
                    Task {
                        let snapshot = await healthKitService.syncAnthropometry(
                            into: profile,
                            in: modelContext
                        )
                        if let height = snapshot?.heightCm {
                            heightInput = String(format: "%.1f", height)
                        }
                        if let weight = snapshot?.bodyWeightKg {
                            weightInput = String(format: "%.1f", weight)
                        }
                    }
                } label: {
                    Label("Підтягнути зріст і вагу з Apple Здоров'я", systemImage: "arrow.down.heart")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .disabled(healthKitService.isSyncing)

                if profile?.heightCm != nil || profile?.bodyWeightKg != nil {
                    Button {
                        let height = profile?.heightCm
                        let weight = profile?.bodyWeightKg
                        Task {
                            _ = await healthKitService.pushProfileMeasurementsToHealthKit(
                                heightCm: height,
                                bodyWeightKg: weight
                            )
                        }
                    } label: {
                        Label("Записати поточні зріст і вагу в Apple Здоров'я", systemImage: "arrow.up.heart")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .disabled(healthKitService.isSyncing)
                }

                Button {
                    let currentWorkouts = workouts
                    Task {
                        _ = await healthKitService.exportWorkouts(currentWorkouts)
                    }
                } label: {
                    Label("Експортувати тренування в Apple Здоров'я", systemImage: "figure.strengthtraining.traditional")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .disabled(healthKitService.isSyncing)

                if let status = healthKitService.statusMessage {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(healthKitService.isErrorStatus ? .red : .secondary)
                }
            }
            .padding(.vertical, 4)

            Text("Вага тіла використовується для розрахунку пікової потужності стрибка (Вт) за формулою Sayers. Apple Здоров'я працює локально на пристрої; за потреби всі поля можна редагувати вручну.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            populateInputsFromProfile()
        }
        .onChange(of: profile?.updatedAt) { _, _ in
            if focusedField == nil {
                populateInputsFromProfile()
            }
        }
        .alert("Помилка профілю", isPresented: $showProfileErrorAlert) {
            Button("Зрозуміло", role: .cancel) {}
        } message: {
            Text(profileErrorMessage ?? "Перевірте введені дані профілю.")
        }
    }

    private var profileSummaryText: String? {
        guard let profile else { return nil }
        var items: [String] = []
        if let name = profile.name, !name.isEmpty {
            items.append(name)
        }
        if let height = profile.heightCm {
            items.append(String(format: "%.1f см", height))
        }
        if let weight = profile.bodyWeightKg {
            items.append(String(format: "%.1f кг", weight))
        }
        if let bmi = profile.bmi {
            items.append(String(format: "ІМТ %.1f", bmi))
        }
        return items.isEmpty ? nil : items.joined(separator: " • ")
    }

    private func populateInputsFromProfile() {
        if let profile {
            nameInput = profile.name ?? ""
            heightInput = profile.heightCm.map { String(format: "%.1f", $0) } ?? ""
            weightInput = profile.bodyWeightKg.map { String(format: "%.1f", $0) } ?? ""
        }
    }

    private func saveProfile() {
        focusedField = nil
        showProfileSavedBanner = false
        savedBannerTask?.cancel()

        let outcome = AthleteProfile.saveProfile(
            nameInput: nameInput,
            heightInput: heightInput,
            weightInput: weightInput,
            existingProfile: profile,
            in: modelContext
        )

        switch outcome {
        case .saved(let savedName, let savedHeight, let savedWeight):
            nameInput = savedName ?? ""
            heightInput = savedHeight.map { String(format: "%.1f", $0) } ?? ""
            weightInput = savedWeight.map { String(format: "%.1f", $0) } ?? ""
            showProfileSavedBanner = true
            savedBannerTask = Task {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                showProfileSavedBanner = false
            }

        case .invalidHeight:
            presentError("Введіть коректний зріст у сантиметрах (від 50 до 260 см).")

        case .invalidWeight:
            presentError("Введіть коректну вагу тіла в кілограмах.")

        case .emptyProfile:
            presentError("Заповніть хоча б одне поле профілю (ім'я, зріст або вагу).")
        }
    }

    private func presentError(_ message: String) {
        profileErrorMessage = message
        Task { @MainActor in
            showProfileErrorAlert = true
        }
    }
}
