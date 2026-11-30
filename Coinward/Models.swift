import Foundation

/// One budget: a person, a couple, a household or a trip. Stored as one JSON file.
struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var currency = "EUR"
    var members: [Member] = []
    var plans: [Plan] = []
    var payments: [Payment] = []
    var costs: [Cost] = []
    var settlements: [Settlement] = []
    /// ISO date "YYYY-MM-DD" after which the profile is locked.
    var expires: String?
    var updatedAt = Date.now

    enum CodingKeys: String, CodingKey {
        case id, name, currency, members, plans, payments, costs, settlements, expires, updatedAt
    }
}

extension Profile {
    /// Decodes files of every app version: missing fields fall back to their defaults.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        currency = try container.decodeIfPresent(String.self, forKey: .currency) ?? "EUR"
        members = try container.decodeIfPresent([Member].self, forKey: .members) ?? []
        plans = try container.decodeIfPresent([Plan].self, forKey: .plans) ?? []
        payments = try container.decodeIfPresent([Payment].self, forKey: .payments) ?? []
        costs = try container.decodeIfPresent([Cost].self, forKey: .costs) ?? []
        settlements = try container.decodeIfPresent([Settlement].self, forKey: .settlements) ?? []
        expires = try container.decodeIfPresent(String.self, forKey: .expires)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date(timeIntervalSince1970: 0)
    }
}

/// A person in a profile. `income` is the monthly net income in cents.
struct Member: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var color = "blue"
    var income = 0
    var incomes: [NamedIncome]?
    var methods: [PayMethod]?
    var isYou: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, color, income, incomes, methods, isYou
    }
}

extension Member {
    /// Decodes files of every app version: missing fields fall back to their defaults.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        color = try container.decodeIfPresent(String.self, forKey: .color) ?? "blue"
        income = try container.decodeIfPresent(Int.self, forKey: .income) ?? 0
        incomes = try container.decodeIfPresent([NamedIncome].self, forKey: .incomes)
        methods = try container.decodeIfPresent([PayMethod].self, forKey: .methods)
        isYou = try container.decodeIfPresent(Bool.self, forKey: .isYou)
    }
}

/// An extra monthly income of a member, like a side job or child benefit, in cents.
struct NamedIncome: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var amount = 0
}

/// A monthly budget from `startMonth` to the optional `endMonth`, both "YYYY-MM" and inclusive.
struct Plan: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var startMonth = ""
    var endMonth: String?
    var entries: [Entry] = []

    enum CodingKeys: String, CodingKey {
        case id, name, startMonth, endMonth, entries
    }
}

extension Plan {
    /// Decodes files of every app version: missing fields fall back to their defaults.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        startMonth = try container.decodeIfPresent(String.self, forKey: .startMonth) ?? ""
        endMonth = try container.decodeIfPresent(String.self, forKey: .endMonth)
        entries = try container.decodeIfPresent([Entry].self, forKey: .entries) ?? []
    }
}

/// One line of a plan with its monthly amount in cents.
struct Entry: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var kind: Kind = .spending
    var category: String?
    var amount = 0

    enum Kind: String, Codable, CaseIterable {
        case income, spending, saving

        var title: String {
            switch self {
            case .income: tr("Income")
            case .spending: tr("Fixed cost")
            case .saving: tr("Saving")
            }
        }
    }
}

/// Money actually spent. One-time on `date` ("YYYY-MM-DD") when `every` is nil,
/// otherwise every `every` months from the month of `date` until the optional `end` month ("YYYY-MM").
struct Payment: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var amount = 0
    var date = ""
    var every: Int?
    var end: String?
    var memberId: UUID?
    var category: String?
}

/// A cost paid by one member and shared. `split` holds custom shares in cents by member id,
/// nil means an equal split between the members in `between`.
struct Cost: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var amount = 0
    var date = ""
    var paidBy = UUID()
    var between: [UUID] = []
    var split: [String: Int]?
}

