import Foundation
import SwiftData

enum JumpType: String, CaseIterable, Identifiable, Codable {
    case squatJump = "Стрибок із підсіду"
    case contermovementJump = "Стрибок з контр-рухом"
    case boxJump = "Стрибок з ящика"
    
    var id: String { rawValue }
}

@Model
class JumpRecord{
    var id: UUID
    var date:Date
    var height: Double
    var type: JumpType
    
    init(date: Date = Date(), id: UUID, height: Double, type: JumpType){
        self.date = date
        self.id = id
        self.height = height
        self.type = type
    }
}
