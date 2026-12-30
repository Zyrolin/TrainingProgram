# Project Specification: TrainingApp (Training tracker)

> **How to use this file:** Product source of truth for what TrainingApp *should* do. Features tagged `(Planned — Stage X)` are not yet implemented — check `plan.md` and `progress.md` before assuming they exist in code. Update when requirements change or when a planned stage ships (remove the tag).

## 1. Purpose and Positioning
**Training tracker** (`TrainingApp`) is a personal offline iOS training tracker (with no accounts, authentication, or unnecessary friction) combining strength workout logging, vertical jump measurement (with CNS readiness assessment), and sprint timing with voice start commands and frame-by-frame video analysis. The app operates **100% locally and offline**: all data (including the bundled base exercise catalog in JSON and custom user exercises in SwiftData) lives exclusively on the iPhone, with no backend databases, user accounts, cloud sync, or network requests. Optional anthropometry and workout activity sync is provided via Apple Health (`HealthKit`, local on-device iOS store). The entire user interface is in Ukrainian.

## 2. Functional Modules

### 2.1. Strength Workouts (`AddWorkoutView`, `AddTemplateView`, `EditWorkoutView`, `EditTemplateView`, `ExerciseCatalogPickerView`)
- **Purpose:** fast logging of strength sessions, reusable workout templates, and tracking of tonnage and exercise progression.
- **Implemented capabilities:**
  - Create, view, edit (`EditTemplateView`), and delete workout templates (`Template`) containing ordered lists of exercises (`Exercise`).
  - Workout builder (`AddWorkoutView`, `ExerciseBuilderSectionContent`): compact template/repeat-workout toolbar, unified `"Нове тренування"` section combining workout title and exercise builder (`"Обрати вправу"` catalog picker without previous-exercise clutter), automatic prefill of the latest executed sets/weights/targets without mutating the template, live `ActiveWorkoutTracker` timer alongside an Apple Health session (`WorkoutHealthActivityType`), and post-workout export to Apple Health (`HealthKit`).
  - Per-set editing (`DraftExerciseEditorRow`, `ExerciseBuilderSectionContent`) inside `List`/`Form` with equipment (`EquipmentType`), measurement unit (`ExerciseMeasurementType`), forward-cascading weight updates, set completion checkboxes, and completed-exercise highlighting.
  - **Bundled offline base exercise catalog (`App/BuiltInExercises.json`, `ExerciseCatalog`, `CustomExercise`, `ExerciseCatalogPickerView`):** pre-populated JSON catalog of 53 foundational strength and track-and-field exercises in Ukrainian with filtering by category (`ExerciseCategory`) and equipment (`EquipmentType`), search by name/aliases, and quick selection:
    - bundled directly inside the app (`BuiltInExercises.json`) and available immediately offline after installation without downloads;
    - **custom user exercises** (`CustomExercise`) extend the catalog and are persisted **strictly locally on device** in SwiftData (`ModelConfiguration(cloudKitDatabase: .none)`), with no backend DB, accounts, or `CloudKit`;
    - built-in exercises never duplicate across app launches/updates, and user custom exercises are never overwritten by JSON catalog updates.
  - Workout history in `ProgressDashboardView` displaying workout name, date, total weighted tonnage (`totalWeight`), exercise summaries, tap-to-edit (`EditWorkoutView`), and swipe-to-delete.
  - Strength progress charts in `ProgressDashboardView` (`WorkoutChartMetric`): total weighted workout tonnage trend (`totalWeight`) and unit-adaptive per-exercise progression.

### 2.2. Vertical Jumps (`AddJumpRecordView`, `EditJumpRecordView`, `JumpVideoMeasurementSection`)
- **Purpose:** accurate vertical jump tracking, explosive peak power estimation, and CNS fatigue/readiness monitoring.
- **Jump types and extensible architecture (`Models/Interfaces/`, `Models/Entities/Jumps/`, `JumpRegistry`):** built-in `SJ` (Squat Jump), `CMJ` (Countermovement Jump), `Box` (Box Jump), and `DJ` (Drop Jump) with easy extensibility:
  - each jump type is a dedicated `struct` in `Models/Entities/Jumps/` conforming to `JumpProtocol`, while UI and analytics operate polymorphically via `any JumpProtocol` and `JumpRegistry` without rigid `switch` statements;
  - adding a new jump type requires only creating one struct conforming to the relevant protocols and registering it in `JumpRegistry`.
- **3 measurement modes:**
  1. **Manual:** direct jump height entry (`cm`).
  2. **Flight time:** live 60 fps "Takeoff / Landing" timer powered by the shared `SprintStopwatch` service, or manual flight-time entry using $h = \frac{9.81 \cdot t^2}{8} \cdot 100$.
  3. **Video:** select a video from the photo library (`PhotosUI`), scrub frame-by-frame (`VideoFrameScrubber` + `VideoFrameScrubberSection`, `AVAssetImageGenerator`), mark takeoff and landing frames, and compute jump height automatically.
