# AGENTS.md

Core rules for AI agents working on **TrainingApp** (`Training tracker` / `PET.Training-tracker`).

Docs (read only the needed file/section):
- `spec.md` — product & functional spec.
- `plan.md` — staged plan & task workflow.
- `context.md` — full file map, architecture decisions & nuances.
- `progress.md` — implementation status, commits & tech debt.

## 1. Stack, Build & Layout
- **Stack:** iOS `17.0+`, SwiftUI, SwiftData, Swift Charts, HealthKit, AVFoundation, PhotosUI, UniformTypeIdentifiers, Swift Testing (`TrainingAppTests`).
- **Info.plist / Entitlements:** `GENERATE_INFOPLIST_FILE = YES`. Add `NS*UsageDescription` via build settings (`INFOPLIST_KEY_NS*`), never create a manual `Info.plist`. HealthKit is enabled in `TrainingApp/TrainingApp.entitlements`.
- **Synced groups:** `PBXFileSystemSynchronizedRootGroup` auto-includes new `.swift`/`.json` files under `TrainingApp/` in the target.
- **Layout (`TrainingApp/`, one type per file — see `context.md` for full file list):**
  - `App/` — entry point (`Training_trackerApp.swift`), `Assets.xcassets`, `BuiltInExercises.json`.
  - `Models/Entities/` — SwiftData `@Model` classes (`Jumps/` for concrete jump structs).
  - `Models/DTOs/` — backup, draft, anthropometry & analytics/chart value types.
  - `Models/Enums/` — all app enums.
  - `Models/Interfaces/` — domain & storage protocols.
  - `Services/` — `Analytics/`, `Jump/`, `Sprint/`, `Video/`, `Workout/`, `HealthKit/`, `Backup/`.
  - `Views/` — `Add/`, `Edit/`, `Components/`, `Screens/`.

## 2. SwiftData Rules
- **Lightweight migration:** every new property on an existing `@Model` must be `Optional` (`= nil`) or have a default value at declaration level (not only in `init`), or migration fails (`NSCocoaErrorDomain Code=134110`).
- **Schema stability:** never rename persisted `@Model` properties or `Codable` enum `rawValue`s (specifically `JumpType.contermovementJump`, `Template.execrcises`) without an explicit `SchemaMigrationPlan`.
- **Registration:** add every new `@Model` to `.modelContainer(for: [...])` in `Training_trackerApp.swift` and `#Preview`s.
- **Template cloning:** always instantiate new `Exercise` objects when creating a `WorkoutRecord` from a `Template`.
- **Persistence:** call `try? modelContext.save()` after insert/update/delete.
- **Offline-only:** no network, backend, accounts, or CloudKit (`ModelConfiguration(cloudKitDatabase: .none)`). Built-in catalog lives in `App/BuiltInExercises.json`; HealthKit & backups (JSON/CSV + `Documents/Backups`) are local only.

## 3. Concurrency & Compiler
Settings: `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`.
- Mark Obj-C delegates (e.g. `AVSpeechSynthesizerDelegate`) and `FileDocument` types `nonisolated`; hop to `@MainActor` (`Task { @MainActor in ... }`) before mutating UI state.
- Mark static constants used as default params on `@MainActor` classes `nonisolated static let`.
- Inside `@Sendable` closures (e.g. `PhotosPicker`), capture `@MainActor` properties into local `let`s first.
- Explicitly `import` every module whose APIs or extensions are used.

## 4. UI & Domain Rules
- **Language:** all user-facing strings (UI, alerts, chart labels, built-in catalog, `NS*UsageDescription`) must be in **Ukrainian**.
- **Decimals:** parse user input via `SprintStopwatch.parseDecimal(_:)` (supports `,` and `.`).
- **Navigation:** `MainTabView` has 5 tabs (`Стан`, `Тренування`, `Стрибки`, `Спринти`, `Прогрес`; default `Стан`), global `ProfileView` opens via `.profileToolbar()`. Keep a single root container (`List` or `VStack`) per tab's `NavigationStack`.
- **Compatibility:** preserve workout logging, templates, and history edit/delete (`Прогрес`) when changing shared models or navigation.

## 5. Verification & Git
- Add/update unit tests in `TrainingAppTests/` and run the full suite after changes (unless told to skip).
- Build with **0 errors, 0 warnings** (build app target before tests if public interfaces and tests change together).
- After SwiftData or navigation changes, launch on iOS Simulator and check console for migration/UIKit hierarchy errors.
- Commit only task files: inspect `git status`, then `git commit --only -m "..." -- <paths>`.

## 6. Context Efficiency
- Locate with `grep` first (exclude `DerivedData`, `.git`), then read only needed line ranges.
- Never read full large files/logs; pipe noisy outputs (e.g. `xcodebuild`) through `tail` or error/warning filters.
- Do not re-read files or ranges already loaded in the current session.
