//
//  WorkoutSession.swift
//  Training tracker
//
//  Created by Петро Пастухов on 27/10/2026.
//

import Foundation
import SwiftData

@Model
class Excersise{
    var id: UUID
    var exerciseName: String
    var date: Date
    var weight: Double
    var sets: Int
    var reps: Int
    init(exerciseName: String, weight: Double, sets: Int, reps: Int) {
        self.id = UUID()
        self.date = Date()
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = sets
        self.reps = reps
    }
}
