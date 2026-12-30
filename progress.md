# Project Progress: TrainingApp (Training tracker)

> **How to use this file:** Living changelog of completed milestones, commit hashes, test counts, and open bugs. After finishing a stage, append one concise bullet under **Completed Milestones**, update **Current Status** / `Updated:` date, and keep **Next Steps** synced with `plan.md`.

Updated: 2026-12-30

## Current Status
Completed **Stage 1**, **Stage 2**, **Stage 3 (3.1–3.5)**, automated checks of **Stage 4**, **Stage 5 (5.1–5.3)**, **Stage 6**, **Stage 7**, **Stage 8**, **Stage 9**, **Stage 10**, and **Stage 11 (Workout Builder Compactness, Unified Sprint Input & Assistant Prompt Analysis)**. Both `iOS` (`17.0+`) and `watchOS` (`10.0+`) targets compile with **0 errors, 0 warnings** and pass all unit tests (**`70/70 passed`**). Next step — **Stage 12 (Multi-Language Interface: Ukrainian, English & Extensible Localization)**.

## Completed Milestones (Key Commits)
- `edda098`, `235fe86` — baseline MVP (workouts, jumps, lists).
- `d6c6637` — updated `JumpRecord`, added `SprintRecord` and `AthleteProfile`.
- `6794da8` — implemented `SprintStopwatch` and `SprintAudioStarter`.
- `c22b643`, `f56f093` — added sprint UI (`SprintView`, `ManualSprintView`, `SprintDetailView`) and tab in `MainTabView`.
- `304c339` — fixed SwiftData migration and implemented workout templates.
- `d2b5937` — added 3 jump measurement modes, frame-by-frame video analysis, and `JumpAnalytics` (CNS, PR, Sayers).
- `5e6cd9c` — added `ProgressDashboardView` with `Swift Charts`.
- `5698736`, `aaca68f` — added unit test suites (`Training_trackerTests`, `JumpTests`, `SprintTests`), `AGENTS.md`, body weight persistence fix, and numpad dismissal.
- `681d8e2`, `1479e74` — extracted all `enum` types into individual files and organized `Models/{Entities,Enums}` and `Views/{Add,Edit,Components,Screens}`.
- `a3ee0a1`, `154cce7` — completed Stage 2: removed `AddExerciseToWorkout.swift` stub, cleaned `AthleteProfile` fields with SwiftData migration test, updated `.gitignore` and docs.
- `901a7ea` — completed Stage 3.1 (multi-exercise workout builder, `EditWorkoutView`, `EditTemplateView`) and Stage 3.2 (sprint split velocity analytics, run comparison, `EUR = CMJ / SJ`).
- `91a5fdc`, `3dbd1fc`, `684488b` — completed Stage 3.3: fixed workout builder control layout, bundled 53 base exercises in `App/BuiltInExercises.json` with local `CustomExercise`, implemented protocol-oriented jump architecture (`JumpProtocol`, `RSIMeasurableJump`, `JumpRegistry`) and `RSI` chart tab.
- `fcd58bb` — completed Stage 3.4: unified `SprintStopwatch` across sprints and jumps, extracted shared `VideoFrameScrubber` and `VideoFrameScrubberSection`, added frame-by-frame sprint video analysis.
- `f19a665` — added `StarterDataSeeder` for initial workouts, template, jumps, and sprints (`39/39 passed`).
- `76d8d77`, `1f3eaf2` — completed Stage 3.5 (athlete profile, `HealthKit`, local JSON/CSV backup) and verified deployment & cold launch on physical `iPhone Петро` (`45/45 passed`).
- `e996238`, `2aea98e` — completed Stage 5.1 (Apple Health privacy keys, onboarding, post-workout export) and reorganized `Models/DTOs/` and `Services/` (`48/48 passed`).
- `6638772` — completed Stage 5.2 (5-tab navigation with `StatusView`, toolbar `ProfileView`, centralized history in `ProgressDashboardView`, `BackupMenuButton`, and `AutoBackupService`; `51/51 passed`).
- Stage 5.3 — removed free-text exercise name input in favor of catalog selection, added `WorkoutDraftSet` and per-set `setWeights`/`setReps` on `Exercise` with lightweight migration, repeat-workout menu, and automatic history prefill (`55/55 passed`).
- `ad98eb0` — completed Stage 6 (`EquipmentType` & `ExerciseMeasurementType`), Stage 7 (100% offline Ukrainian training assistant with `FoundationModels` `iOS 26+` + `DeterministicTrainingAssistantEngine` fallback and `Template` persistence), and Stage 8 (cascading set weights, workout-level tonnage only, `ActiveWorkoutTracker` live timer + Apple Health live workout session with `WorkoutHealthActivityType`, set completion checkboxes, and scrollable `HealthKitOnboardingSheet`; `63/63 passed`).
- `a27afb8`, `776a199` — completed Stage 9: added Apple Health sleep (`sleepAnalysis` with interval deduplication), HRV (`heartRateVariabilitySDNN`), resting heart rate (`restingHeartRate`) recovery sync, post-decline Health connection/redirect flow, multi-factor `StatusAnalytics.readinessAssessment` (`0–100`), and 7-day `Swift Charts` `AthleteReadinessChartCard` on `StatusView` (`69/69 passed`).
- `968d426` — completed Stage 10: added `Training tracker Watch App` (`watchOS 10.0+`, `TrainingAppWatch/`), embedded Watch bundle in iOS target, wrist workout checklist & standalone mode (`WatchActiveWorkoutView`, `WatchExerciseSetsView`, `WatchWorkoutStore`), and bidirectional local `WatchConnectivity` sync with `AddWorkoutView` (`PhoneWatchWorkoutSyncService`; `68/68 passed`).
- Stage 11 — moved manual sprint input into 3-mode `SprintMeasurementMode` (`SprintManualMeasurementSection`), added `AssistantPromptAnalyzer` (`AssistantPromptIntent`) so templates are generated strictly on explicit plan requests, removed previous-exercise chips, renamed picker button to `"Обрати вправу"`, merged `"Нове тренування"` + `"Додати вправу"`, and compacted template/repeat-workout controls in `AddWorkoutView` (`70/70 passed`).

## Known Technical Debt / Open Bugs
- No open critical bugs.

## Next Steps
1. **Stage 12 — Multi-Language Interface (`uk` + `en` + extensible) (Current):** Ukrainian and English UI + extensible localization architecture and schema-safe localized catalog/enums.
2. **Stage 4 (remaining manual check):** live field verification on physical iPhone.
