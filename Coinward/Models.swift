import Foundation
import GlassCore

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
    /// The format of the stored file, `profileVersion` for everything this app writes, 1 for files from before.
    var version = profileVersion
    /// Records removed from the profile, so a merge with an older copy does not bring them back.
    var deletions: [Deletion]?
    /// True for the one personal space of the account: it never ends and cannot be deleted. Nil for every other.
    var isPersonal: Bool?
    /// ISO date "YYYY-MM-DD" a temporary space starts on, like the first day of a trip.
    var starts: String?
    /// What a temporary space may spend from `starts` to `expires`, in cents. Nil for no limit.
    var limit: Int?
    /// False when your share of this space must not count in the personal space. Nil counts.
    var isCounted: Bool?
    /// True when carry defaults to zero each month instead of chaining from earlier months. Defaults to true for new profiles.
    var manualCarry: Bool? = true
    /// Carry overrides by month ("YYYY-MM" to cents). When set, the month uses this value instead of the chain or zero.
    var carryOverrides: [String: Int]?

    enum CodingKeys: String, CodingKey {
        case id, name, currency, members, plans, payments, costs, settlements, expires, updatedAt, version, deletions, isPersonal, starts, limit, isCounted, manualCarry, carryOverrides
    }
}

/// The file format this app writes. Files with a higher version come from a newer app and are not read, so they are
/// never overwritten with less than they hold.
let profileVersion = 3

/// A record that was removed from a profile at `at`.
struct Deletion: Codable, Hashable {
    var id: UUID
    var at: Date
}

/// A record of a profile that knows when it was last changed. Nil means before this was tracked.
protocol Stamped: Identifiable, Hashable where ID == UUID {
    var updatedAt: Date? { get set }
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
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        deletions = try container.decodeIfPresent([Deletion].self, forKey: .deletions)
        isPersonal = try container.decodeIfPresent(Bool.self, forKey: .isPersonal)
        starts = try container.decodeIfPresent(String.self, forKey: .starts)
        limit = try container.decodeIfPresent(Int.self, forKey: .limit)
        isCounted = try container.decodeIfPresent(Bool.self, forKey: .isCounted)
        manualCarry = try container.decodeIfPresent(Bool.self, forKey: .manualCarry)
        carryOverrides = try container.decodeIfPresent([String: Int].self, forKey: .carryOverrides)
    }
}

/// A person in a profile. `income` and `incomes` only hold monthly incomes of files before version 3, which
/// `migrate` moves into plans.
struct Member: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var color = "blue"
    var income = 0
    var incomes: [NamedIncome]?
    var methods: [PayMethod]?
    var isYou: Bool?
    var updatedAt: Date?
    /// False when the member's incomes, plan entries and payments must not count in the overview of the space. Nil counts.
    var inOverview: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, color, income, incomes, methods, isYou, updatedAt, inOverview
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
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        inOverview = try container.decodeIfPresent(Bool.self, forKey: .inOverview)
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
    var updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, name, startMonth, endMonth, entries, updatedAt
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
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
    }
}

/// One plan entry with the months it runs: what the Plans tab lists and edits as one item. It is stored as a plan
/// with this single entry, so older files with several entries per plan keep working.
struct PlanItem: Identifiable, Equatable {
    var entry = Entry()
    var startMonth = ""
    var endMonth: String?

    var id: UUID { entry.id }

    /// The plan that stores the item: named after the entry, with the item's months and only this entry.
    var plan: Plan {
        Plan(name: entry.name, startMonth: startMonth, endMonth: endMonth, entries: [entry])
    }
}

/// A new item of `kind` starting in `month`, belonging to `defaultMember` like a new payment, so switching a user off
/// in the overview leaves it out.
func newItem(_ kind: Entry.Kind, in profile: Profile, month: String) -> PlanItem {
    PlanItem(entry: Entry(kind: kind, memberId: defaultMember(profile)?.id), startMonth: month)
}

/// Every entry of every plan as an item with the months of its plan, in plan and entry order.
func planItems(_ profile: Profile) -> [PlanItem] {
    profile.plans.flatMap { plan in
        plan.entries.map { PlanItem(entry: $0, startMonth: plan.startMonth, endMonth: plan.endMonth) }
    }
}