- **Analytics and metrics:**
  - Personal records (PR) per jump type.
  - Every jump type displays **jump height (`cm`)** and **peak power (`W`)** estimated via the **Sayers** equation using body weight from `AthleteProfile`.
  - Jump types with ground-contact phases conforming to `GroundContactJump` and `RSIMeasurableJump` (e.g., `DropJump / DJ`) additionally compute Reactive Strength Index (`RSI`), display it alongside height and power, and expose a dedicated **`RSI` chart tab** in `ProgressDashboardView`.
  - CNS readiness assessment (`JumpAnalytics.cnsReadiness`) comparing the latest `CMJ` against the 30-day rolling average (4 levels: optimal, normal, mild fatigue, CNS fatigue).
  - **Eccentric Utilization Ratio (`EUR = CMJ / SJ`):** compares best `CMJ` and `SJ` heights with reactivity vs. max-strength balance interpretation (`< 1.05`, `1.05–1.15`, `> 1.15`).
  - Full edit and delete support in history.

### 2.3. Sprints (`SprintView`, `SprintManualMeasurementSection`, `SprintVideoMeasurementSection`, `SprintDetailView`)
- **Purpose:** record sprint runs with splits, voice start commands, frame-by-frame video timing, and velocity profiling.
- **Implemented capabilities:**
  - Distance presets (`10, 20, 30, 40, 60, 100 m`) plus custom distances.
  - Start type (`SprintStartType`: standing, blocks, flying), surface (`SprintSurface`: track, indoor, turf, asphalt), and 3-way inline measurement mode (`SprintMeasurementMode`: `Ручний` / `Секундомір` / `Відео`), matching the Jumps measurement UX.
  - **Live stopwatch (`SprintStopwatch` — shared timer with jumps):** 60 fps updates (`TimelineView`), intermediate split capture, optional custom split distance marks (`splitDistances`) or automatic equal-segment division, and run notes.
  - **Voice audio starter (`SprintAudioStarter`):** speaks Ukrainian start commands (`«На старт»` → `«Увага»`), waits a randomized `1.2–2.5 s` hold, plays a dual-tone start signal via `AVAudioEngine` (audible even in silent mode) with haptic feedback, and starts the stopwatch simultaneously.
  - **Frame-by-frame sprint video analysis (`SprintVideoAnalyzer`, `SprintVideoMeasurementSection` built on `VideoFrameScrubber` and `VideoFrameScrubberSection`):** pick a video (`PhotosUI`), step `-5 / -1 / +1 / +5` frames or scrub slider, mark start frame, optional intermediate split frames (with custom meter marks), and finish frame, validate marker order, and compute total/segment times and speeds automatically into `SprintRecord`.
  - Inline manual sprint entry (`SprintManualMeasurementSection`) with live segment preview and detailed run view/editor (`SprintDetailView`).
  - Automatic average and segment speed computation (`m/s`, `km/h`), peak segment highlighting, per-distance PR badges, and distance filtering.
  - **Run analytics (`SprintAnalytics`, `SprintDetailView`):** segment breakdown table, `Swift Charts` velocity profile (`m/s` vs. distance `m` with reference run overlay), and comparison against PR or any other run at the same distance.

### 2.4. Status, Progress, Athlete Profile, Apple Health, and Local Backup (`StatusView`, `ProgressDashboardView`, `ProfileView`, `AthleteProfileSection`, `BackupMenuButton`)
- **Purpose:** unified athlete readiness overview, progress analytics, centralized history, local Apple Health sync, and file-based backup.
- **Implemented capabilities:**
  - Initial `Стан` (`StatusView`) dashboard summarizing 7-day activity, a 7-day `Swift Charts` athlete readiness & sleep diagram (`AthleteReadinessChartCard`, combining Apple Health sleep duration/stages, HRV `SDNN`, and resting heart rate with CMJ `CNS` readiness and acute training load balance), `CNS` readiness, `EUR`, jump & sprint PR grids, and latest records.
  - Period filtering (`Тиждень`, `Місяць`, `3 місяці`, `Весь час`) with activity counters (workouts, jumps, sprints) in `ProgressDashboardView`.
  - `Swift Charts` trend graphs for strength workouts (total tonnage and per-exercise progress), jumps (`Висота (см)`, `Потужність (Вт)`, plus `RSI` for `RSIMeasurableJump`), and sprints (by distance; time vs. speed toggle), plus unified categorized history (`HistoryCategory`).
  - **Athlete profile (`AthleteProfile`, `ProfileView`, `AthleteProfileSection`):** stores name, height (`cm`), and body weight (`kg`), computes `BMI`, and supplies body weight for Sayers jump power calculations; accessible from the top-right toolbar icon on every tab.
  - **Apple Health integration (`HealthKitService`, `AppleHealthStoreAdapter`, `HealthKitOnboardingSheet`):** first-launch onboarding, automatic height/weight sync from local Apple Health storage (with full manual fallback), write-back of profile updates, and duplicate-safe `HKWorkout` export with configurable `WorkoutHealthActivityType`.
  - **Local backup (`LocalBackupService`, `AutoBackupService`, `BackupMenuButton`, `BackupExportDocument`):** full offline export and import of all app entities (profile, `CustomExercise`, templates, workouts, jumps, sprints) in **JSON** and **CSV** formats via `Files` (`.fileExporter` / `.fileImporter`) or `ShareLink`, duplicate-safe import, and weekly local JSON auto-backups in `Documents/Backups` (rotating the latest 5 files).

