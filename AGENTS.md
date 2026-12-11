# AGENTS.md

Guidelines and project conventions for **Training tracker** (`PET.Training-tracker`).

## 1. Project Overview & Architecture

- **Platform & Stack:** iOS app built with **SwiftUI**, **SwiftData**, **Swift Charts**, **AVFoundation**, and **PhotosUI**.
- **Target & Settings:**
  - Target: `Training tracker` (Bundle ID: `PET.Training-tracker`)
  - Test target: `Training trackerTests` (Swift Testing)
  - Deployment target: `IPHONEOS_DEPLOYMENT_TARGET = $(RECOMMENDED_IPHONEOS_DEPLOYMENT_TARGET)` (evaluated `17.0`+)
  - `GENERATE_INFOPLIST_FILE = YES` (`INFOPLIST_FILE` is empty — add privacy/Info.plist keys via Xcode build settings / `AddInfoPlist`, never a manual `Info.plist`)
  - Xcode synchronized root groups (`PBXFileSystemSynchronizedRootGroup`) are used: new `.swift` files created inside `Training tracker/` are compiled automatically.

### Folder Layout

Keep files separated by responsibility under `Training tracker/`:

- `App/` — App entry point (`Training_trackerApp.swift`) and `Assets.xcassets`.
- `Models/` — SwiftData `@Model` classes and domain enums (`WorkoutRecord`, `Exercise`, `Template`, `JumpRecord`, `SprintRecord`, `AthleteProfile`).
- `Services/` — `@Observable` stateful services, timers, audio/video pipelines, and pure analytics helpers (`SprintStopwatch`, `SprintAudioStarter`, `JumpVideoAnalyzer`, `JumpAnalytics`).
- `Views/` — SwiftUI screens and reusable view sections (`MainTabView`, `AddWorkoutView`, `AddTemplateView`, `AddJumpRecordView`, `EditJumpRecordView`, `JumpVideoMeasurementSection`, `SprintView`, `ManualSprintView`, `SprintDetailView`, `ProgressDashboardView`).

## 2. SwiftData Rules (Critical)

- **Schema migration safety:** Every new property added to an existing `@Model` class **must** be `Optional` or have a **property-level default value** at declaration (e.g., `var name: String = "Тренування"`), not only in `init`. Missing defaults break lightweight migration on existing simulator/device `default.store` databases (`NSCocoaErrorDomain Code=134110`).
- **Preserve existing schema names:** Do not rename persisted `@Model` properties or `Codable` enum `rawValue`s (e.g., keep `JumpType.contermovementJump` and `Template.execrcises`) unless writing an explicit `SchemaMigrationPlan`.
- **Register all models:** Any new `@Model` type must be added to `.modelContainer(for: [...])` in `Training_trackerApp.swift` and in SwiftUI `#Preview` blocks.
- **Clone template exercises:** When creating a `WorkoutRecord` from a `Template`, copy each `Exercise` into a new `Exercise` instance so deleting a workout does not cascade-delete template exercises.
- **Explicit saves:** Call `try? modelContext.save()` after inserts, edits, and deletes so data persists reliably.

## 3. Swift Concurrency & Compiler Settings

The target builds with:
- `SWIFT_VERSION = 5.0`
- `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`
- `SWIFT_APPROACHABLE_CONCURRENCY = YES`
- `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`

Follow these rules to avoid compiler errors and warnings:
- **Delegate callbacks:** Methods conforming to non-isolated Objective-C protocols (such as `AVSpeechSynthesizerDelegate`) must be marked `nonisolated` and hop to `@MainActor` (`Task { @MainActor in ... }`) before mutating `@MainActor` state.
- **`@Sendable` closures:** Do not reference `@MainActor`-isolated properties directly inside `@Sendable` view closures (e.g., `PhotosPicker` label); capture a local `let` value beforehand.
- **Explicit imports:** Because `MEMBER_IMPORT_VISIBILITY = YES` is enabled, import every module whose APIs you use (`Foundation`, `SwiftData`, `SwiftUI`, `Charts`, `AVFoundation`, `PhotosUI`, etc.).

## 4. UI, Localization & Domain Conventions

- **Ukrainian UI:** All visible text, navigation titles, buttons, alerts, placeholders, chart labels, and `NS*UsageDescription` strings must be written in **Ukrainian**.
- **Locale-safe decimal input:** Always parse user-entered decimals via `SprintStopwatch.parseDecimal(_:)` so both `,` and `.` decimal separators work on Ukrainian keyboards.
- **Navigation structure:** `MainTabView` hosts the 4 primary tabs (`Тренування`, `Стрибки`, `Спринти`, `Прогрес`). Inside each tab's `NavigationStack`, keep a single root container (e.g., `List` or `VStack`).
- **Keep existing workouts intact:** Do not break existing workout creation, templates, or history deletion flows when modifying shared models or navigation.

## 5. Verification & Git Workflow

- **Tests after every change:** After every new fix, bug resolution, or feature change, write or update unit tests in `Training trackerTests/` verifying the updated functionality and bug behavior, and run `RunAllTests` (`Training trackerTests` scheme) until all tests pass — **unless the user explicitly specifies that tests are not needed**.
- **Build check:** After any code change, build the project (using Xcode's `BuildProject` + `GetBuildLog` or `xcodebuild`) and ensure **0 errors and 0 warnings**.
- **Runtime sanity check:** After SwiftData model or navigation changes, launch the app on Simulator and verify the console has no CoreData/SwiftData migration or UIKit hierarchy errors.
- **Safe commits:** Check `git status` before committing and commit only files belonging to your task (`git commit --only -m "..." -- <paths>`) so unrelated work-in-progress files are never mixed or reverted.