/// Sets the carry override of `month` ("YYYY-MM") to `cents`. Zero removes it, and no override left clears the list.
func setCarry(_ cents: Int, for month: String, in profile: inout Profile) {
    if cents != 0 {
        profile.carryOverrides = (profile.carryOverrides ?? [:]).merging([month: cents]) { $1 }
        return
    }
    profile.carryOverrides?.removeValue(forKey: month)
    if profile.carryOverrides?.isEmpty == true {
        profile.carryOverrides = nil
    }
}

/// Saves an item. An item that is the only entry of its plan updates that plan, an entry of a plan with several
/// entries moves into a plan of its own so its months can differ, and a new item gets a new plan.
func saveItem(_ item: PlanItem, in profile: inout Profile) {
    if let index = profile.plans.firstIndex(where: { $0.entries.contains { $0.id == item.id } }) {
        if profile.plans[index].entries.count == 1 {
            var plan = item.plan
            plan.id = profile.plans[index].id
            profile.plans[index] = plan
            return
        }
        profile.plans[index].entries.removeAll { $0.id == item.id }
    }
    profile.plans.append(item.plan)
}

/// Removes an item, and its plan when no entry is left in it.
func removeItem(_ id: UUID, from profile: inout Profile) {
    for index in profile.plans.indices {
        profile.plans[index].entries.removeAll { $0.id == id }
    }
    profile.plans.removeAll { $0.entries.isEmpty }
}

/// One line of a plan with its monthly amount in cents.
struct Entry: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var kind: Kind = .spending
    var category: String?
    var amount = 0
    /// The user the entry belongs to. Nil for an entry the whole space shares.
    var memberId: UUID?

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

/// Money actually spent, or received when `isIncoming` is true. One-time on `date` ("YYYY-MM-DD") when `every` is nil,
/// otherwise every `every` months from the month of `date` until the optional `end` month ("YYYY-MM").
/// `isIncoming` is nil for money out, so files of older versions keep their meaning.
struct Payment: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var amount = 0
    var date = ""
    var every: Int?
    var end: String?
    var memberId: UUID?
    var category: String?
    var isIncoming: Bool?
    /// Months ("YYYY-MM") in which a recurring payment is not due, because only that occurrence was deleted.
    var skips: [String]?
    var updatedAt: Date?

    /// The amount as it changes what is left: negative for money out, positive for money in.
    var signedAmount: Int {
        isIncoming == true ? amount : -amount
    }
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
    var updatedAt: Date?
}

