# Development Plan: TrainingApp (Training tracker)

> **How to use this file:** Read only the active stage (`Current`). Mark completed tasks `[x]`. When a stage finishes, record its commit hash and test count in `progress.md` and collapse the stage here into a 1-line summary under **Completed Stages** to keep context lean.

## Completed Stages (Summary — see `progress.md` for commits)
- **Stage 1. Baseline Implementation** — Core models, initial 4-tab `MainTabView`, `SprintStopwatch`, `SprintAudioStarter`, `JumpVideoAnalyzer`, `JumpAnalytics`, initial unit tests.
- **Stage 2. Stabilization & Audit** — Reorganized `Models/` & `Views/`, removed stub, cleaned `AthleteProfile` migration, updated `.gitignore`/docs (`18/18 passed`).
- **Stage 3 (3.1–3.5). Core Features** — Multi-exercise builder & edit views, sprint split/velocity analytics & `EUR`, bundled 53-exercise `BuiltInExercises.json` + local `CustomExercise`, protocol-oriented `JumpProtocol` / `RSIMeasurableJump` / `JumpRegistry`, shared `SprintStopwatch` & `VideoFrameScrubber`, sprint video timing, `AthleteProfile`, `HealthKit`, local JSON/CSV backup (`45/45 passed`).
- **Stage 5 (5.1–5.3). HealthKit Fixes, Navigation & Builder Overhaul** — `HealthKit` privacy keys + onboarding + post-workout export, 5-tab nav starting on `Стан` (`StatusView`), modal `ProfileView` via `.profileToolbar()`, centralized history & `AutoBackupService` (weekly JSON, max 5 files), catalog-only picker with per-set `setWeights`/`setReps` & history prefill (`55/55 passed`).

## Stage 4. Production Readiness (Partial)
- [ ] Verify live field UX on physical iPhone (silent switch behavior for voice/tone audio start, large `PhotosUI` videos in jumps and sprints, `HealthKit` permission sheet, comma decimal keyboard). Automated verification completed: build, code signing, installation, and cold launch on `iPhone Петро` (iPhone 15 Pro Max, iOS 27.2.1) with `HealthKit` entitlement and zero SwiftData migration or UIKit console errors; manual field scenarios remain.
- [x] Verify 100% offline operation (Airplane Mode): audited zero network calls and `ModelConfiguration(cloudKitDatabase: .none)` across all containers.
- [x] Run full regression test suite (`48/48 passed`, `0 errors, 0 warnings`) and simulator launch checks.

## Stage 6. Exercise Types: Equipment and Measurement Units (Completed)
- [x] Added **equipment type** (`EquipmentType`: barbell, dumbbells, kettlebell, machine, cable/crossover, bodyweight, resistance band, medicine ball, sled/athletic gear) and **measurement type** (`ExerciseMeasurementType`: kg × reps, reps only, seconds/hold duration, kg × seconds, meters/distance, kg × meters) with valid combinations.
- [x] Extended `BuiltInExercises.json` / `CatalogExerciseItem`, `CustomExercise`, and `Exercise` with new fields (`Optional` raw-value columns for lightweight SwiftData migration), and added an equipment filter in `ExerciseCatalogPickerView`.
- [x] Adapted set input UI (`ExerciseBuilderSectionContent`, `DraftExerciseEditorRow`) to each measurement type, calculated tonnage strictly for weighted exercises, updated progress charts (`ProgressDashboardView`), JSON/CSV backups (`LocalBackupService`), and unit tests (`58/58 passed`).

## Stage 7. Offline Training Assistant (Chatbot) (Completed)
- [x] On-device chat assistant (`TrainingAssistantView`, `TrainingAssistantService`) with read access to local workout, jump (`CNS`, `EUR`, `RSI`), sprint, and custom-exercise history that recommends foundational exercises, suggests additions to an active session, and generates workout plans/templates automatically.
- [x] Strictly on-device (no network or servers): integrated Apple `FoundationModels` (`SystemLanguageModel` / `LanguageModelSession` with `@Generable` structured payloads via `if #available(iOS 26.0, *)` while keeping deployment target `17.0`) with deterministic rule/heuristic fallback (`DeterministicTrainingAssistantEngine`) based on `ExerciseCatalog` for unsupported devices (`63/63 passed`).
- [x] Save generated workout plans as standard `Template` records (`savePlanAsTemplate`) and load plans/exercises directly into the workout builder.

## Stage 8. Active Workout Session, Set UX, and Apple Health Refinements
- [ ] **Cascading weight updates across sets:** changing weight in any set (e.g., set 2) automatically updates the weight in all subsequent sets of that exercise.
- [ ] **Workout-level tonnage only:** remove per-exercise tonnage labels during active workout editing, keeping only overall workout tonnage.
- [ ] **Active workout timer + Apple Health session:** allow starting an active workout timer alongside an Apple Health workout session (defaulting to `functionalStrengthTraining` or user-selected activity type).
- [ ] **Configurable Apple Health workout activity type:** allow choosing the `HKWorkoutActivityType` (`WorkoutHealthActivityType`) used when recording workouts to Apple Health.
- [ ] **Set completion checkboxes and completed-exercise highlight:** add completion checkboxes next to each set and highlight the exercise card once all sets are completed.
- [ ] **Fix `HealthKitOnboardingSheet` layout:** ensure scrolling and proper `presentationDetents` so text is never clipped on first launch.

## Stage 9. Status Dashboard: Readiness Chart, Sleep, and Recovery (Apple Health)
- [ ] **Athlete readiness diagram on `StatusView`:** add a visual readiness/condition chart incorporating sleep and recovery data from Apple Health (`HealthKit`).

## Stage 10. Apple Watch Integration (watchOS App)
- [ ] **Companion watchOS app:** add a standalone/companion Apple Watch app capable of viewing the active workout and marking sets completed in sync with the iPhone.

## Task Workflow
1. Cross-check requirements against `spec.md` and rules in `AGENTS.md`.
2. Implement changes across `Models/`, `Services/`, and `Views/`.
3. Add or update unit tests in `TrainingAppTests/`.
4. Build the project (`0 errors, 0 warnings`) and run all tests.
5. Verify simulator launch whenever SwiftData models or navigation change.
6. Check `git status` and commit only task-relevant files (`git commit --only -m "..." -- <paths>`).
