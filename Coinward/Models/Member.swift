import Foundation
import SwiftData

@Model
final class Member {
    var id: UUID = UUID()
    var name: String = ""
    var color: String = "blue"
    var income: Int = 0
    var profile: Profile?

    init(name: String, color: String, income: Int = 0) {
        self.id = UUID()
        self.name = name
        self.color = color
        self.income = income
    }
}
