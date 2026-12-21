# Прогрес проєкту: Training tracker

Оновлено: 2026-12-21

## Поточний статус
Проєкт перебуває на **Етапі 3 (Пріоритетні фічі)**: завершено **Етап 3.1 (Модуль «Тренування»)**, **Етап 3.2 (Аналітика стрибків і спринтів)** та **Етап 3.3 (UX тренувань, офлайн-база вправ і поліморфна архітектура стрибків та `RSI`)**. Усі 4 вкладки (`Тренування`, `Стрибки`, `Спринти`, `Прогрес`), 7 моделей SwiftData (із легкими міграціями `AthleteProfile`, `SprintRecord.splitDistances`, `CustomExercise` та `JumpRecord.typeIdentifier`), сервіси та юніт-тести (`35/35 passed`, `0 errors, 0 warnings`) стабільно працюють у гілці `develop` і перевірені на симуляторі.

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
- `91a5fdc` + поточний коміт — завершено **Етап 3.3**: виправлено накладання кнопок і `Stepper`-ів у конструкторах вправ (`ExerciseBuilderSectionContent`, `DraftExerciseEditorRow`), додано офлайн-базу базових вправ (`ExerciseCatalog`, `ExerciseCatalogPickerView`) і локальні власні вправи (`CustomExercise`), а також реалізовано Protocol-Oriented архітектуру видів стрибків (`Models/Interfaces/{JumpProtocol,GroundContactJump,RSIMeasurableJump}`, `Models/Jumps/{SquatJump,CountermovementJump,BoxJump,DropJump}`, `JumpRegistry`) із перевіркою за інтерфейсом та взаємовиключним виводом на екран `RSI` або висоти стрибка (`35/35` юніт-тестів).

## Відомий техборг та відкриті баги / задачі
- **Дублювання таймера та відсутність відеоаналізу спринтів:** ручний замір часу польоту в `AddJumpRecordView` використовує окремий `CFAbsoluteTime` замість спільного сервісу з `SprintStopwatch`, а покадровий аналіз відео (`JumpVideoAnalyzer`) поки доступний лише для стрибків — уніфікувати та додати відеоаналіз для спринтів в Етапі 3.4.

## Наступні кроки
1. **Етап 3.4 — Спільний таймер та відеоаналіз спринтів:** уніфікувати ручний таймер для стрибків і спринтів та додати покадровий вибір старту/сплітів/фінішу по відео для спринтів.
2. **Етап 3.5 — Профіль атлета, Apple Health (`HealthKit`) та бекап:** додати екран/секцію профілю (ім'я, зріст, вага) з синхронізацією антропометрії з Apple Health та локальний експорт/імпорт даних (JSON/CSV).
