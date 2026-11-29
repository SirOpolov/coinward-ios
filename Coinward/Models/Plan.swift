import Foundation
import SwiftData

@Model
final class Plan {
    var id: UUID = UUID()
    var name: String = ""
    var startMonth: String = ""
    var endMonth: String?
    var profile: Profile?

    @Relationship(deleteRule: .cascade, inverse: \Entry.plan)
    var entries: [Entry] = []

    init(name: String, startMonth: String, endMonth: String? = nil) {
        self.id = UUID()
        self.name = name
        self.startMonth = startMonth
        self.endMonth = endMonth
    }
}
