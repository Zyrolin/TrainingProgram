# Прогрес проєкту: Training tracker

Оновлено: 2026-12-22

## Поточний статус
Повністю завершено **Етап 3 (усі підпункти 3.1–3.5)** та всі автоматизовані перевірки **Етапу 4 (офлайн-аудит, збірка під фізичний iPhone із Free Apple ID + `HealthKit` entitlement та фінальний наскрізний регресійний набір тестів `45/45 passed`, `0 errors, 0 warnings`)**. Усі 4 вкладки (`Тренування`, `Стрибки`, `Спринти`, `Прогрес`), профіль атлета (`ім'я`, `зріст`, `вага`, `ІМТ`), інтеграція з Apple Здоров'ям (`HealthKit`), локальний експорт/імпорт резервних копій у JSON та CSV (включно з власними вправами `CustomExercise`) і 7 моделей SwiftData стабільно працюють у гілці `develop` та готові до щоденного використання на фізичному iPhone.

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
- `fcd58bb` — завершено **Етап 3.4 (Спільний таймер та покадровий відеоаналіз для спринтів)**: уніфіковано ручний таймер на базі `SprintStopwatch` для спринтів і часу польоту у стрибках (`AddJumpRecordView`), винесено спільний покадровий скрабер `VideoFrameScrubber` (`TransferredVideoMovie`) та UI-секцію `VideoFrameScrubberSection`, додано режим відеоаналізу забігів зі стартом, проміжних сплітів і фінішем (`SprintMeasurementMode`, `SprintVideoAnalyzer`, `SprintVideoMeasurementSection` у `SprintView`).
- `f19a665` — додано `StarterDataSeeder` із базовими стартовими записами для тренувань (3 сесії + 1 шаблон), стрибків (`CMJ`, `SJ`, `DJ` із `RSI`, `ЦНС` та `EUR`) і спринтів (`30 м` і `60 м` зі сплітами та відмітками дистанцій), покрито тестами (`39/39 passed`).
- Поточний коміт — завершено **Етап 3.5 (Профіль атлета, інтеграція з Apple Health `HealthKit` та локальний бекап JSON/CSV)** і офлайн/регресійну перевірку **Етапу 4** (`AthleteProfile` з ім'ям, зростом, вагою та ІМТ; `HealthKitService` + `AppleHealthStoreAdapter` + `AthleteProfileSection` + автозбереження тренувань у `HealthKit`; `LocalBackupService` + `LocalBackupSection` для JSON і CSV із дедуплікацією; `ProfileHealthAndBackupTests`, `45/45 passed`).

## Відомий техборг та відкриті баги / задачі
- Відкритих багів чи технічного боргу немає. Усі 45 юніт- та інтеграційних тестів проходять успішно.

## Наступні кроки
1. **Польова перевірка UX на фізичному iPhone (`iPhone Петро`):** установити збірку з Xcode на телефон і вживу протестувати аудіо-старт у беззвучному режимі, вибір реальних відео 120/240 fps із галереї, системне вікно дозволів `Apple Здоров'я` та експорт бекапу у `Файли`.
