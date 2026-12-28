import Foundation

enum ExerciseMeasurementType: String, CaseIterable, Identifiable, Codable {
    case weightAndReps = "Кг × повтори"
    case repsOnly = "Лише повтори"
    case durationSeconds = "Секунди (час утримання)"
    case weightAndDuration = "Кг × секунди"
    case distanceMeters = "Метри / дистанція"
    case weightAndDistance = "Кг × метри"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .weightAndReps: "кг × повт."
        case .repsOnly: "повтори"
        case .durationSeconds: "секунди"
        case .weightAndDuration: "кг × сек"
        case .distanceMeters: "метри"
        case .weightAndDistance: "кг × м"
        }
    }

    var iconName: String {
        switch self {
        case .weightAndReps: "scalemass.fill"
        case .repsOnly: "repeat"
        case .durationSeconds: "timer"
        case .weightAndDuration: "timer.circle.fill"
        case .distanceMeters: "ruler.fill"
        case .weightAndDistance: "arrow.left.and.right.circle.fill"
        }
    }

    /// Чи містить вправа зовнішню робочу вагу в кілограмах і чи враховується вона в тоннажі тренування.
    var usesWeight: Bool {
        switch self {
        case .weightAndReps, .weightAndDuration, .weightAndDistance:
            true
        case .repsOnly, .durationSeconds, .distanceMeters:
            false
        }
    }

    /// Коротка одиниця виміру цільового показника підходу (повтори / секунди / метри).
    var targetUnitLabel: String {
        switch self {
        case .weightAndReps, .repsOnly:
            "повт."
        case .durationSeconds, .weightAndDuration:
            "сек"
        case .distanceMeters, .weightAndDistance:
            "м"
        }
    }

    /// Назва цільового показника підходу для підписів UI та доступності.
    var targetTitle: String {
        switch self {
        case .weightAndReps, .repsOnly:
            "Повтори"
        case .durationSeconds, .weightAndDuration:
            "Час"
        case .distanceMeters, .weightAndDistance:
            "Дистанція"
        }
    }

    /// Стартове значення цільового показника підходу при виборі нової вправи.
    var defaultTargetValue: Int {
        switch self {
        case .weightAndReps:
            8
        case .repsOnly:
            10
        case .durationSeconds:
            45
        case .weightAndDuration:
            30
        case .distanceMeters, .weightAndDistance:
            20
        }
    }

    /// Крок зміни кнопками `-` / `+` у конструкторі підходів.
    var targetStep: Int {
        switch self {
        case .weightAndReps, .repsOnly:
            1
        case .durationSeconds, .weightAndDuration, .distanceMeters, .weightAndDistance:
            5
        }
    }

    /// Максимальне допустиме значення цільового показника в одному підході.
    var maxTargetValue: Int {
        switch self {
        case .weightAndReps, .repsOnly:
            500
        case .durationSeconds, .weightAndDuration:
            3600
        case .distanceMeters, .weightAndDistance:
            10_000
        }
    }

    func clampTargetValue(_ value: Int) -> Int {
        min(maxTargetValue, max(1, value))
    }

    /// Тоннаж одного підходу в кілограмах (враховується лише для вагових вправ).
    func setTonnage(weight: Double, targetValue: Int) -> Double {
        let sanitizedWeight = max(0, weight)
        let sanitizedTarget = max(1, targetValue)
        switch self {
        case .weightAndReps:
            return sanitizedWeight * Double(sanitizedTarget)
        case .weightAndDuration, .weightAndDistance:
            return sanitizedWeight
        case .repsOnly, .durationSeconds, .distanceMeters:
            return 0.0
        }
    }

    // MARK: - Графіки прогресу

    var progressChartUnit: String {
        usesWeight ? "кг" : targetUnitLabel
    }

    var progressChartSeriesLabel: String {
        switch self {
        case .weightAndReps, .weightAndDuration, .weightAndDistance:
            "Вага (кг)"
        case .repsOnly:
            "Повтори за підхід"
        case .durationSeconds:
            "Час утримання (сек)"
        case .distanceMeters:
            "Дистанція (м)"
        }
    }

    var progressChartMaxSummaryLabel: String {
        switch self {
        case .weightAndReps, .weightAndDuration, .weightAndDistance:
            "Максимальна вага за період:"
        case .repsOnly:
            "Максимум повторів за підхід:"
        case .durationSeconds:
            "Максимальний час утримання:"
        case .distanceMeters:
            "Максимальна дистанція:"
        }
    }

    func formatProgressValue(_ value: Double) -> String {
        if usesWeight {
            return String(format: "%.1f кг", value)
        }
        return "\(Int(value.rounded())) \(targetUnitLabel)"
    }
}
