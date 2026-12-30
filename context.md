# Project Context: TrainingApp (Training tracker)

> **How to use this file:** Reference map of files, models, and technical nuances — do not load in full unless needed; locate entries with `grep` and read the relevant line range. Update when adding/renaming/moving files or discovering schema/compiler gotchas. Keep build rules in `AGENTS.md` rather than duplicating them here.

## 1. Environment and Configuration
- **Repository root:** `/Users/petropastuhov/Xcode/TrainingApp/TrainingApp`
- **Xcode project:** `TrainingApp.xcodeproj`
- **Main app target:** `Training tracker` (`PET.Training-tracker`, sources in `TrainingApp/`)
- **Companion watchOS target:** `Training tracker Watch App` (`PET.Training-tracker.watchkitapp`, `watchOS 10.0+`, sources in `TrainingAppWatch/`, embedded in iOS app with `WKRunsIndependentlyOfCompanionApp = YES`)
- **Unit test target:** `Training trackerTests` (sources in `TrainingAppTests/`, Swift Testing framework)
- **Deployment target:** iOS `17.0+`, tested on iOS Simulator and physical iPhone (`iPhone Петро`, Free Apple ID Personal Team signing + Developer Mode).
- **Build & privacy configuration:**
  - `PBXFileSystemSynchronizedRootGroup` — new `.swift` files and bundle resources (`.json`) under `TrainingApp/` are compiled/bundled automatically.
  - `GENERATE_INFOPLIST_FILE = YES` — no manual `Info.plist`; Ukrainian privacy usage descriptions are defined in Xcode build settings (`INFOPLIST_KEY_NSHealthShareUsageDescription`, `INFOPLIST_KEY_NSHealthUpdateUsageDescription`, `INFOPLIST_KEY_NSPhotoLibraryUsageDescription`).
  - `TrainingApp/TrainingApp.entitlements` — enables `com.apple.developer.healthkit = true`.
  - `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`.
  - Parallel target builds are enabled; when changing public APIs in `TrainingApp` and `TrainingAppTests` together, build the app target before building tests if needed.

## 2. Codebase Structure (`TrainingApp/`)
- `App/`:
  - `Training_trackerApp.swift` — app entry point, registers the local offline SwiftData `modelContainer` (`ModelConfiguration(cloudKitDatabase: .none)`) for all persistent models and triggers `StarterDataSeeder.seedIfNeeded(in:)`.
  - `BuiltInExercises.json` — bundled offline JSON catalog of 53 foundational strength and track-and-field exercises in Ukrainian (with categories, equipment, measurement types, and search aliases).
  - `Assets.xcassets/` — app icon and `AccentColor`.
