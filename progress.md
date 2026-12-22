# Прогрес проєкту: Training tracker

Оновлено: 2026-12-22

## Поточний статус
Проєкт перебуває на **Етапі 3 (Пріоритетні фічі)**: завершено **Етап 3.1 (Модуль «Тренування»)**, **Етап 3.2 (Аналітика стрибків і спринтів)**, **Етап 3.3 (UX тренувань, офлайн JSON-база вправ і поліморфна архітектура стрибків та `RSI`)** та **Етап 3.4 (Спільний таймер і покадровий відеоаналіз для спринтів)**. Усі 4 вкладки (`Тренування`, `Стрибки`, `Спринти`, `Прогрес`), 7 моделей SwiftData (із легкими міграціями `AthleteProfile`, `SprintRecord.splitDistances`, `CustomExercise` та `JumpRecord.typeIdentifier`), спільні сервіси (`SprintStopwatch`, `VideoFrameScrubber`) та юніт-тести (`37/37 passed`, `0 errors, 0 warnings`) стабільно працюють у гілці `develop` і перевірені на симуляторі.

## Що вже зроблено (ключові коміти)
- `edda098`, `235fe86` — базовий MVP (тренування, стрибки, списки).
- `d6c6637` — оновлено `JumpRecord`, додано `SprintRecord` та `AthleteProfile`.
- `6794da8` — реалізовано сервіси `SprintStopwatch` та `SprintAudioStarter`.
- `c22b643`, `f56f093` — додано UI спринтів (`SprintView`, `ManualSprintView`, `SprintDetailView`) та вкладку у `MainTabView`.
- `304c339` — виправлено міграцію SwiftData та реалізовано шаблони тренувань.
- `d2b5937` — додано 3 режими вимірювання стрибків, покадровий відеоаналіз та `JumpAnalytics` (ЦНС, PR, Sayers).
- `5e6cd9c` — додано `ProgressDashboardView` зі `Swift Charts` та вкладкою «Прогрес».
- `5698736`, `aaca68f` — додано юніт-тести (`Training_trackerTests`, `JumpTests`, `SprintTests`), `AGENTS.md`, виправлено збереження ваги тіла та приховування numpad.
- `681d8e2`, `1479e74` — усі `enum` винесено в окремі файли, папки реорганізовано у `Models/Entities`, `Models/Enums` та `Views/{Add,Edit,Components,Screens}`.
- `a3ee0a1`, `154cce7` — завершено Етап 2: видалено заглушку `AddExerciseToWorkout.swift`, прибрано зайві поля з `AthleteProfile` (з тестом міграції SwiftData), додано `.gitignore` та документацію.
- `3797baf` — завершено **Етап 3.1 (Модуль «Тренування»)**: конструктор довільного списку вправ у `AddWorkoutView`, редагування збережених тренувань (`EditWorkoutView`) та шаблонів (`EditTemplateView`), відображення тоннажу в історії, графіки динаміки об'єму й робочої ваги за вправами у `ProgressDashboardView`, набір тестів `WorkoutTests`.
- `e65b8da` — завершено **Етап 3.2 (Аналітика стрибків і спринтів)**: опціональні відмітки сплітів `SprintRecord.splitDistances` із fallback на рівний поділ дистанції, сервіс `SprintAnalytics`, індекс пружності `EUR (CMJ / SJ)`, розширені тести у `SprintTests` і `JumpTests`.
- `91a5fdc`, `3dbd1fc`, `684488b` — завершено **Етап 3.3**: виправлено накладання кнопок і `Stepper`-ів у конструкторах вправ, винесено вбудовану офлайн-базу 53 вправ у JSON-ресурс бандла (`App/BuiltInExercises.json`) із локальними власними вправами `CustomExercise`, реалізовано Protocol-Oriented архітектуру видів стрибків (`Models/Interfaces/`, `Models/Jumps/`, `JumpRegistry`) і додано окрему вкладку `RSI` поруч із висотою та потужністю для стрибків, які реалізують `RSIMeasurableJump`.
- Поточний коміт — завершено **Етап 3.4 (Спільний таймер та покадровий відеоаналіз для спринтів)**: уніфіковано ручний таймер на базі `SprintStopwatch` для спринтів і часу польоту у стрибках (`AddJumpRecordView`), винесено спільний покадровий скрабер `VideoFrameScrubber` (`TransferredVideoMovie`) та UI-секцію `VideoFrameScrubberSection`, додано режим відеоаналізу забігів зі стартом, проміжними сплітами й фінішем (`SprintMeasurementMode`, `SprintVideoAnalyzer`, `SprintVideoMeasurementSection` у `SprintView`), покрито юніт-тестами (`37/37 passed`).

## Відомий техборг та відкриті баги / задачі
- Відкритих критичних багів чи дублювання сервісів таймера/відеоаналізу немає; наступним етапом залишається розширення `AthleteProfile`, локальна інтеграція з `HealthKit` та файловий бекап JSON/CSV.

## Наступні кроки
1. **Етап 3.5 — Профіль атлета, Apple Health (`HealthKit`) та бекап:** додати екран/секцію профілю (`name`, `heightCm`, `bodyWeightKg`) із безпечною легкою міграцією SwiftData, синхронізацією антропометрії та тренувань з Apple Health (`HealthKit`) і локальним експортом/імпортом даних (JSON/CSV).
2. **Етап 4 — Підготовка до фінального використання:** перевірка UX на фізичному iPhone, повна офлайн-перевірка в авіарежимі та фінальний регресійний прогін.
