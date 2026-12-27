# План розробки: Training tracker

## Етап 1. Базова реалізація (Завершено)
- [x] Налаштовано проєкт `Training tracker` (`SwiftUI`, `SwiftData`, `Swift Charts`, `AVFoundation`, `PhotosUI`) та ціль тестування `Training trackerTests`.
- [x] Реалізовано моделі даних: `WorkoutRecord`, `Exercise`, `Template`, `JumpRecord`, `SprintRecord`, `AthleteProfile`.
- [x] Побудовано 4-вкладкову навігацію `MainTabView` (`Тренування`, `Стрибки`, `Спринти`, `Прогрес`).
- [x] Реалізовано сервіси: `SprintStopwatch`, `SprintAudioStarter`, `JumpVideoAnalyzer`, `JumpAnalytics`.
- [x] Додано базовий набір юніт-тестів (`Training_trackerTests`, `JumpTests`, `SprintTests`).

## Етап 2. Стабілізація та аудит кодової бази (Завершено)
- [x] Організовано структуру папок: `Models/` (`Entities/`, `Enums/`) та `Views/` (`Add/`, `Edit/`, `Components/`, `Screens/`).
- [x] Видалено порожній файл-заглушку `Services/AddExerciseToWorkout.swift` (та прибрано його з індексу git).
- [x] Видалено зайві поля `name` та `totalWeight` у `AthleteProfile.swift` і перевірено безпеку легкої міграції SwiftData юніт-тестом та на симуляторі.
- [x] Приведено у порядок незакомічені зміни в git (`.gitignore` для `xcuserdata/` та `skills/`, закомічено документацію).
- [x] Перевірено збірку (`0 errors, 0 warnings`), прогнано `RunAllTests` (`18/18 passed`) і перевірено запуск на симуляторі без помилок міграції або UIKit.

## Етап 3. Пріоритетні фічі (Завершено)

### Етап 3.1. Модуль «Тренування» (Завершено)
- [x] Додано конструктор тренувань із підтримкою кількох довільних вправ та підлаштуванням чернетки з шаблону, редагування збережених тренувань (`EditWorkoutView`) і шаблонів (`EditTemplateView`), показ тоннажу в історії та графіки прогресу об'єму й робочої ваги за вправами у `ProgressDashboardView` (`WorkoutTests`).

### Етап 3.2. Аналітика стрибків і спринтів (Завершено)
- [x] Додано детальний аналіз сплітів (опціональні відмітки `splitDistances` + автоматичний рівний поділ дистанції, інтервальна й пікова швидкість), порівняння забігів однієї дистанції з PR/еталоном, графік профілю швидкості у `SprintDetailView`, індекс пружності `EUR (CMJ / SJ)` та розширені графіки стрибків у `ProgressDashboardView`.

### Етап 3.3. Виправлення UX тренувань, база вправ та поліморфна архітектура стрибків і `RSI` (Завершено)
- [x] **Виправити накладання кнопок при додаванні вправ:** усунено налізання кнопок та `Stepper`-ів одна на одну в `AddWorkoutView`, `DraftExerciseEditorRow`, `ExerciseBuilderSectionContent`, `AddTemplateView`, `EditWorkoutView` та `EditTemplateView`.
- [x] **Вбудована офлайн-база базових вправ:** винесено 53 базові силові та легкоатлетичні вправи у вшитий JSON-ресурс бандла `App/BuiltInExercises.json` (`ExerciseCatalog`, `CatalogExerciseItem`, `ExerciseCategory`, `ExerciseCatalogPickerView`) та додано локальну модель власних вправ `CustomExercise` у SwiftData (`cloudKitDatabase: .none`), покрито юніт-тестами у `WorkoutTests` та `Training_trackerTests`.
- [x] **Реалізувати розширювану протокольно-орієнтовану архітектуру всіх типів стрибків (`Models/Interfaces/`, `Models/Entities/Jumps/`):**
  - додано базовий інтерфейс `JumpProtocol` у `Models/Interfaces/`, окремі структури видів стрибків у `Models/Entities/Jumps/` (`SquatJump`, `CountermovementJump`, `BoxJump`, `DropJump`) та єдиний реєстр `JumpRegistry` у `Services/Jump/`, через який (`any JumpProtocol`) працює весь UI й аналітика;
  - збережено повну сумісність легкої міграції SwiftData у `JumpRecord` (`typeIdentifier: String? = nil` із fallback на `type.rawValue`).
