import Foundation
import SwiftData

@Model
class Template {
    var name: String = ""

    @Relationship(deleteRule: .cascade) var execrcises: [Exercise] = []

    init(name: String, exercises: [Exercise] = []) {
        self.execrcises = exercises
        self.name = name
    }
}

