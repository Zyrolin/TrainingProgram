# AGENTS.md

Ключові правила та обмеження для AI-агентів у проєкті **Training tracker** (`PET.Training-tracker`).

Додаткова документація проєкту:
- `spec.md` — продуктова та функціональна специфікація (яким має бути додаток).
- `plan.md` — поетапний план розробки та робочий процес.
- `context.md` — архітектурний контекст, структура файлів, технічні рішення та відомі нюанси.
- `progress.md` — поточний статус виконання, історія змін і техборг.

## 1. Стек, структура та налаштування збірки

- **Стек:** iOS (`17.0+`), **SwiftUI**, **SwiftData**, **Swift Charts**, **HealthKit**, **AVFoundation**, **PhotosUI**, **UniformTypeIdentifiers**, **Swift Testing** (`Training trackerTests`).
- **Info.plist та Entitlements:** `GENERATE_INFOPLIST_FILE = YES`. Ключі приватності (`NS*UsageDescription`) додавати через Xcode build settings (`AddInfoPlist` / `UpdateTargetBuildSetting`), не створювати ручний `Info.plist`. Capability `HealthKit` увімкнена у `Training tracker/Training tracker.entitlements` (`com.apple.developer.healthkit`).
- **Синхронізовані групи:** проєкт використовує `PBXFileSystemSynchronizedRootGroup` — будь-який новий `.swift` файл або ресурс бандла (як-от `.json`) у `Training tracker/` додається до збірки автоматично.
- **Структура папок (`Training tracker/`):** дотримуватися принципу «один тип — один файл» і розкладати файли строго за призначенням:
  - `App/` — точка входу (`Training_trackerApp.swift`), `Assets.xcassets` та офлайн JSON-ресурси бандла (`BuiltInExercises.json`).
  - `Models/Entities/` — `@Model`-класи SwiftData (`WorkoutRecord`, `Exercise`, `Template`, `JumpRecord`, `SprintRecord`, `AthleteProfile`, `CustomExercise`) та підпапка `Models/Entities/Jumps/` із конкретними реалізаціями видів стрибків як окремі `struct` (`SquatJump`, `CountermovementJump`, `BoxJump`, `DropJump`), які підписуються під відповідні протоколи з `Models/Interfaces/`.
  - `Models/DTOs/` — DTO бекапу, чернетки, знімки антропометрії та value-type моделі результатів аналітики/графіків (`AthleteActivitySummary`, `BackupProfileDTO`, `BackupExerciseDTO`, `BackupCustomExerciseDTO`, `BackupTemplateDTO`, `BackupWorkoutDTO`, `BackupJumpDTO`, `BackupSprintDTO`, `TrainingBackupPayload`, `BackupImportSummary`, `CatalogExerciseItem`, `WorkoutDraftSet`, `WorkoutDraftExercise`, `ExerciseProgressPoint`, `CNSReadinessSummary`, `EURSummary`, `SprintSplitSegment`, `SprintSegmentDelta`, `SprintComparisonResult`, `SprintDraftSplit`, `SprintVelocityChartPoint`, `HealthKitAnthropometrySnapshot`).
  - `Models/Enums/` — усі `enum` проєкту (`AppTab`, `HistoryCategory`, `ExerciseCategory`, `JumpType`, `JumpMeasurementMode`, `JumpChartMetric`, `EURInterpretationLevel`, `SprintMeasurementMode`, `SprintStartType`, `SprintSurface`, `SprintStopwatchState`, `SprintAudioPhase`, `SprintChartMetric`, `WorkoutChartMetric`, `ProgressPeriod`, `CNSReadinessLevel`, `BodyWeightSaveOutcome`, `AthleteProfileSaveOutcome`, `BackupExportFormat`).
  - `Models/Interfaces/` — протоколи (інтерфейси) доменних моделей і сховищ (`JumpProtocol`, `GroundContactJump`, `RSIMeasurableJump`, `HealthKitStoreProtocol`).
  - `Services/` — сервіси, реєстри типів, бізнес-логіка та `@Observable`-класи, поділені за доменами:
    - `Services/Analytics/` — `StatusAnalytics`, `WorkoutAnalytics`, `JumpAnalytics`, `SprintAnalytics`.
    - `Services/Jump/` — `JumpRegistry`, `JumpVideoAnalyzer`.
    - `Services/Sprint/` — `SprintStopwatch`, `SprintAudioStarter`, `SprintVideoAnalyzer`.
    - `Services/Video/` — `TransferredVideoMovie`, `VideoFrameScrubber`.
    - `Services/Workout/` — `ExerciseCatalog`, `StarterDataSeeder`.
    - `Services/HealthKit/` — `AppleHealthStoreAdapter`, `HealthKitService`.
    - `Services/Backup/` — `AutoBackupService`, `BackupExportDocument`, `LocalBackupService`.
  - `Views/Add/` — екрани створення/додавання записів (`AddWorkoutView`, `AddTemplateView`, `AddJumpRecordView`, `ManualSprintView`).
  - `Views/Edit/` — екрани редагування та деталей записів (`EditWorkoutView`, `EditTemplateView`, `EditJumpRecordView`, `SprintDetailView`).
  - `Views/Components/` — перевикористовувані UI-підсекції та компоненти (`VideoFrameScrubberSection`, `JumpVideoMeasurementSection`, `SprintVideoMeasurementSection`, `DraftExerciseEditorRow`, `ExerciseBuilderSectionContent`, `ExerciseCatalogPickerView`, `AthleteProfileSection`, `ProfileToolbarModifier`, `HealthKitOnboardingSheet`, `BackupMenuButton`, `CNSReadinessCard`, `EURSummaryCard`, `JumpPersonalRecordsGrid`, `SprintPersonalRecordsGrid`, `WorkoutHistoryRow`, `JumpHistoryRow`, `SprintHistoryRow`).
  - `Views/Screens/` — кореневий `TabView`, загальний екран профілю та основні вкладки (`MainTabView`, `StatusView`, `ProfileView`, `SprintView`, `ProgressDashboardView`).

