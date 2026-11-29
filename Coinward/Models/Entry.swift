import Foundation
import SwiftData

@Model
final class Entry {
    var id: UUID = UUID()
    var name: String = ""
    var kind: String = "spending"
    var category: String?
    var amount: Int = 0
    var plan: Plan?

    init(name: String, kind: String, amount: Int, category: String? = nil) {
        self.id = UUID()
        self.name = name
        self.kind = kind
        self.amount = amount
        self.category = category
    }
}
