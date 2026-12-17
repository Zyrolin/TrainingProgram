# Контекст проєкту: Training tracker

## 1. Середовище та конфігурація
- **Корінь репозиторію:** `/Users/petropastuhov/Xcode/Traing tracker/Training tracker`
- **Поточна гілка:** `develop`
- **Xcode проєкт:** `Training tracker.xcodeproj`
- **Основний таргет:** `Training tracker` (`PET.Training-tracker`)
- **Тестовий таргет:** `Training trackerTests` (фреймворк Swift Testing)
- **Розгортання:** iOS `17.0+`, тестування на симуляторі та фізичному iPhone (free Apple ID signing + Developer Mode).
- **Особливості збірки:**
  - `PBXFileSystemSynchronizedRootGroup` — нові файли в `Training tracker/` додаються в таргет автоматично.
  - `GENERATE_INFOPLIST_FILE = YES` — окремого `Info.plist` немає.
  - `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`.

## 2. Структура кодової бази (`Training tracker/`)
- `App/`:
  - `Training_trackerApp.swift` — точка входу, реєстрація `modelContainer` для 6 моделей.
  - `Assets.xcassets/` — іконка додатку та `AccentColor`.
- `Models/`:
  - `Entities/`:
    - `WorkoutRecord.swift` — силове тренування (`id`, `date`, `name`, `totalWeight`, `exercises` з `.cascade`).
    - `Exercise.swift` — вправа (`id`, `exerciseName`, `weight`, `sets`, `reps`).
    - `Template.swift` — шаблон тренування (`name`, `execrcises` з `.cascade`).
    - `JumpRecord.swift` — запис стрибка (`id`, `date`, `height`, `type: JumpType`, `flightTime?`, `contactTime?`, `notes?`, обчислення `rsi`, `heightFromFlightTime`, `peakPowerWatts`).
    - `SprintRecord.swift` — запис спринта (`id`, `date`, `distance`, `time`, `splits`, `startType: SprintStartType`, `surface: SprintSurface`, `notes?`, обчислення швидкості `м/с` і `км/год`).
    - `AthleteProfile.swift` — профіль атлета (`id`, `bodyWeightKg?`, `updatedAt`, збереження ваги з валідацією та приховуванням клавіатури).
  - `Enums/`:
    - `JumpType.swift` — типи стрибків (`squatJump`, `contermovementJump`, `boxJump`, `dropJump`).
    - `JumpMeasurementMode.swift` — режими вимірювання стрибка (`manual`, `flightTime`, `video`).
    - `SprintStartType.swift` — типи старту в спринті (`standing`, `blocks`, `flying`).
    - `SprintSurface.swift` — покриття для спринта (`track`, `indoor`, `turf`, `asphalt`).
    - `SprintStopwatchState.swift` — стан секундоміра (`idle`, `running`, `finished`).
    - `SprintAudioPhase.swift` — фази голосового аудіо-старту (`idle`, `onYourMarks`, `set`, `waitingForSignal`).
    - `SprintChartMetric.swift` — метрики графіка спринтів (`time`, `speed`).
    - `ProgressPeriod.swift` — періоди фільтрації аналітики (`week`, `month`, `threeMonths`, `allTime`).
    - `CNSReadinessLevel.swift` — рівні готовності ЦНС (`optimal`, `normal`, `mildFatigue`, `highFatigue`).
    - `BodyWeightSaveOutcome.swift` — результат збереження ваги атлета (`saved(Double)`, `invalidInput`).
- `Services/`:
  - `SprintStopwatch.swift` — `@Observable` секундомір на `CFAbsoluteTime`, спліти, форматування часу, `parseDecimal(_:)`.
  - `SprintAudioStarter.swift` — `@Observable` аудіо-стартер (`AVSpeechSynthesizer` `uk-UA` + `AVAudioEngine` двочастотний сигнал 1450/2900 Гц).
  - `JumpVideoAnalyzer.swift` — `@Observable` відеоаналізатор (`PhotosPickerItem` -> тимчасовий файл -> `AVAssetImageGenerator` з нульовим допуском часу).
  - `JumpAnalytics.swift` — розрахунок PR по типах стрибків та рівня готовності ЦНС (`CNSReadinessSummary`).
- `Views/`:
  - `Add/`:
    - `AddWorkoutView.swift` — додавання силових тренувань і список історії.
    - `AddTemplateView.swift` — створення шаблону тренування.
    - `AddJumpRecordView.swift` — додавання стрибків (3 режими, PR, ЦНС, історія).
    - `ManualSprintView.swift` — ручне додавання результату спринта.
  - `Edit/`:
    - `EditJumpRecordView.swift` — редагування запису стрибка.
    - `SprintDetailView.swift` — перегляд деталей та редагування запису спринта.
  - `Components/`:
    - `JumpVideoMeasurementSection.swift` — підсекція покадрового відеоаналізу стрибка.
  - `Screens/`:
    - `MainTabView.swift` — кореневий `TabView` (4 вкладки).
    - `SprintView.swift` — головний екран спринтів (секундомір, аудіо-старт, історія, фільтри).
    - `ProgressDashboardView.swift` — аналітика, графіки `Swift Charts`, PR, вага атлета.
- `Training trackerTests/`:
  - `Training_trackerTests.swift`, `JumpTests.swift`, `SprintTests.swift`.

## 3. Відомі нюанси схеми та технічні деталі
- **Історичні назви в SwiftData:** `JumpType.contermovementJump` та `Template.execrcises` містять одруківки, але їх не можна змінювати без `SchemaMigrationPlan`, щоб не зламати існуючі бази даних.
- **Швидке тренування в `AddWorkoutView`:** без шаблону зараз дозволяє додати одну вправу з фіксованою назвою `"Присідання"`.
- **Тимчасові відеофайли:** `JumpVideoAnalyzer` копіює відео з `PhotosPickerItem` у `temporaryDirectory` і прибирає його при завантаженні нового відео або `resetAll()`.
