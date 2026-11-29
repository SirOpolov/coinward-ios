import Foundation
import SwiftData

@Model
final class Payment {
    var id: UUID = UUID()
    var name: String = ""
    var amount: Int = 0
    var date: Date = Date()
    var isRecurring: Bool = false
    var intervalMonths: Int = 1
    var recurringEnd: String?
    var memberId: UUID?
    var profile: Profile?

    init(name: String, amount: Int, date: Date = Date(), isRecurring: Bool = false,
         intervalMonths: Int = 1, recurringEnd: String? = nil, memberId: UUID? = nil) {
        self.id = UUID()
        self.name = name
        self.amount = amount
        self.date = date
        self.isRecurring = isRecurring
        self.intervalMonths = intervalMonths
        self.recurringEnd = recurringEnd
        self.memberId = memberId
    }
}
