import Foundation
import SwiftData

@Model
final class Profile {
    var id: UUID = UUID()
    var name: String = ""
    var currency: String = "EUR"
    var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Member.profile)
    var members: [Member] = []

    @Relationship(deleteRule: .cascade, inverse: \Plan.profile)
    var plans: [Plan] = []

    @Relationship(deleteRule: .cascade, inverse: \Payment.profile)
    var payments: [Payment] = []

    init(name: String, currency: String = "EUR") {
        self.id = UUID()
        self.name = name
        self.currency = currency
        self.updatedAt = Date()
    }
}
