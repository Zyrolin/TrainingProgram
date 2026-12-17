import Foundation

enum JumpType: String, CaseIterable, Identifiable, Codable {
    case squatJump = "Стрибок із підсіду"
    case contermovementJump = "Стрибок з контр-рухом"
    case boxJump = "Стрибок з ящика"
    case dropJump = "Стрибок у глибину (DJ)"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .squatJump: "SJ"
        case .contermovementJump: "CMJ"
        case .boxJump: "Box"
        case .dropJump: "DJ"
        }
    }
}
