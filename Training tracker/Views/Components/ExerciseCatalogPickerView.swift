import Foundation
import SwiftData
import SwiftUI

struct ExerciseCatalogPickerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \CustomExercise.name, order: .forward) private var customExercises: [CustomExercise]

    let onSelectExercise: (String) -> Void

    @State private var searchText: String = ""
    @State private var selectedCategory: ExerciseCategory? = nil
    @State private var isAddingCustomExpanded: Bool = false
    @State private var customNameInput: String = ""
    @State private var customCategoryInput: ExerciseCategory = .legs

    @State private var showError: Bool = false
    @State private var errorMessage: String = ""

    private var filteredItems: [CatalogExerciseItem] {
        ExerciseCatalog.filterExercises(
            customExercises: customExercises,
            category: selectedCategory,
            searchQuery: searchText
        )
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canQuickSaveSearchAsCustom: Bool {
        guard !trimmedSearchText.isEmpty else { return false }
        return !ExerciseCatalog.containsExercise(
            named: trimmedSearchText,
            customExercises: customExercises
        )
    }

    private var visibleCategories: [ExerciseCategory] {
        if let selectedCategory {
            return [selectedCategory]
        }
        return ExerciseCategory.allCases
    }

    var body: some View {
        NavigationStack {
            List {
                categoryFilterSection
                customExerciseCreatorSection

                if canQuickSaveSearchAsCustom {
                    quickSaveSearchSection
                }

                catalogSections
            }
            .navigationTitle("База вправ")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Пошук вправи..."
            )
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрити") {
                        AthleteProfile.dismissKeyboard()
                        dismiss()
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

    private var categoryFilterSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryChip(
                        title: "Усі (\(ExerciseCatalog.mergedExercises(customExercises: customExercises).count))",
                        iconName: "square.grid.2x2",
                        isSelected: selectedCategory == nil
                    ) {
                        selectedCategory = nil
                    }

                    ForEach(ExerciseCategory.allCases) { category in
                        categoryChip(
                            title: category.shortName,
                            iconName: category.iconName,
                            isSelected: selectedCategory == category
                        ) {
                            selectedCategory = category
                            customCategoryInput = category
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func categoryChip(
        title: String,
        iconName: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: iconName)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? Color.accentColor : Color(.secondarySystemFill),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.borderless)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var customExerciseCreatorSection: some View {
        Section {
            DisclosureGroup("Додати власну вправу", isExpanded: $isAddingCustomExpanded) {
                TextField("Назва власної вправи", text: $customNameInput)

                Picker("Категорія", selection: $customCategoryInput) {
                    ForEach(ExerciseCategory.allCases) { category in
                        Text(category.rawValue).tag(category)
                    }
                }

                Button {
                    saveAndSelectCustomExercise(
                        name: customNameInput,
                        category: customCategoryInput
                    )
                } label: {
                    Label("Зберегти та обрати", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(customNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(.vertical, 2)
            }
        } footer: {
            Text("Вбудована база працює офлайн, а власні вправи зберігаються лише локально на цьому пристрої.")
        }
    }

    private var quickSaveSearchSection: some View {
        Section("Нова власна вправа з пошуку") {
            Button {
                saveAndSelectCustomExercise(
                    name: trimmedSearchText,
                    category: selectedCategory ?? customCategoryInput
                )
            } label: {
                Label(
                    "Додати «\(trimmedSearchText)» як власну вправу",
                    systemImage: "bookmark.fill"
                )
            }
            .buttonStyle(.borderless)
        }
    }

    @ViewBuilder
    private var catalogSections: some View {
        if filteredItems.isEmpty {
            Section {
                ContentUnavailableView(
                    "Вправу не знайдено",
                    systemImage: "magnifyingglass",
                    description: Text("Спробуйте інший запит або збережіть власну вправу вище.")
                )
                .frame(maxWidth: .infinity)
            }
        } else {
            ForEach(visibleCategories) { category in
                let categoryItems = filteredItems.filter { $0.category == category }
                if !categoryItems.isEmpty {
                    Section {
                        ForEach(categoryItems) { item in
                            catalogExerciseRow(item)
                        }
                    } header: {
                        Label(category.rawValue, systemImage: category.iconName)
                    }
                }
            }
        }
    }

    private func catalogExerciseRow(_ item: CatalogExerciseItem) -> some View {
        Button {
            AthleteProfile.dismissKeyboard()
            onSelectExercise(item.name)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.body)
                        .foregroundStyle(.primary)

                    if item.isCustom {
                        Text("Власна локальна вправа")
                            .font(.caption2)
                            .foregroundStyle(.blue)
                    }
                }

                Spacer(minLength: 8)

                if item.isCustom {
                    Text("Власна")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.blue.opacity(0.15), in: Capsule())
                        .foregroundStyle(.blue)
                }

                Image(systemName: "plus.circle")
                    .foregroundStyle(.tint)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if item.isCustom, let customID = item.customExerciseID,
               let target = customExercises.first(where: { $0.id == customID }) {
                Button(role: .destructive) {
                    ExerciseCatalog.deleteCustomExercise(target, in: modelContext)
                } label: {
                    Label("Видалити", systemImage: "trash")
                }
            }
        }
    }

    private func saveAndSelectCustomExercise(name: String, category: ExerciseCategory) {
        AthleteProfile.dismissKeyboard()

        if let validationError = ExerciseCatalog.validateCustomExerciseName(
            name,
            existingCustomExercises: customExercises
        ) {
            errorMessage = validationError
            showError = true
            return
        }

        guard let created = ExerciseCatalog.addCustomExercise(
            name: name,
            category: category,
            existingCustomExercises: customExercises,
            in: modelContext
        ) else {
            errorMessage = "Не вдалося зберегти власну вправу."
            showError = true
            return
        }

        customNameInput = ""
        onSelectExercise(created.name)
        dismiss()
    }
}

#Preview {
    ExerciseCatalogPickerView { _ in }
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
