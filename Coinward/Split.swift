import Foundation
import GlassCore

/// One payment that settles debts: `from` pays `amount` cents to `to`.
struct Transfer: Hashable, Identifiable {
    var from: UUID
    var to: UUID
    var amount: Int

    var id: String { from.uuidString + to.uuidString }
}

/// The members a cost is shared between, each once, in their order in `between`.
func sharers(_ cost: Cost) -> [UUID] {
    var result: [UUID] = []
    for id in cost.between where !result.contains(id) {
        result.append(id)
    }
    return result
}

/// The cents each member owes of a cost.
///
/// With custom shares these are the values of `split`, keys that are no member id are ignored.
/// Otherwise the amount is split equally between the members in `between`: the cents that do not divide evenly
/// go one each to the first members, so the shares always add up to the amount. Empty when nobody shares the cost.
func shares(_ cost: Cost) -> [UUID: Int] {
    var result: [UUID: Int] = [:]
    if let split = cost.split {
        for (key, value) in split {
            if let id = UUID(uuidString: key) {
                result[id, default: 0] += value
            }
        }
        return result
    }
    let members = sharers(cost)
    guard !members.isEmpty, cost.amount > 0 else { return result }
    let base = cost.amount / members.count
    let remainder = cost.amount % members.count
    for (index, id) in members.enumerated() {
        result[id] = base + (index < remainder ? 1 : 0)
    }
    return result
}

/// What every member gets back (positive) or owes (negative) in cents after all costs and settlements.
///
/// The payer of a cost is owed the sum of its shares, every member owes its share, so a payer who shares the cost
/// is owed only what the others owe. A settlement moves its amount from the debt of `from` to the credit of `to`.
/// Settlements never touch budget totals. Members with a zero balance are left out, and the balances add up to zero.
func balances(_ costs: [Cost], _ settlements: [Settlement]) -> [UUID: Int] {
    var result: [UUID: Int] = [:]
    for cost in costs {
        let parts = shares(cost)
        result[cost.paidBy, default: 0] += parts.values.reduce(0, +)
        for (id, share) in parts {
            result[id, default: 0] -= share
        }
    }
    for settlement in settlements {
        result[settlement.from, default: 0] += settlement.amount
        result[settlement.to, default: 0] -= settlement.amount
    }
    return result.filter { $0.value != 0 }
}

/// The transfers that settle all balances: the member who owes the most pays the member who is owed the most,
/// until nobody owes anything. This needs at most one transfer less than there are members with a balance.
/// Equal amounts are ordered by member id, so the same balances always give the same transfers.
func transfers(_ balances: [UUID: Int]) -> [Transfer] {
    func larger(_ first: (id: UUID, amount: Int), _ second: (id: UUID, amount: Int)) -> Bool {
        first.amount != second.amount ? first.amount > second.amount : first.id.uuidString < second.id.uuidString
    }
    var debtors = balances.filter { $0.value < 0 }.map { (id: $0.key, amount: -$0.value) }
    var creditors = balances.filter { $0.value > 0 }.map { (id: $0.key, amount: $0.value) }
    var result: [Transfer] = []
    while !debtors.isEmpty && !creditors.isEmpty {
        debtors.sort(by: larger)
        creditors.sort(by: larger)
        let amount = min(debtors[0].amount, creditors[0].amount)
        result.append(Transfer(from: debtors[0].id, to: creditors[0].id, amount: amount))
        debtors[0].amount -= amount
        creditors[0].amount -= amount
        debtors.removeAll { $0.amount == 0 }
        creditors.removeAll { $0.amount == 0 }
    }
    return result
}

/// The transfers that settle the split costs of a profile.
func openTransfers(_ profile: Profile) -> [Transfer] {
    transfers(balances(profile.costs, profile.settlements))
}

/// A cost while it is being typed: the amount and custom shares as text, the members it is shared between in profile order.
struct CostDraft: Equatable {
    var id = UUID()
    var name = ""
    var amount = ""
    var date = Date.now
    var paidBy = UUID()
    var between: [UUID] = []
    var custom = false
    var customShares: [UUID: String] = [:]
}

extension CostDraft {
    /// The draft of a stored cost.
    init(_ cost: Cost) {
        var texts: [UUID: String] = [:]
        for (id, share) in shares(cost) where cost.split != nil {
            texts[id] = centsText(share)
        }
        self.init(
            id: cost.id,
            name: cost.name,
            amount: cost.amount == 0 ? "" : centsText(cost.amount),
            date: parseDay(cost.date) ?? .now,
            paidBy: cost.paidBy,
            between: sharers(cost),
            custom: cost.split != nil,
            customShares: texts
        )
    }

    /// The cost the draft describes. Without a name it is called "Shared cost". Text that is no amount gives 0 cents
    /// for the total and -1 for a share, which `costErrors` rejects. An empty share counts as zero.
    var cost: Cost {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var split: [String: Int]?
        if custom {
            var values: [String: Int] = [:]
            for id in between {
                let text = customShares[id] ?? ""
                values[id.uuidString] = isBlank(text) ? 0 : parseCents(text) ?? -1
            }
            split = values
        }
        return Cost(
            id: id,
            name: cleanName.isEmpty ? tr("Shared cost") : cleanName,
            amount: parseCents(amount) ?? 0,
            date: isoDay(date),
            paidBy: paidBy,
            between: between,
            split: split
        )
    }

    /// The custom shares that are still missing (positive) or too much (negative) to reach the amount, in cents.
    var unassigned: Int {
        let total = parseCents(amount) ?? 0
        return total - between.reduce(0) { $0 + max(parseCents(customShares[$1] ?? "") ?? 0, 0) }
    }
}
