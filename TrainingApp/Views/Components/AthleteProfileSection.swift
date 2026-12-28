import Foundation
import SwiftData
import SwiftUI

struct AthleteProfileSection: View {
    @Environment(\.modelContext) private var modelContext

    let profile: AthleteProfile?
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

    private var autoSyncBinding: Binding<Bool> {
        Binding(
            get: { healthKitService.isAutoSyncEnabled },
            set: { newValue in
                let currentProfile = profile
                Task {
                    await healthKitService.setAutoSyncEnabled(
                        newValue,
                        existingProfile: currentProfile,
                        in: modelContext
                    )
                    populateInputsFromProfile()
                }
            }
        )
    }

    var body: some View {
        Section("Профіль атлета та Apple Здоров'я") {
            HStack {
                Text("Ім'я")
                Spacer()
                TextField("Ім'я", text: $nameInput)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 180)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .name)
            }

            HStack {
                Text("Зріст (см)")
                Spacer()
                TextField("Зріст, см", text: $heightInput)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 130)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .height)
            }

            HStack {
                Text("Вага тіла (кг)")
                Spacer()
                TextField("Вага, кг", text: $weightInput)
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

            if healthKitService.isAvailable {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Toggle(isOn: autoSyncBinding) {
                            Label("Автосинхронізація з Apple Здоров'ям", systemImage: "heart.text.square.fill")
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                        }
                        .tint(.pink)
                        .disabled(healthKitService.isSyncing)

                        if healthKitService.isSyncing {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }

                    if let status = healthKitService.statusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(healthKitService.isErrorStatus ? .red : .secondary)
                    } else if healthKitService.isAutoSyncEnabled {
                        Text("Зріст і вага підтягуються з Apple Здоров'я автоматично під час запуску додатку.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }

            Text("Вага тіла використовується для розрахунку пікової потужності стрибка (Вт) за формулою Sayers. За потреби всі поля можна редагувати вручну.")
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

            if healthKitService.isAutoSyncEnabled && healthKitService.isAvailable {
                let service = healthKitService
                Task {
                    _ = await service.pushProfileMeasurementsToHealthKit(
                        heightCm: savedHeight,
                        bodyWeightKg: savedWeight
                    )
                }
            }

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