/// A transfer between two members that settles split costs.
struct Settlement: Codable, Identifiable, Hashable {
    var id = UUID()
    var from = UUID()
    var to = UUID()
    var amount = 0
    var date = ""
}

/// A way a member can be paid. `value` is the PayPal.me, Revolut or Wise username, the IBAN, the link,
/// or for a manual method how to pay, like "Cash". `name` is the account holder of a bank account
/// and an optional label for a link. `bic` is the optional BIC of a bank account.
struct PayMethod: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: Kind = .manual
    var value = ""
    var name: String?
    var bic: String?

    enum Kind: String, Codable, CaseIterable {
        case paypal, sepa, revolut, wise, link, manual
    }
}

/// True when `today` ("YYYY-MM-DD") is after the profile's `expires` date. A profile is still open on its expiry day.
func isLocked(_ profile: Profile, today: String) -> Bool {
    guard let expires = profile.expires, !expires.isEmpty else { return false }
    return today > expires
}

/// The day ("YYYY-MM-DD") `count` days after `day`, negative counts go back. Nil when `day` is malformed.
func addDays(_ day: String, _ count: Int) -> String? {
    guard let date = parseDay(day), let moved = Calendar(identifier: .gregorian).date(byAdding: .day, value: count, to: date) else { return nil }
    return isoDay(moved)
}

/// Replaces the item with the same id, or appends it when the list has none.
func upsert<Item: Identifiable>(_ item: Item, in list: inout [Item]) {
    if let index = list.firstIndex(where: { $0.id == item.id }) {
        list[index] = item
    } else {
        list.append(item)
    }
}

/// Adds or replaces a member. A member marked as you takes the marker from every other member.
func saveMember(_ member: Member, in profile: inout Profile) {
    if member.isYou == true {
        for index in profile.members.indices where profile.members[index].id != member.id {
            profile.members[index].isYou = nil
        }
    }
    upsert(member, in: &profile.members)
}

/// True when the member paid or shares a cost, or sent or received a settlement. Such a member cannot be removed,
/// because the balances of everyone else depend on it.
func isInSplits(_ id: UUID, _ profile: Profile) -> Bool {
    profile.costs.contains { $0.paidBy == id || $0.between.contains(id) || $0.split?[id.uuidString] != nil }
        || profile.settlements.contains { $0.from == id || $0.to == id }
}

/// True when the profile has split costs or settlements, so balances exist and members in them cannot be removed.
func hasSplits(_ profile: Profile) -> Bool {
    !profile.costs.isEmpty || !profile.settlements.isEmpty
}

/// Removes a member unless it is the last one or part of split costs. Payments paid by the member keep their amount
/// but lose the payer.
func removeMember(_ id: UUID, from profile: inout Profile) {
    guard profile.members.count > 1, !isInSplits(id, profile) else { return }
    profile.members.removeAll { $0.id == id }
    for index in profile.payments.indices where profile.payments[index].memberId == id {
        profile.payments[index].memberId = nil
    }
}

/// The member marked as you, or the first member when nobody is marked.
func defaultMember(_ profile: Profile) -> Member? {
    profile.members.first { $0.isYou == true } ?? profile.members.first
}

/// The id when it belongs to a member of the profile, otherwise the id of `defaultMember`.
func memberOrDefault(_ id: UUID?, _ profile: Profile) -> UUID? {
    profile.members.contains { $0.id == id } ? id : defaultMember(profile)?.id
}

/// The monthly income of a member: the net income plus every named income.
func totalIncome(_ member: Member) -> Int {
    member.income + (member.incomes ?? []).reduce(0) { $0 + $1.amount }
}

/// Every category used by plan entries and payments of the profile, trimmed, without duplicates that differ only in case,
/// sorted by name.
func categories(_ profile: Profile) -> [String] {
    let all = profile.plans.flatMap { $0.entries.compactMap(\.category) } + profile.payments.compactMap(\.category)
    var result: [String] = []
    for category in all {
        let clean = category.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty, !result.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) {
            result.append(clean)
        }
    }
    return result.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
}