- `Models/`:
  - `Entities/`:
    - `WorkoutRecord.swift` — strength workout record (`id`, `date`, `name`, `totalWeight`, cascade `exercises`, `calculateTotalWeight(for:)` summing `Exercise.totalVolume`, `recalculateTotalWeight()`).
    - `Exercise.swift` — workout/template exercise (`id`, `exerciseName`, `weight`, `sets`, `reps`, optional `setWeights: [Double]? = nil`, `setReps: [Int]? = nil`, `equipmentRawValue: String? = nil`, `measurementTypeRawValue: String? = nil`, computed `resolvedEquipment`, `resolvedMeasurementType`, `resolvedSetWeights`, `resolvedSetReps`, `totalVolume`, `maxSetWeight`, `formattedSetsSummary`).
    - `CustomExercise.swift` — user-defined local SwiftData exercise (`id`, `name`, `category`, optional `equipmentRawValue`, `measurementTypeRawValue`, `createdAt`, `notes?`).
    - `Template.swift` — reusable workout template (`name`, cascade `execrcises`).
    - `JumpRecord.swift` — SwiftData vertical jump record (`id`, `date`, `height`, `type: JumpType`, `typeIdentifier: String? = nil`, `flightTime?`, `contactTime?`, `notes?`, `jumpDefinition: any JumpProtocol`, `rsi`, `formattedPrimaryResult`, `heightFromFlightTime`, `peakPowerWatts`).
    - `SprintRecord.swift` — sprint record (`id`, `date`, `distance`, `time`, `splits`, `splitDistances?`, `startType`, `surface`, `notes?`, speed in `m/s` and `km/h`).
    - `AthleteProfile.swift` — single local athlete profile (`id`, `name?`, `heightCm?`, `bodyWeightKg?`, `updatedAt`, `bmi`, `saveProfile(...)`, `saveBodyWeight(...)`).
    - `Jumps/` — concrete jump definitions (`SquatJump`, `CountermovementJump`, `BoxJump`, `DropJump`).
  - `DTOs/`:
    - `AthleteActivitySummary.swift` — rolling 7-day activity counts and days-since-last-session summary for `StatusView`.
    - `BackupProfileDTO.swift`, `BackupExerciseDTO.swift`, `BackupCustomExerciseDTO.swift`, `BackupTemplateDTO.swift`, `BackupWorkoutDTO.swift`, `BackupJumpDTO.swift`, `BackupSprintDTO.swift`, `TrainingBackupPayload.swift`, `BackupImportSummary.swift` — `Codable` backup payload and import summary models.
    - `CatalogExerciseItem.swift` — `Codable` catalog entry decoded from `BuiltInExercises.json` or constructed from `CustomExercise`.
    - `WorkoutDraftSet.swift` — single set draft (`weightInput`, `reps`, `isCompleted`, decimal weight parsing).
    - `WorkoutDraftExercise.swift` — exercise draft with `equipment`, `measurementType`, `setDrafts: [WorkoutDraftSet]`, cascading weight updates, history prefill (`from(template:history:)`, `from(repeatingWorkout:history:)`, `prefilledSetDrafts`), and `makeExercise()`.
    - `ExerciseProgressPoint.swift` — chronological exercise progression data point for `Swift Charts`.
    - `CNSReadinessSummary.swift`, `EURSummary.swift` — jump readiness and elasticity summaries.
    - `SprintSplitSegment.swift`, `SprintSegmentDelta.swift`, `SprintComparisonResult.swift`, `SprintDraftSplit.swift`, `SprintVelocityChartPoint.swift` — sprint split and velocity analytics models.
    - `HealthKitAnthropometrySnapshot.swift` — latest height (`cm`) and body weight (`kg`) snapshot from Apple Health.
    - `DailyHealthRecoveryMetrics.swift`, `HealthKitRecoverySnapshot.swift`, `DailyReadinessPoint.swift`, `AthleteReadinessAssessment.swift` — Apple Health daily sleep/HRV/resting-HR recovery snapshots and 7-day athlete readiness assessment models.
    - `AssistantContextSnapshot.swift`, `AssistantRecommendedExercise.swift`, `AssistantWorkoutPlan.swift`, `AssistantResponseDraft.swift`, `AssistantChatMessage.swift` — value snapshots, recommended exercises, workout plans, and chat message DTOs for the offline training assistant.
    - `WatchWorkoutSetItem.swift`, `WatchWorkoutExerciseItem.swift`, `WatchActiveWorkoutSnapshot.swift`, `WatchWorkoutCommand.swift` — `Codable` wire payloads for bidirectional iPhone ↔ Apple Watch active-workout and set-completion sync.
  - `Enums/`:
    - `AppTab.swift`, `HistoryCategory.swift`, `ExerciseCategory.swift`, `EquipmentType.swift`, `ExerciseMeasurementType.swift`, `JumpType.swift`, `JumpMeasurementMode.swift`, `JumpChartMetric.swift`, `EURInterpretationLevel.swift`, `SprintMeasurementMode.swift`, `SprintStartType.swift`, `SprintSurface.swift`, `SprintStopwatchState.swift`, `SprintAudioPhase.swift`, `SprintChartMetric.swift`, `WorkoutChartMetric.swift`, `WorkoutHealthActivityType.swift`, `ProgressPeriod.swift`, `CNSReadinessLevel.swift`, `AthleteReadinessLevel.swift`, `ReadinessChartMode.swift`, `BodyWeightSaveOutcome.swift`, `AthleteProfileSaveOutcome.swift`, `BackupExportFormat.swift`, `AssistantMessageRole.swift`, `AssistantBackendMode.swift`, `AssistantWorkoutFocus.swift`, `AssistantQuickPrompt.swift`, `AssistantPromptIntent.swift`, `TrainingAssistantError.swift`, `WatchWorkoutCommandKind.swift`.
  - `Interfaces/`:
    - `JumpProtocol.swift`, `GroundContactJump.swift`, `RSIMeasurableJump.swift`, `HealthKitStoreProtocol.swift`, `TrainingAssistantEngineProtocol.swift`, `WatchConnectivityTransportProtocol.swift`.
- `Services/`:
  - `Analytics/` — `StatusAnalytics`, `WorkoutAnalytics`, `JumpAnalytics`, `SprintAnalytics`.
  - `Assistant/` — `TrainingAssistantService`, `AssistantPromptAnalyzer`, `FoundationModelsAssistantEngine`, `FoundationModelAssistantPayload`, `FoundationModelExerciseSpec`, `DeterministicTrainingAssistantEngine`.
  - `Jump/` — `JumpRegistry`, `JumpVideoAnalyzer`.
  - `Sprint/` — `SprintStopwatch`, `SprintAudioStarter`, `SprintVideoAnalyzer`.
  - `Video/` — `TransferredVideoMovie`, `VideoFrameScrubber`.
  - `Workout/` — `ExerciseCatalog`, `StarterDataSeeder`, `ActiveWorkoutTracker`.
  - `Watch/` — `AppleWatchConnectivityTransport`, `PhoneWatchWorkoutSyncService`.
  - `HealthKit/` — `AppleHealthStoreAdapter`, `HealthKitService`.
  - `Backup/` — `AutoBackupService`, `BackupExportDocument`, `LocalBackupService`.
