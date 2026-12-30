# Development Plan: TrainingApp (Training tracker)

> **How to use this file:** Read only the active stage (`Current`). Mark completed tasks `[x]`. When a stage finishes, record its commit hash and test count in `progress.md` and collapse the stage here into a 1-line summary under **Completed Stages** to keep context lean.

## Completed Stages (Summary — see `progress.md` for commits)
- **Stage 1. Baseline Implementation** — Core models, initial 4-tab `MainTabView`, `SprintStopwatch`, `SprintAudioStarter`, `JumpVideoAnalyzer`, `JumpAnalytics`, initial unit tests.
- **Stage 2. Stabilization & Audit** — Reorganized `Models/` & `Views/`, removed stub, cleaned `AthleteProfile` migration, updated `.gitignore`/docs (`18/18 passed`).
- **Stage 3 (3.1–3.5). Core Features** — Multi-exercise builder & edit views, sprint split/velocity analytics & `EUR`, bundled 53-exercise `BuiltInExercises.json` + local `CustomExercise`, protocol-oriented `JumpProtocol` / `RSIMeasurableJump` / `JumpRegistry`, shared `SprintStopwatch` & `VideoFrameScrubber`, sprint video timing, `AthleteProfile`, `HealthKit`, local JSON/CSV backup (`45/45 passed`).
- **Stage 5 (5.1–5.3). HealthKit Fixes, Navigation & Builder Overhaul** — `HealthKit` privacy keys + onboarding + post-workout export, 5-tab nav starting on `Стан` (`StatusView`), modal `ProfileView` via `.profileToolbar()`, centralized history & `AutoBackupService` (weekly JSON, max 5 files), catalog-only picker with per-set `setWeights`/`setReps` & history prefill (`55/55 passed`).
- **Stage 6. Exercise Types: Equipment & Measurement Units** — `EquipmentType` + `ExerciseMeasurementType` valid combinations, `BuiltInExercises.json`, `CustomExercise` & `Exercise` optional raw-value migration columns, equipment catalog filter, adaptive set inputs, weighted-only tonnage, unit-aware progress charts, JSON/CSV backup (`58/58 passed`).
- **Stage 7. Offline Training Assistant (Chatbot)** — 100% on-device Ukrainian coaching chat (`TrainingAssistantView`, `TrainingAssistantService`) using Apple `FoundationModels` (`iOS 26+`) with deterministic `ExerciseCatalog` fallback, session complementation, and `Template` plan saving (`63/63 passed`).
- **Stage 8. Active Workout Session, Set UX & Apple Health Refinements** — Cascading per-set weight updates, workout-level tonnage only, live `ActiveWorkoutTracker` timer + Apple Health live workout builder, configurable `WorkoutHealthActivityType`, set completion checkboxes & completed-row highlight, scrollable `HealthKitOnboardingSheet` (`63/63 passed`).
- **Stage 9. Status Dashboard: Readiness Chart, Sleep & Recovery (`a27afb8`, `776a199`)** — Apple Health sleep (`sleepAnalysis` with interval deduplication), HRV (`SDNN`), and resting HR sync, post-decline connection/Settings flow, `StatusAnalytics.readinessAssessment` (`0–100`), and 7-day `Swift Charts` `AthleteReadinessChartCard` on `StatusView` (`69/69 passed`).
- **Stage 10. Apple Watch Integration (`968d426`)** — Companion & standalone `watchOS 10.0+` target (`TrainingAppWatch/`), wrist workout checklist, and bidirectional local `WatchConnectivity` sync with `AddWorkoutView` (`68/68 passed`).

## Stage 4. Production Readiness (Partial)
- [ ] Verify live field UX on physical iPhone (silent switch behavior for voice/tone audio start, large `PhotosUI` videos in jumps and sprints, `HealthKit` permission sheet, comma decimal keyboard). Automated verification completed: build, code signing, installation, and cold launch on `iPhone Петро` (iPhone 15 Pro Max, iOS 27.2.1) with `HealthKit` entitlement and zero SwiftData migration or UIKit console errors; manual field scenarios remain.
- [x] Verify 100% offline operation (Airplane Mode): audited zero network calls and `ModelConfiguration(cloudKitDatabase: .none)` across all containers.
- [x] Run full regression test suite (`48/48 passed`, `0 errors, 0 warnings`) and simulator launch checks.

## Stage 11. Workout Builder Compactness, Unified Sprint Input, and Assistant Prompt Analysis (Completed)
- [x] **Inline manual sprint mode (`SprintMeasurementMode`):** moved manual sprint entry into the 3-mode `SprintMeasurementMode` segmented picker (`Ручний` / `Секундомір` / `Відео`) via `SprintManualMeasurementSection` inside `SprintView`, removing the separate toolbar modal (`ManualSprintView`) to match `AddJumpRecordView`.
- [x] **Assistant prompt intent analysis:** added `AssistantPromptIntent` and `AssistantPromptAnalyzer` before generation in both `FoundationModelsAssistantEngine` and `DeterministicTrainingAssistantEngine` so `AssistantWorkoutPlan` templates are returned strictly for explicit `.workoutPlan` requests (`70/70 passed`).
- [x] **Remove previous-exercise chips from exercise builder:** removed the horizontal `quickSuggestions` chip row from `ExerciseBuilderSectionContent`.
- [x] **Rename exercise picker button:** changed `"Обрати вправу з бази"` to `"Обрати вправу"` in `ExerciseBuilderSectionContent`, `DraftExerciseEditorRow`, and validation messages.
- [x] **Merge `"Нове тренування"` and `"Додати вправу"` sections:** combined workout title input and `ExerciseBuilderSectionContent` into a single `"Нове тренування"` section in `AddWorkoutView`.
- [x] **Compact repeat-workout and add-template controls:** compacted `templatesSection` in `AddWorkoutView` into a 2-row layout with inline template edit/delete buttons and compact horizontal `"Повторити"`, `"+ Шаблон"`, and `"План"` controls.

## Stage 12. Multi-Language Interface (Ukrainian, English, and Extensible Localization)
- [ ] **Extensible localization architecture (`uk` + `en` + future languages):** support both **Ukrainian** and **English** across the entire UI (with system locale support, optional in-app language switcher, and String Catalog / localization table structure that allows adding new languages without changing view or service code).
- [ ] **Schema-safe localized labels and exercise catalog:** localize enum display titles, alerts, chart axes, assistant replies, and built-in exercise catalog names/aliases while preserving persisted SwiftData `@Model` fields and `Codable` `rawValue`s for backward compatibility.

## Task Workflow
1. Cross-check requirements against `spec.md` and rules in `AGENTS.md`.
2. Implement changes across `Models/`, `Services/`, and `Views/`.
3. Add or update unit tests in `TrainingAppTests/`.
4. Build the project (`0 errors, 0 warnings`) and run all tests.
5. Verify simulator launch whenever SwiftData models or navigation change.
6. Check `git status` and commit only task-relevant files (`git commit --only -m "..." -- <paths>`).