- [x] **Переробити реалізацію та відображення `RSI` у стрибках через інтерфейси контакту із землею (`Models/Interfaces/`):**
  - додано інтерфейси `GroundContactJump` та `RSIMeasurableJump` (`DropJump` підписаний під них);
  - для всіх стрибків збережено відображення та вкладки `Висота (см)` і `Потужність (Вт)`, а для стрибків, які реалізують `RSIMeasurableJump` (напр. `DJ`), додатково додається вкладка `RSI` у `ProgressDashboardView` та показ `RSI` поруч із висотою й потужністю у картках `PR`, замірах та історії;
  - покрито юніт-тестами у `JumpTests.swift` (`35/35 passed`) та перевірено запуск на симуляторі.

### Етап 3.4. Спільний таймер та покадровий відеоаналіз для спринтів (Завершено)
- [x] **Уніфікувати ручний таймер для стрибків і спринтів:** винесено замір інтервалу часу («Відрив → Приземлення» у стрибках та «Старт → Спліт → Стоп» у спринтах) у спільний сервіс `SprintStopwatch` (`isRunning`, `stopAndReset(minimumInterval:at:)`, `formatPreciseSeconds(_:)`) із живим 60 fps `TimelineView`, прибравши дублювання `CFAbsoluteTimeGetCurrent()` з `AddJumpRecordView`.
- [x] **Спільний сервіс і UI покадрового відеоаналізу:** винесено завантаження відео та генерацію кадрів у спільний сервіс `VideoFrameScrubber` (`TransferredVideoMovie` + `AVAssetImageGenerator`) і перевикористовуваний UI-компонент `VideoFrameScrubberSection` (кроки `-5 / -1 / +1 / +5` кадрів, слайдер і прев'ю кадру), на які переведено `JumpVideoAnalyzer` та `JumpVideoMeasurementSection`.
- [x] **Вимірювання спринту по відео:** додано режим `SprintMeasurementMode.video` у `SprintView` (`SprintVideoAnalyzer` + `SprintVideoMeasurementSection`) із покадровим вибором старту, опціональних проміжних сплітів (і відміток у метрах) та фінішу, автоматичним розрахунком часу, швидкості й відрізків `SprintAnalytics` та збереженням у `SprintRecord` (`37/37 passed`).

### Етап 3.5. Профіль атлета, інтеграція з Apple Health (`HealthKit`) та бекап (Завершено)
- [x] **Профіль атлета (`AthleteProfile` + UI):** розширено `AthleteProfile` полями **ім'я** (`name: String? = nil`), **зріст** (`heightCm: Double? = nil`) та **вага** (`bodyWeightKg: Double? = nil`) із розрахунком `ІМТ (BMI)`, безпечною легкою міграцією SwiftData та UI-секцією `AthleteProfileSection` у `ProgressDashboardView`.
- [x] **Інтеграція з Apple Health (`HealthKit`):** реалізовано `HealthKitStoreProtocol`, `AppleHealthStoreAdapter` і `HealthKitService` для підтягування зросту й ваги з Apple Health у `AthleteProfile` (з fallback на ручне редагування), запису вимірів та експорту тренувань у `HealthKit` без дублікатів (`com.apple.developer.healthkit`; перевірено збірку й підпис на фізичний пристрій `iPhone Петро` з Free Apple ID).
- [x] **Резервне копіювання:** реалізовано локальний офлайн експорт/імпорт даних (`LocalBackupService`, `BackupExportDocument`) у форматах **JSON** та **CSV** через `Файли` (`.fileExporter` / `.fileImporter`) і меню `Поділитися` (`ShareLink`), включно з профілем, власними вправами `CustomExercise`, шаблонами, тренуваннями, стрибками й спринтами та захистом від дублікатів при повторному імпорті.
- [x] Покрито юніт-тестами в `Training trackerTests/ProfileHealthAndBackupTests.swift` кожну нову фічу, міграцію та наскрізний офлайн-сценарій (`45/45 passed`).

## Етап 4. Підготовка до фінального використання
- [ ] Перевірити живий UX на фізичному iPhone у польових умовах (беззвучний режим для аудіо-старту, робота з великими відео `PhotosUI` у стрибках і спринтах, діалог дозволів `HealthKit`, клавіатура з комою). Автоматично перевірено: збірка, підпис і встановлення на `iPhone Петро` (iPhone 15 Pro Max, iOS 27.2.1) з `HealthKit` entitlement, холодний запуск на реальній БД без помилок міграції SwiftData чи UIKit у консолі; залишаються ручні сценарії на пристрої.
- [x] Перевірити повністю офлайн-роботу (авіарежим): аудит коду підтвердив 0 мережевих запитів і `ModelConfiguration(cloudKitDatabase: .none)` у всіх контейнерах; вбудована база з 53 вправ, власні вправи, стартові дані та всі записи працюють повністю без мережі.
- [x] Провести фінальний прогін тестів (`48/48 passed`, `0 errors, 0 warnings`), наскрізний регресійний тест усіх вкладок, профілю, `HealthKit` і бекапу та перевірку запуску на симуляторі без помилок міграції чи UIKit.

## Етап 5. Виправлення Apple Health та спрощення UX (Завершено)

### Етап 5.1. Apple Health (`HealthKit`) (Завершено)
- [x] **Баг (критичний): виліт додатку під час синхронізації з Apple Health:** знайдено та усунено причину `SIGABRT` (`NSInvalidArgumentException` від `HKHealthStore.requestAuthorization` через відсутні в `project.pbxproj` ключі `INFOPLIST_KEY_NSHealthShareUsageDescription` і `INFOPLIST_KEY_NSHealthUpdateUsageDescription`), додано обидва українські описи приватності через `AddInfoPlist`, захисну валідацію `AppleHealthStoreAdapter.validateUsageDescriptions(in:)` перед Objective-C викликом, коректний інтервал завершених тренувань `resolvedWorkoutInterval` і регресійний тест на `Bundle.main.infoDictionary`.
- [x] **Онбординг при першому запуску та автосинхронізація:** додано `HealthKitOnboardingSheet` у `MainTabView`, який одноразово при першому запуску пропонує підключити Apple Здоров'я; після згоди зріст і вага підтягуються автоматично при кожному запуску та поверненні в додаток (`scenePhase == .active`), а ручні кнопки «Підтягнути» / «Записати» прибрано з `AthleteProfileSection` (залишено лише перемикач автосинхронізації та ручний режим при відмові).
- [x] **Експорт тренування після завершення:** прибрано перемикач «Зберігати в Apple Здоров'я» з форми створення тренування в `AddWorkoutView`; натомість після збереження тренування з'являється секція «Завершене тренування» з кнопкою «Експортувати тренування в Apple Здоров'я» та захистом від дублікатів (`48/48 passed`).

### Етап 5.2. Профіль, навігація та головний екран (Завершено)
- [x] **Профіль як іконка в правому верхньому куті:** винесено `AthleteProfileSection` із вкладки «Прогрес» в окремий екран загального профілю (`ProfileView`), що відкривається іконкою профілю в toolbar (`.profileToolbar()`, праворуч угорі) на всіх 5 вкладках; прибрано іконку та модальне вікно ваги з вкладки «Стрибки» (`AddJumpRecordView`, вага береться із загального профілю).
- [x] **Прибрати приклади-підказки з полів профілю:** замінено плейсхолдери «Напр. Петро», «Напр. 182.0», «Напр. 75.0» у `AthleteProfileSection` на нейтральні підписи («Ім'я», «Зріст, см», «Вага, кг»).
- [x] **Прибрати історію з робочих вкладок:** видалено списки історії замірів із вкладок «Стрибки» (`AddJumpRecordView`), «Спринти» (`SprintView`) та «Тренування» (`AddWorkoutView`); уся історія з перемикачем категорій (`HistoryCategory`), редагуванням (`EditWorkoutView`, `EditJumpRecordView`, `SprintDetailView`) та видаленням свайпом зосереджена у вкладці «Прогрес» (`ProgressDashboardView`).
- [x] **Нова початкова вкладка «Стан»:** додано першу вкладку `StatusView` (`AppTab.status` — початкова) з оглядом стану атлета за 7 днів (`StatusAnalytics`, `AthleteActivitySummary`), готовністю ЦНС (`CNSReadinessCard`), індексом `EUR` (`EURSummaryCard`), PR зі стрибків і спринтів (`JumpPersonalRecordsGrid`, `SprintPersonalRecordsGrid`) та останньою активністю; ці блоки винесено з `ProgressDashboardView`, а правило навігації (5 вкладок) оновлено в `AGENTS.md`.
- [x] **Резервна копія:** замінено секцію `LocalBackupSection` на компактне меню `BackupMenuButton` у самому кінці вкладки «Прогрес» та реалізовано `AutoBackupService` (автоматичне локальне збереження JSON-копії раз на 7 днів у `Documents/Backups` при запуску з ротацією останніх 5 файлів і можливістю відновлення офлайн; `51/51 passed`).

### Етап 5.3. Конструктор тренувань (Завершено)
- [x] **Прибрати поле «Назва вправи»** з `ExerciseBuilderSectionContent` та `DraftExerciseEditorRow`: вправа обирається з офлайн-каталогу (`ExerciseCatalogPickerView`) або зі швидких підказок чи створюється як власна (`CustomExercise`) безпосередньо в каталозі вже з назвою.
- [x] **Підходи з окремими вагами та автозаповнення:**
  - додано `WorkoutDraftSet` і підтримку індивідуальних підходів у `WorkoutDraftExercise`, де вага, введена в 1-му підході, автоматично дублюється в усі незмінені окремо підходи (з можливістю змінити вагу й повтори будь-якого окремого підходу);
  - реалізовано `WorkoutAnalytics.latestExecutedExercise(named:in:)`, підтягування останніх ваг і повторів при тренуванні за шаблоном (`WorkoutDraftExercise.from(template:history:)`), повторенні виконаного тренування (`Повторити виконане тренування` в `AddWorkoutView`, `WorkoutDraftExercise.from(repeatingWorkout:history:)`) та виборі вправи в конструкторі;
  - розширено `Exercise` опціональними полями `setWeights: [Double]? = nil` та `setReps: [Int]? = nil` із безпечною легкою міграцією SwiftData, оновлено розрахунок тоннажу (`Exercise.totalVolume`, `WorkoutRecord.calculateTotalWeight`), графіки прогресу (`maxSetWeight`), історію (`WorkoutHistoryRow`), бекап JSON/CSV (`BackupExerciseDTO`, `LocalBackupService`) та юніт-тести (`55/55 passed`).

## Етап 6. Типи вправ: обладнання та одиниці виміру (Поточний)
- [ ] Додати до вправ **тип обладнання** (`EquipmentType`: штанга/гриф, гантелі, гиря, тренажер, блок/кросовер, власна вага, еспандер, медбол тощо) та **тип вимірювання** (`ExerciseMeasurementType`: кг × повтори, лише повтори, секунди (час утримання), кг × секунди, метри/дистанція тощо) з допустимими комбінаціями.
- [ ] Розширити `BuiltInExercises.json` / `CatalogExerciseItem`, `CustomExercise` та `Exercise` новими полями (`Optional` або зі значенням за замовчуванням для легкої міграції), додати фільтр каталогу за обладнанням.
- [ ] Адаптувати UI введення підходів під тип вимірювання, рахувати тоннаж лише для вагових вправ, оновити графіки прогресу, бекап JSON/CSV і тести.

## Етап 7. Офлайн-асистент тренувань (чат-бот)
- [ ] Чат-асистент з доступом до локальної історії тренувань, стрибків і спринтів, який радить базові вправи, що додати до тренування, та автоматично складає план/шаблон тренування.
- [ ] Обмеження: лише on-device (без мережі й серверів) — дослідити Apple `FoundationModels` (on-device модель, iOS 26+ з Apple Intelligence, через `if #available` при deployment target `17.0`) з fallback на правила/евристики на базі каталогу вправ для непідтримуваних пристроїв.
- [ ] Згенерований план зберігається як звичайний `Template`.

## Робочий процес (Workflow) для кожної задачі
1. Звірити задачу зі `spec.md` та обмеженнями в `AGENTS.md`.
2. Внести зміни у відповідні `Models/`, `Services/`, `Views/`.
3. Додати або оновити юніт-тести в `Training trackerTests/`.
4. Зібрати проєкт (`0 errors, 0 warnings`) і запустити `RunAllTests`.
5. При змінах моделей SwiftData або навігації перевірити запуск на симуляторі.
6. Перевірити `git status` і закомітити лише файли задачі (`git commit --only -m "..." -- <paths>`).
