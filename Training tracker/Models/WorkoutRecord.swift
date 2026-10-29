import Foundation
import SwiftData

@Model
class WorkoutRecord{
    var id: UUID
    var date: Date
    
    @Relationship(deleteRule: .cascade) var exercises: [Exercise]
    
    init(id: UUID, exercises: [Exercise] = [], date: Date = Date()) {
        self.id = id
        self.date = date
        self.exercises = exercises
    }
    
    
}