- `Views/`:
  - `Add/` — `AddWorkoutView`, `AddTemplateView`, `AddJumpRecordView`.
  - `Edit/` — `EditWorkoutView`, `EditTemplateView`, `EditJumpRecordView`, `SprintDetailView`.
  - `Components/` — `DraftExerciseEditorRow`, `ExerciseBuilderSectionContent`, `ExerciseCatalogPickerView`, `VideoFrameScrubberSection`, `JumpVideoMeasurementSection`, `SprintManualMeasurementSection`, `SprintVideoMeasurementSection`, `AthleteProfileSection`, `ProfileToolbarModifier`, `HealthKitOnboardingSheet`, `AthleteReadinessChartCard`, `CNSReadinessCard`, `EURSummaryCard`, `JumpPersonalRecordsGrid`, `SprintPersonalRecordsGrid`, `WorkoutHistoryRow`, `JumpHistoryRow`, `SprintHistoryRow`, `BackupMenuButton`, `AssistantMessageBubbleView`, `AssistantPlanCardView`.
  - `Screens/` — `MainTabView`, `StatusView`, `ProfileView`, `SprintView`, `ProgressDashboardView`, `TrainingAssistantView`.
- `TrainingAppTests/`:
  - `Training_trackerTests.swift`, `WorkoutTests.swift`, `JumpTests.swift`, `SprintTests.swift`, `ProfileHealthAndBackupTests.swift`, `TrainingAssistantTests.swift`, `WatchWorkoutSyncTests.swift`.
- `TrainingAppWatch/` (`watchOS 10.0+`):
  - `App/` — `TrainingTrackerWatchApp.swift`, `Assets.xcassets/`.
  - `Models/` — `WatchWorkoutCommandKind.swift`, `WatchWorkoutSetItem.swift`, `WatchWorkoutExerciseItem.swift`, `WatchActiveWorkoutSnapshot.swift`, `WatchWorkoutCommand.swift`.
  - `Services/` — `WatchSessionClient.swift`, `WatchWorkoutStore.swift`.
  - `Views/` — `WatchActiveWorkoutView.swift`, `WatchExerciseSetsView.swift`.

## 3. Schema Nuances, UI Conventions, and Technical Notes
- **Historical SwiftData identifiers:** `JumpType.contermovementJump` and `Template.execrcises` contain historical typos that must not be renamed without a `SchemaMigrationPlan` to preserve compatibility with existing SQLite stores.
- **Ordered per-set arrays and optional raw-value columns in SwiftData:**
  - `@Relationship` collections in SwiftData map to unordered Core Data sets, whereas primitive array attributes preserve element order. Individual sets are therefore stored on `Exercise` as optional `setWeights: [Double]? = nil` and `setReps: [Int]? = nil`.
  - New enum metadata on existing `@Model` entities (`equipmentRawValue: String? = nil`, `measurementTypeRawValue: String? = nil`) is stored as nullable `String?` columns with computed typed accessors so SQLite lightweight migration always succeeds without `NSCocoaErrorDomain Code=134110`.
- **Protocol-oriented jump system:** `JumpRegistry` resolves `JumpRecord.typeIdentifier` (or legacy `JumpType.rawValue`) to `any JumpProtocol`; ground contact and `RSI` capabilities are queried via `GroundContactJump` and `RSIMeasurableJump`.
- **Shared timer & frame scrubber:** `SprintStopwatch` drives both sprint timing and jump flight-time capture; `VideoFrameScrubber` + `VideoFrameScrubberSection` share `PhotosPickerItem` loading (`import PhotosUI` + `import SwiftUI` required together under `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`) and `AVAssetImageGenerator` frame stepping.
- **`BackupExportDocument` actor isolation:** marked `nonisolated` under `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` to satisfy SwiftUI `FileDocument` requirements cleanly.
- **Buttons and `Stepper` controls inside `List`/`Form`:** interactive buttons inside list rows always specify explicit `.buttonStyle(.bordered)` / `.buttonStyle(.borderedProminent)` / `.buttonStyle(.borderless)` so `List` cells do not hijack tap gestures.
- **Offline-only guarantee:** zero networking (`URLSession` / `CloudKit` absent; `cloudKitDatabase: .none` everywhere). All backups are local JSON/CSV files plus weekly JSON auto-backups (created at most every 7 days, retaining the latest 5 files) via `AutoBackupService` in `Documents/Backups`.
