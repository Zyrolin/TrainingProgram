import Foundation
import SwiftData

@MainActor
enum StarterDataSeeder {
    nonisolated static let defaultSeedKey = "TrainingTracker.hasSeededStarterRecords.v1"

    /// Одноразово додає базові стартові записи для тренувань, стрибків і спринтів у порожні таблиці локальної БД.
    /// Якщо користувач згодом видалить ці записи, повторно вони не створюватимуться завдяки прапорцю в `UserDefaults`.
    @discardableResult
    static func seedIfNeeded(
        in context: ModelContext,
        userDefaults: UserDefaults = .standard,
        seedKey: String = defaultSeedKey,
        now: Date = Date()
    ) -> Bool {
        guard !userDefaults.bool(forKey: seedKey) else {
            return false
        }

        var didInsert = false

        let workoutsCount = (try? context.fetchCount(FetchDescriptor<WorkoutRecord>())) ?? 0
        if workoutsCount == 0 {
            for workout in makeStarterWorkouts(now: now) {
                context.insert(workout)
            }
            didInsert = true
        }

        let templatesCount = (try? context.fetchCount(FetchDescriptor<Template>())) ?? 0
        if templatesCount == 0 {
            context.insert(makeStarterTemplate())
            didInsert = true
        }

        let jumpsCount = (try? context.fetchCount(FetchDescriptor<JumpRecord>())) ?? 0
        if jumpsCount == 0 {
            for jump in makeStarterJumps(now: now) {
                context.insert(jump)
            }
            didInsert = true
        }

        let sprintsCount = (try? context.fetchCount(FetchDescriptor<SprintRecord>())) ?? 0
        if sprintsCount == 0 {
            for sprint in makeStarterSprints(now: now) {
                context.insert(sprint)
            }
            didInsert = true
        }

        if didInsert {
            try? context.save()
        }

        userDefaults.set(true, forKey: seedKey)
        return didInsert
    }

    // MARK: - Стартові дані

    private static func date(daysAgo: Int, hour: Int = 18, from now: Date) -> Date {
        let calendar = Calendar.current
        let shifted = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: shifted) ?? shifted
    }

    private static func makeStarterTemplate() -> Template {
        Template(
            name: "Силова база + вибуховість",
            exercises: [
                Exercise(exerciseName: "Присідання зі штангою на спині", weight: 100, sets: 4, reps: 5),
                Exercise(exerciseName: "Взяття штанги на груди", weight: 70, sets: 4, reps: 3),
                Exercise(exerciseName: "Румунська станова тяга", weight: 85, sets: 3, reps: 8)
            ]
        )
    }

    private static func makeStarterWorkouts(now: Date) -> [WorkoutRecord] {
        [
            WorkoutRecord(
                exercises: [
                    Exercise(exerciseName: "Присідання зі штангою на спині", weight: 95, sets: 4, reps: 5),
                    Exercise(exerciseName: "Румунська станова тяга", weight: 80, sets: 3, reps: 8),
                    Exercise(exerciseName: "Болгарські спліт-присідання", weight: 40, sets: 3, reps: 8)
                ],
                date: date(daysAgo: 9, from: now),
                name: "Силове: ноги та задня поверхня"
            ),
            WorkoutRecord(
                exercises: [
                    Exercise(exerciseName: "Взяття штанги на груди", weight: 67.5, sets: 4, reps: 3),
                    Exercise(exerciseName: "Армійський жим штанги стоячи", weight: 52.5, sets: 4, reps: 6),
                    Exercise(exerciseName: "Вистрибування зі штангою", weight: 40, sets: 4, reps: 5)
                ],
                date: date(daysAgo: 5, from: now),
                name: "Вибухова сила та верх тіла"
            ),
            WorkoutRecord(
                exercises: [
                    Exercise(exerciseName: "Присідання зі штангою на спині", weight: 100, sets: 4, reps: 5),
                    Exercise(exerciseName: "Взяття штанги на груди", weight: 70, sets: 4, reps: 3),
                    Exercise(exerciseName: "Румунська станова тяга", weight: 85, sets: 3, reps: 8)
                ],
                date: date(daysAgo: 1, from: now),
                name: "Силова база + вибуховість"
            )
        ]
    }

    private static func makeStarterJumps(now: Date) -> [JumpRecord] {
        [
            JumpRecord(
                date: date(daysAgo: 8, hour: 17, from: now),
                height: 51.0,
                jump: CountermovementJump(),
                flightTime: 0.645,
                notes: "Базовий замір CMJ після розминки"
            ),
            JumpRecord(
                date: date(daysAgo: 6, hour: 17, from: now),
                height: 47.5,
                jump: SquatJump(),
                flightTime: 0.622,
                notes: "Пауза 2 с у підсіді без контр-руху"
            ),
            JumpRecord(
                date: date(daysAgo: 5, hour: 17, from: now),
                height: 44.0,
                jump: DropJump(),
                flightTime: 0.599,
                contactTime: 0.196,
                notes: "Стрибок із тумби 40 см"
            ),
            JumpRecord(
                date: date(daysAgo: 2, hour: 17, from: now),
                height: 46.2,
                jump: DropJump(),
                flightTime: 0.614,
                contactTime: 0.184,
                notes: "Тумба 40 см, акцент на швидкому відскоку"
            ),
            JumpRecord(
                date: date(daysAgo: 1, hour: 17, from: now),
                height: 53.0,
                jump: CountermovementJump(),
                flightTime: 0.657,
                notes: "Свіжі ноги, гарна готовність ЦНС"
            )
        ]
    }

    private static func makeStarterSprints(now: Date) -> [SprintRecord] {
        [
            SprintRecord(
                date: date(daysAgo: 7, hour: 16, from: now),
                distance: 30,
                time: 4.24,
                splits: [1.86, 3.05],
                splitDistances: [10, 20],
                startType: .standing,
                surface: .track,
                notes: "Стартовий замір розгону 30 м"
            ),
            SprintRecord(
                date: date(daysAgo: 4, hour: 16, from: now),
                distance: 60,
                time: 7.58,
                splits: [1.85, 4.19],
                splitDistances: [10, 30],
                startType: .blocks,
                surface: .track,
                notes: "Контрольний забіг 60 м із колодок"
            ),
            SprintRecord(
                date: date(daysAgo: 1, hour: 16, from: now),
                distance: 30,
                time: 4.16,
                splits: [1.82, 2.99],
                splitDistances: [10, 20],
                startType: .blocks,
                surface: .track,
                notes: "Покращення перших 10 м із низького старту"
            )
        ]
    }
}