### 2.5. Offline Training Assistant (`TrainingAssistantView`, `TrainingAssistantService`, `FoundationModelsAssistantEngine`, `DeterministicTrainingAssistantEngine`)
- **Purpose:** strictly on-device Ukrainian coaching chatbot that analyzes local workout, vertical jump, and sprint history, recommends foundational exercises, suggests complementary exercises for an active session, and generates complete workout plans saved as standard `Template` records.
- **Implemented capabilities:**
  - Accessible from both `Стан` (`StatusView`) and `Тренування` (`AddWorkoutView`), with live read access to local `WorkoutRecord`, `JumpRecord` (CNS readiness, `EUR`, `RSI`), `SprintRecord`, `CustomExercise`, `AthleteProfile`, and active workout `draftExercises`.
  - **100% on-device execution:** uses Apple `FoundationModels` (`SystemLanguageModel` / `LanguageModelSession` with `@Generable` structured outputs via `if #available(iOS 26.0, *)` while preserving the `iOS 17.0` deployment target) when Apple Intelligence is available on device, and seamlessly falls back to `DeterministicTrainingAssistantEngine` powered by `ExerciseCatalog` and local training analytics on unsupported devices.
  - Analyzes prompt intent (`AssistantPromptAnalyzer` / `AssistantPromptIntent`) before generation so full workout plans/templates (`AssistantWorkoutPlan`) are created strictly when explicitly requested, while general questions, readiness checks, and exercise queries return focused answers without unwanted template cards. Saves generated workout plans directly as standard SwiftData `Template` entities (`savePlanAsTemplate`) with cloned `Exercise` records and historical working-weight prefill, and supports 1-tap insertion of suggested exercises or generated plans into the active workout builder.

### 2.6. Apple Watch Companion & Standalone App (`TrainingAppWatch/`, `PhoneWatchWorkoutSyncService`)
- **Purpose:** wrist-based view of the active strength workout with live elapsed timer and bidirectional set-completion syncing with the iPhone via local `WatchConnectivity`.
- **Implemented capabilities:**
  - Displays the active workout title, live elapsed timer, overall set/exercise progress bar, and per-exercise set prescriptions (`WatchActiveWorkoutView`, `WatchExerciseSetsView`).
  - Marking individual sets or an entire exercise completed on Apple Watch triggers wrist haptics and syncs immediately (or via queued local `transferUserInfo` when iPhone is locked) to `AddWorkoutView` on iPhone; edits and checkbox toggles on iPhone update the Watch automatically.
  - Supports a standalone quick-workout checklist on Apple Watch (`WKRunsIndependentlyOfCompanionApp = YES`) when training without the iPhone nearby.

## 3. Non-Functional Requirements and Data Guarantees
- **Localization:** Ukrainian user interface accepting both comma (`,`) and dot (`.`) decimal separators. *(Ukrainian + English interface with extensible multi-language architecture: Planned — Stage 12.)*
- **Offline and privacy:** fully functional without internet access (including Airplane Mode). Zero network requests, backend servers, user accounts, or `CloudKit`: all records, profile data, built-in exercises, and custom exercises stay strictly on device.
- **Data durability:** SwiftData persistence with non-destructive lightweight schema migrations; single local `AthleteProfile`.
- **Backup and ecosystem:** local file export/import only (JSON/CSV via `Files` / Share sheet) without cloud servers; Apple Health (`HealthKit`) used strictly as local on-device iOS storage.
- **Code quality:** `Swift 5` with default `@MainActor` isolation, shared services (`SprintStopwatch`, `VideoFrameScrubber`, `VideoFrameScrubberSection`), 0 compiler warnings, and unit tests covering business logic and schema migrations.