/// A transfer between two members that settles split costs.
struct Settlement: Codable, Identifiable, Hashable {
    var id = UUID()
    var from = UUID()
    var to = UUID()
    var amount = 0
    var date = ""
    var updatedAt: Date?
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

/// True when the member paid or shares the cost.
func isInCost(_ id: UUID, _ cost: Cost) -> Bool {
    cost.paidBy == id || cost.between.contains(id) || (cost.split ?? [:]).keys.contains { UUID(uuidString: $0) == id }
}

/// How many costs the member paid or shares and how many settlements they sent or received. Shown before the member
/// is removed, because removing deletes or changes all of them.
func memberUsage(_ id: UUID, _ profile: Profile) -> (costs: Int, settlements: Int) {
    (profile.costs.filter { isInCost(id, $0) }.count, profile.settlements.filter { $0.from == id || $0.to == id }.count)
}

/// True when the profile has split costs or settlements, so balances exist.
func hasSplits(_ profile: Profile) -> Bool {
    !profile.costs.isEmpty || !profile.settlements.isEmpty
}

/// Removes a member and every trace of it, never you (`defaultMember`): removing yourself means deleting the profile.
/// Costs the member paid and settlements from or to it are deleted. In costs it shares, its share is taken out of
/// the amount, a cost left without sharers or amount is deleted. Payments paid by the member keep their amount but
/// lose the payer.
func removeMember(_ id: UUID, from profile: inout Profile) {
    guard profile.members.contains(where: { $0.id == id }), id != defaultMember(profile)?.id else { return }
    profile.members.removeAll { $0.id == id }
    profile.costs = profile.costs.compactMap { cost in
        guard isInCost(id, cost) else { return cost }
        guard cost.paidBy != id else { return nil }
        var changed = cost
        changed.amount -= shares(cost)[id] ?? 0
        changed.between.removeAll { $0 == id }
        changed.split = changed.split?.filter { UUID(uuidString: $0.key) != id }
        let sharesLeft = changed.split.map { !$0.isEmpty } ?? !changed.between.isEmpty
        return changed.amount > 0 && sharesLeft ? changed : nil
    }
    profile.settlements.removeAll { $0.from == id || $0.to == id }
    for index in profile.payments.indices where profile.payments[index].memberId == id {
        profile.payments[index].memberId = nil
    }
    for plan in profile.plans.indices {
        for entry in profile.plans[plan].entries.indices where profile.plans[plan].entries[entry].memberId == id {
            profile.plans[plan].entries[entry].memberId = nil
        }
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

/// The profile with the monthly incomes its members held before version 3 moved into plans of one income entry
/// each, belonging to the member and starting in the first month of the profile, or `month` without one. The ids
/// come from the member and its named incomes, so copies migrated apart merge without doubling.
func movingIncomesToPlans(_ profile: Profile, month: String) -> Profile {
    var result = profile
    let start = firstMonth(profile) ?? month
    for index in result.members.indices {
        let member = result.members[index]
        var incomes = member.incomes ?? []
        if member.income > 0 {
            var bytes = member.id.uuid
            bytes.15 ^= 0xFF
            incomes.insert(NamedIncome(id: UUID(uuid: bytes), name: tr("Income"), amount: member.income), at: 0)
        }
        for income in incomes where income.amount > 0 {
            let entry = Entry(id: income.id, name: income.name, kind: .income, amount: income.amount, memberId: member.id)
            result.plans.append(Plan(id: income.id, name: income.name, startMonth: start, entries: [entry]))
        }
        result.members[index].income = 0
        result.members[index].incomes = nil
    }
    return result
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

/// Every category of the profile, most used first, then by name. Spellings that differ only in case count as one,
/// with the first spelling found.
func rankedCategories(_ profile: Profile) -> [String] {
    let all = profile.plans.flatMap { $0.entries.compactMap(\.category) } + profile.payments.compactMap(\.category)
    var names: [String] = []
    var counts: [String: Int] = [:]
    for category in all {
        let clean = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { continue }
        let key = clean.lowercased()
        if counts[key] == nil {
            names.append(clean)
        }
        counts[key, default: 0] += 1
    }
    return names.sorted { first, second in
        let a = counts[first.lowercased()] ?? 0
        let b = counts[second.lowercased()] ?? 0
        return a != b ? a > b : first.localizedStandardCompare(second) == .orderedAscending
    }
}

/// The categories matching the typed text: those starting with it first, then those containing it, each in the given
/// order. All of them for empty text. A category equal to the text is left out, it is already chosen.
func matchingCategories(_ text: String, _ categories: [String]) -> [String] {
    let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard !clean.isEmpty else { return categories }
    let others = categories.filter { $0.lowercased() != clean }
    let starts = others.filter { $0.lowercased().hasPrefix(clean) }
    let contains = others.filter { !$0.lowercased().hasPrefix(clean) && $0.lowercased().contains(clean) }
    return starts + contains
}

/// The category last used with this name, looking at payments from the newest added, then at plan entries.
/// Nil when the name was never used with a category. Names compare without case and surrounding spaces.
func categoryFor(_ name: String, _ profile: Profile) -> String? {
    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard !clean.isEmpty else { return nil }
    let fromPayments = profile.payments.reversed().first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == clean && !($0.category ?? "").isEmpty }?.category
    let fromEntries = profile.plans.flatMap(\.entries).first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == clean && !($0.category ?? "").isEmpty }?.category
    return fromPayments ?? fromEntries
}

/// The person using the app, once for the whole app and not per profile. Every field is optional. `photo` is a small
/// JPEG, `stats` the keys of the statistics shown on the showcase card in their order.
struct Account: Codable, Hashable {
    var name: String?
    var username: String?
    var email: String?
    var phone: String?
    var photo: Data?
    var stats: [String]?

    /// True when nothing was entered yet.
    var isEmpty: Bool {
        [name, username, email, phone].allSatisfy { ($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } && photo == nil
    }
}

extension Member: Stamped {}
extension Plan: Stamped {}
extension Payment: Stamped {}
extension Cost: Stamped {}
extension Settlement: Stamped {}

/// `new` with `now` as `updatedAt` on every record that is new or differs from its version in `old`.
func stampRecords<T: Stamped>(_ new: [T], _ old: [T], at now: Date) -> [T] {
    let previous = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    return new.map { item in
        if var before = previous[item.id] {
            before.updatedAt = item.updatedAt
            if before == item {
                return item
            }
        }
        var changed = item
        changed.updatedAt = now
        return changed
    }
}

/// The ids of the records in `old` that are no longer in `new`.
func removedIds<T: Stamped>(_ new: [T], _ old: [T]) -> [UUID] {
    let kept = Set(new.map(\.id))
    return old.map(\.id).filter { !kept.contains($0) }
}

/// The profile with `now` on every record that changed since `old`, and a deletion for every record that is gone.
/// A profile without a stored version stamps all of its records.
func stamped(_ profile: Profile, since old: Profile?, at now: Date) -> Profile {
    let before = old ?? Profile(id: profile.id)
    var result = profile
    result.members = stampRecords(profile.members, before.members, at: now)
    result.plans = stampRecords(profile.plans, before.plans, at: now)
    result.payments = stampRecords(profile.payments, before.payments, at: now)
    result.costs = stampRecords(profile.costs, before.costs, at: now)
    result.settlements = stampRecords(profile.settlements, before.settlements, at: now)
    let removed = removedIds(profile.members, before.members) + removedIds(profile.plans, before.plans)
        + removedIds(profile.payments, before.payments) + removedIds(profile.costs, before.costs)
        + removedIds(profile.settlements, before.settlements)
    if !removed.isEmpty {
        result.deletions = (profile.deletions ?? []) + removed.map { Deletion(id: $0, at: now) }
    }
    return result
}

/// The records of both sides by id. The newer `updatedAt` wins, a tie goes to `preferIncoming`'s side, and a record
/// deleted at or after its last change is left out.
func mergeRecords<T: Stamped>(_ local: [T], _ incoming: [T], deletions: [Deletion], preferIncoming: Bool) -> [T] {
    let ids = local.map(\.id) + incoming.map(\.id).filter { id in !local.contains { $0.id == id } }
    return ids.compactMap { id in
        let mine = local.first { $0.id == id }
        let theirs = incoming.first { $0.id == id }
        var chosen: T
        if let mine, let theirs {
            let a = mine.updatedAt ?? .distantPast
            let b = theirs.updatedAt ?? .distantPast
            chosen = b > a || (b == a && preferIncoming) ? theirs : mine
        } else if let only = mine ?? theirs {
            chosen = only
        } else {
            return nil
        }
        let deleted = deletions.contains { $0.id == id && $0.at >= (chosen.updatedAt ?? .distantPast) }
        return deleted ? nil : chosen
    }
}

/// Two copies of one profile merged record by record. Name, currency and end date come from the newer copy,
/// deletions of both are kept, and the result carries the newer `updatedAt`.
func mergeProfile(_ local: Profile, _ incoming: Profile) -> Profile {
    let newer = incoming.updatedAt > local.updatedAt
    var all: [Deletion] = []
    for item in (local.deletions ?? []) + (incoming.deletions ?? []) where !all.contains(item) {
        all.append(item)
    }
    var result = newer ? incoming : local
    result.members = mergeRecords(local.members, incoming.members, deletions: all, preferIncoming: newer)
    result.plans = mergeRecords(local.plans, incoming.plans, deletions: all, preferIncoming: newer)
    result.payments = mergeRecords(local.payments, incoming.payments, deletions: all, preferIncoming: newer)
    result.costs = mergeRecords(local.costs, incoming.costs, deletions: all, preferIncoming: newer)
    result.settlements = mergeRecords(local.settlements, incoming.settlements, deletions: all, preferIncoming: newer)
    result.deletions = all.isEmpty ? nil : all
    result.version = profileVersion
    return result
}

/// The profiles that must change so exactly one of them is the personal space, which never ends. A marked profile
/// stays personal, `preferred` first when several are marked. Without any, `preferred` becomes personal, or the
/// first profile without an end date. Empty when nothing changes.
func ensurePersonal(_ profiles: [Profile], preferred: UUID?) -> [Profile] {
    guard !profiles.isEmpty else { return [] }
    let marked = profiles.filter { $0.isPersonal == true }
    let open = profiles.filter { $0.expires == nil }
    let keep = marked.first { $0.id == preferred } ?? marked.first ?? open.first { $0.id == preferred } ?? open.first ?? profiles.first { $0.id == preferred } ?? profiles[0]
    var changed: [Profile] = []
    for var profile in profiles {
        let personal = profile.id == keep.id
        if profile.isPersonal != (personal ? true : nil) || (personal && profile.expires != nil) {
            profile.isPersonal = personal ? true : nil
            if personal {
                profile.expires = nil
            }
            changed.append(profile)
        }
    }
    return changed
}