## 2. Критичні правила SwiftData

- **Безпека міграцій:** кожна нова властивість у існуючій `@Model` **має** бути `Optional` або мати значення за замовчуванням **на рівні оголошення** (наприклад, `var name: String = "Тренування"`), а не лише в `init`. Інакше легковагова міграція впаде (`NSCocoaErrorDomain Code=134110`).
- **Збереження імен схеми:** не перейменовувати збережені властивості `@Model` та `rawValue` у `Codable` enum (зокрема `JumpType.contermovementJump` і `Template.execrcises`) без явного `SchemaMigrationPlan`.
- **Реєстрація моделей:** кожну нову `@Model` додавати в `.modelContainer(for: [...])` у `Training_trackerApp.swift` та в `#Preview`.
- **Клонування вправ із шаблонів:** при створенні `WorkoutRecord` із `Template` створювати нові екземпляри `Exercise`, щоб видалення тренування не видаляло вправи шаблону.
- **Явне збереження:** викликати `try? modelContext.save()` після вставки, редагування та видалення.
- **Офлайн-only:** жодних мережевих запитів, серверних БД, акаунтів чи `CloudKit`/iCloud-синхронізації. Вбудована база базових вправ зберігається у JSON-ресурсі бандла (`App/BuiltInExercises.json`, доступна одразу після встановлення без інтернету), а власні вправи користувача та всі інші дані зберігаються лише локально в SwiftData на пристрої. Інтеграція з Apple Health (`HealthKit`) працює суто локально на iOS-пристрої, а бекап — тільки через локальні файли (JSON/CSV та періодичні автокопії в `Documents/Backups`).

## 3. Swift Concurrency та компілятор

Проєкт збирається з `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`:
- **Делегати Objective-C та `FileDocument`:** методи протоколів на кшталт `AVSpeechSynthesizerDelegate` та типи `FileDocument` позначати `nonisolated` і переходити на `@MainActor` (`Task { @MainActor in ... }`) перед зміною стану. Статичні константи, які використовуються як значення параметрів за замовчуванням у методах `@MainActor`-класів, позначати `nonisolated static let`.
- **`@Sendable` замикання:** не звертатися напряму до `@MainActor`-властивості усередині `@Sendable` замикань (наприклад, у `PhotosPicker`); попередньо захоплювати локальний `let`.
- **Явні імпорти:** імпортувати кожен модуль, API якого використовується (`Foundation`, `SwiftData`, `SwiftUI`, `Charts`, `HealthKit`, `AVFoundation`, `PhotosUI`, `UniformTypeIdentifiers` тощо).

## 4. UI, локалізація та домен

- **Українська мова:** увесь видимий інтерфейс (заголовки, кнопки, алерти, підказки, підписи графіків, `NS*UsageDescription`) — українською.
- **Десяткові числа:** парсити введення через `SprintStopwatch.parseDecimal(_:)`, щоб підтримувати і `,`, і `.`.
- **Навігація:** `MainTabView` містить 5 вкладок (`Стан`, `Тренування`, `Стрибки`, `Спринти`, `Прогрес`; початкова вкладка — `Стан`), а загальний екран профілю (`ProfileView`) відкривається іконкою профілю в правому верхньому куті toolbar (`.profileToolbar()`) на всіх вкладках. Усередині `NavigationStack` кожної вкладки тримати один кореневий контейнер (`List` або `VStack`).
- **Сумісність:** не ламати створення тренувань, шаблони та видалення/редагування історії (на вкладці `Прогрес`) при зміні спільних моделей або навігації.

## 5. Перевірка та Git

- **Тести після змін:** після кожної фічі чи виправлення оновлювати/додавати тести в `Training trackerTests/` і запускати `RunAllTests` (схема `Training tracker`), якщо користувач явно не попросив без тестів.
- **Збірка:** після змін збирати проєкт з результатом **0 errors, 0 warnings** (якщо одночасно змінено публічний інтерфейс `Training tracker` і тести `Training trackerTests`, спочатку викликати `BuildProject(buildForTesting: false)`, а потім `BuildProject(buildForTesting: true)`, оскільки таргети компілюються паралельно).
- **Перевірка на симуляторі:** після змін у моделях SwiftData або навігації запускати на симуляторі й перевіряти консоль на відсутність помилок міграції та ієрархії UIKit.
- **Безпечні коміти:** перевіряти `git status` і комітити лише файли поточної задачі (`git commit --only -m "..." -- <paths>`).
