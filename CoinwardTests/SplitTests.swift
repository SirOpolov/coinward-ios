import XCTest
@testable import Coinward
import GlassCore

/// A member id that sorts by its number.
private func memberId(_ number: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number)) ?? UUID()
}

final class SplitTests: XCTestCase {
    private let a = memberId(1)
    private let b = memberId(2)
    private let c = memberId(3)
    private let d = memberId(4)

    private func cost(_ amount: Int, paidBy: UUID, between: [UUID], split: [UUID: Int]? = nil) -> Cost {
        Cost(name: "Cost", amount: amount, date: "2026-05-01", paidBy: paidBy, between: between, split: split.map { values in
            Dictionary(uniqueKeysWithValues: values.map { ($0.key.uuidString, $0.value) })
        })
    }

    private func settle(_ from: UUID, _ to: UUID, _ amount: Int) -> Settlement {
        Settlement(from: from, to: to, amount: amount, date: "2026-05-02")
    }

    private func applied(_ balances: [UUID: Int], _ transfers: [Transfer]) -> [UUID: Int] {
        var result = balances
        for transfer in transfers {
            result[transfer.from, default: 0] += transfer.amount
            result[transfer.to, default: 0] -= transfer.amount
        }
        return result.filter { $0.value != 0 }
    }

    func testEqualSharesDivideEvenly() {
        XCTAssertEqual(shares(cost(3000, paidBy: a, between: [a, b, c])), [a: 1000, b: 1000, c: 1000])
    }

    func testRemainderCentsGoToTheFirstMembers() {
        XCTAssertEqual(shares(cost(1000, paidBy: a, between: [a, b, c])), [a: 334, b: 333, c: 333])
        XCTAssertEqual(shares(cost(1001, paidBy: a, between: [a, b, c])), [a: 334, b: 334, c: 333])
        XCTAssertEqual(shares(cost(1000, paidBy: a, between: [c, a, b])), [c: 334, a: 333, b: 333])
        XCTAssertEqual(shares(cost(1, paidBy: a, between: [a, b, c])), [a: 1, b: 0, c: 0])
    }

    func testEqualSharesAlwaysAddUpToTheAmount() {
        let members = [a, b, c, d]
        for amount in [1, 2, 3, 7, 99, 100, 101, 999, 1003, 123_457] {
            for count in 1...4 {
                let parts = shares(cost(amount, paidBy: a, between: Array(members.prefix(count))))
                XCTAssertEqual(parts.values.reduce(0, +), amount, "\(amount) between \(count)")
                XCTAssertLessThanOrEqual((parts.values.max() ?? 0) - (parts.values.min() ?? 0), 1)
            }
        }
    }

    func testDuplicateMembersShareOnce() {
        let doubled = cost(1000, paidBy: a, between: [a, a, b])
        XCTAssertEqual(sharers(doubled), [a, b])
        XCTAssertEqual(shares(doubled), [a: 500, b: 500])
    }

    func testNoSharesWithoutMembersOrAmount() {
        XCTAssertEqual(shares(cost(1000, paidBy: a, between: [])), [:])
        XCTAssertEqual(shares(cost(0, paidBy: a, between: [a, b])), [:])
        XCTAssertEqual(shares(cost(-500, paidBy: a, between: [a, b])), [:])
    }

    func testCustomShares() {
        XCTAssertEqual(shares(cost(1000, paidBy: a, between: [a, b], split: [a: 700, b: 300])), [a: 700, b: 300])
        var broken = cost(1000, paidBy: a, between: [a, b], split: [b: 1000])
        broken.split?["not a member"] = 50
        XCTAssertEqual(shares(broken), [b: 1000])
    }

    func testCustomSharesMatchLowerCaseIds() {
        let lower = Cost(name: "Cost", amount: 500, date: "2026-05-01", paidBy: a, between: [b], split: [b.uuidString.lowercased(): 500])
        XCTAssertEqual(shares(lower), [b: 500])
    }

    func testBalanceWhenThePayerShares() {
        XCTAssertEqual(balances([cost(3000, paidBy: a, between: [a, b, c])], []), [a: 2000, b: -1000, c: -1000])
    }

    func testBalanceWhenThePayerDoesNotShare() {
        XCTAssertEqual(balances([cost(2000, paidBy: a, between: [b, c])], []), [a: 2000, b: -1000, c: -1000])
    }

    func testBalanceOfACostOnlyForThePayerIsEmpty() {
        XCTAssertEqual(balances([cost(2000, paidBy: a, between: [a])], []), [:])
    }

    func testBalancesOfSeveralCostsAddUpToZero() {
        let costs = [
            cost(3000, paidBy: a, between: [a, b, c]),
            cost(1001, paidBy: b, between: [a, b, c, d]),
            cost(4567, paidBy: c, between: [a, d]),
            cost(800, paidBy: d, between: [b, c], split: [b: 200, c: 600]),
        ]
        let result = balances(costs, [settle(b, a, 300)])
        XCTAssertEqual(result, [a: -835, b: -149, c: 2717, d: -1733])
        XCTAssertEqual(result.values.reduce(0, +), 0)
    }

    func testCustomSplitThatDoesNotAddUpStaysBalanced() {
        let result = balances([cost(1000, paidBy: a, between: [a, b], split: [a: 100, b: 300])], [])
        XCTAssertEqual(result, [a: 300, b: -300])
    }

    func testSettlementsReduceDebts() {
        let costs = [cost(3000, paidBy: a, between: [a, b, c])]
        XCTAssertEqual(balances(costs, [settle(b, a, 1000)]), [a: 1000, c: -1000])
        XCTAssertEqual(balances(costs, [settle(b, a, 1000), settle(c, a, 1000)]), [:])
    }

    func testOverpayingSettlementTurnsIntoCredit() {
        let costs = [cost(3000, paidBy: a, between: [a, b, c])]
        XCTAssertEqual(balances(costs, [settle(b, a, 1500)]), [a: 500, b: 500, c: -1000])
    }

    func testSettlementsAloneMoveMoney() {
        XCTAssertEqual(balances([], [settle(a, b, 700)]), [a: 700, b: -700])
    }

    func testTransfersToOneCreditor() {
        XCTAssertEqual(transfers([a: 2000, b: -1000, c: -1000]), [
            Transfer(from: b, to: a, amount: 1000),
            Transfer(from: c, to: a, amount: 1000),
        ])
    }

    func testLargestDebtorPaysFirst() {
        XCTAssertEqual(transfers([a: 3000, b: -1000, c: -2000]), [
            Transfer(from: c, to: a, amount: 2000),
            Transfer(from: b, to: a, amount: 1000),
        ])
    }

    func testTransfersBetweenSeveralCreditorsAndDebtors() {
        let owed = [a: 500, b: 1500, c: -1200, d: -800]
        let result = transfers(owed)
        XCTAssertEqual(result, [
            Transfer(from: c, to: b, amount: 1200),
            Transfer(from: d, to: a, amount: 500),
            Transfer(from: d, to: b, amount: 300),
        ])
        XCTAssertLessThanOrEqual(result.count, owed.count - 1)
        XCTAssertEqual(applied(owed, result), [:])
    }

    func testMatchingAmountsNeedOneTransferEach() {
        XCTAssertEqual(transfers([a: 1000, b: -1000]), [Transfer(from: b, to: a, amount: 1000)])
        XCTAssertEqual(transfers([a: 1, b: -1]), [Transfer(from: b, to: a, amount: 1)])
    }

    func testTransfersAreDeterministic() {
        let owed = [d: 900, c: 900, b: -900, a: -900]
        let first = transfers(owed)
        XCTAssertEqual(first, [Transfer(from: a, to: c, amount: 900), Transfer(from: b, to: d, amount: 900)])
        for _ in 0..<20 {
            XCTAssertEqual(transfers(Dictionary(uniqueKeysWithValues: owed.shuffled().map { ($0.key, $0.value) })), first)
        }
    }

    func testNoTransfersWhenSettled() {
        XCTAssertEqual(transfers([:]), [])
        XCTAssertEqual(transfers([a: 500]), [])
        XCTAssertEqual(transfers([a: -500]), [])
    }

    func testTransfersSettleEveryScenario() {
        let costs = [
            cost(12_345, paidBy: a, between: [a, b, c, d]),
            cost(6_789, paidBy: b, between: [a, c]),
            cost(1_001, paidBy: c, between: [a, b, c]),
            cost(3_000, paidBy: d, between: [a, b, c, d], split: [a: 0, b: 1000, c: 1000, d: 1000]),
        ]
        let owed = balances(costs, [settle(c, a, 2000)])
        let result = transfers(owed)
        XCTAssertEqual(applied(owed, result), [:])
        XCTAssertLessThanOrEqual(result.count, owed.count - 1)
        XCTAssertTrue(result.allSatisfy { $0.amount > 0 && $0.from != $0.to })
    }

    func testOpenTransfersOfAProfileAfterMarkingAsPaid() {
        var profile = Profile(name: "Trip", members: [Member(id: a, name: "Anna"), Member(id: b, name: "Ben")], costs: [cost(5000, paidBy: a, between: [a, b])])
        let open = openTransfers(profile)
        XCTAssertEqual(open, [Transfer(from: b, to: a, amount: 2500)])
        profile.settlements.append(settle(b, a, 2500))
        XCTAssertEqual(openTransfers(profile), [])
    }

    func testCostsAndSettlementsDoNotChangeBudgetTotals() {
        let members = [Member(id: a, name: "Anna", income: 200_000), Member(id: b, name: "Ben")]
        let payments = [Payment(name: "Rent", amount: 90_000, date: "2026-05-01")]
        let plain = Profile(name: "Home", members: members, payments: payments)
        var split = plain
        split.costs = [cost(30_000, paidBy: a, between: [a, b])]
        split.settlements = [settle(b, a, 15_000)]
        XCTAssertEqual(month(split, "2026-05"), month(plain, "2026-05"))
        XCTAssertEqual(year(split, 2026), year(plain, 2026))
    }

    func testDraftRoundTripOfAnEqualCost() {
        let stored = cost(4321, paidBy: b, between: [a, b, c])
        let draft = CostDraft(stored)
        XCTAssertFalse(draft.custom)
        XCTAssertEqual(draft.amount, "43.21")
        XCTAssertEqual(draft.between, [a, b, c])
        XCTAssertEqual(draft.cost, stored)
    }

    func testDraftRoundTripOfACustomCost() {
        let stored = cost(1000, paidBy: a, between: [a, b], split: [a: 250, b: 750])
        let draft = CostDraft(stored)
        XCTAssertTrue(draft.custom)
        XCTAssertEqual(draft.customShares, [a: "2.50", b: "7.50"])
        XCTAssertEqual(draft.unassigned, 0)
        XCTAssertEqual(draft.cost, stored)
    }

    func testDraftCustomShares() {
        var draft = CostDraft(name: "  Dinner ", amount: "30", paidBy: a, between: [a, b, c], custom: true, customShares: [a: "10", b: "12,50"])
        XCTAssertEqual(draft.unassigned, 750)
        XCTAssertEqual(draft.cost.name, "Dinner")
        XCTAssertEqual(draft.cost.split, [a.uuidString: 1000, b.uuidString: 1250, c.uuidString: 0])
        XCTAssertEqual(costErrors(draft.cost), [.splitMismatch])
        draft.customShares[c] = "7.50"
        XCTAssertEqual(draft.unassigned, 0)
        XCTAssertEqual(costErrors(draft.cost), [])
        draft.customShares[c] = "abc"
        XCTAssertEqual(draft.cost.split?[c.uuidString], -1)
        XCTAssertEqual(costErrors(draft.cost), [.badAmount])
        draft.customShares[c] = "20"
        XCTAssertEqual(draft.unassigned, -1250)
    }

    func testDraftWithoutNameIsASharedCost() {
        let draft = CostDraft(amount: "5", paidBy: a, between: [a, b])
        XCTAssertEqual(draft.cost.name, tr("Shared cost"))
        XCTAssertNil(draft.cost.split)
    }

    func testDraftKeepsSharesOfMembersThatAreNotChosen() {
        let draft = CostDraft(amount: "10", paidBy: a, between: [a], custom: true, customShares: [a: "10", b: "5"])
        XCTAssertEqual(draft.cost.split, [a.uuidString: 1000])
        XCTAssertEqual(draft.unassigned, 0)
    }

    func testCostErrors() {
        XCTAssertEqual(costErrors(cost(1000, paidBy: a, between: [a, b])), [])
        XCTAssertEqual(costErrors(cost(0, paidBy: a, between: [a, b])), [.noAmount])
        XCTAssertEqual(costErrors(cost(1000, paidBy: a, between: [])), [.noSharers])
        var undated = cost(1000, paidBy: a, between: [a])
        undated.date = "2026-02-30"
        XCTAssertEqual(costErrors(undated), [.badDate])
        XCTAssertEqual(costErrors(cost(1000, paidBy: a, between: [a, b], split: [a: 500, b: 400])), [.splitMismatch])
        XCTAssertEqual(costErrors(cost(1000, paidBy: a, between: [a, b], split: [a: 1500, b: -500])), [.badAmount])
        XCTAssertEqual(costErrors(cost(1000, paidBy: a, between: [a, b], split: [a: 0, b: 1000])), [])
        XCTAssertEqual(costErrors(cost(0, paidBy: a, between: [], split: [:])), [.noAmount, .noSharers])
    }

    private var members: [Member] {
        [Member(id: a, name: "Anna", isYou: true), Member(id: b, name: "Ben"), Member(id: c, name: "Cleo"), Member(id: d, name: "Dan")]
    }

    func testMemberUsage() {
        let profile = Profile(name: "Trip", members: members, costs: [cost(1000, paidBy: a, between: [b]), cost(600, paidBy: a, between: [a, b, c])], settlements: [settle(c, a, 100)])
        XCTAssertEqual(memberUsage(a, profile).costs, 2)
        XCTAssertEqual(memberUsage(a, profile).settlements, 1)
        XCTAssertEqual(memberUsage(b, profile).costs, 2)
        XCTAssertEqual(memberUsage(c, profile).costs, 1)
        XCTAssertEqual(memberUsage(d, profile).costs, 0)
        XCTAssertEqual(memberUsage(d, profile).settlements, 0)
    }

    func testRemovingAMemberDeletesTheCostsTheyPaidAndTheirSettlements() {
        var profile = Profile(name: "Trip", members: members, costs: [cost(900, paidBy: b, between: [a, b, c]), cost(600, paidBy: a, between: [a, c])], settlements: [settle(b, a, 100), settle(c, a, 50)])
        removeMember(b, from: &profile)
        XCTAssertEqual(profile.members.map(\.id), [a, c, d])
        XCTAssertEqual(profile.costs.map(\.amount), [600])
        XCTAssertEqual(profile.settlements.map(\.from), [c])
        XCTAssertEqual(memberUsage(b, profile).costs, 0)
    }

    func testRemovingAMemberTakesTheirShareOutOfAnEqualSplit() {
        var profile = Profile(name: "Trip", members: members, costs: [cost(900, paidBy: a, between: [a, b, c])])
        removeMember(b, from: &profile)
        XCTAssertEqual(profile.costs[0].amount, 600)
        XCTAssertEqual(profile.costs[0].between, [a, c])
        XCTAssertEqual(shares(profile.costs[0]), [a: 300, c: 300])
        XCTAssertEqual(balances(profile.costs, profile.settlements).values.reduce(0, +), 0)
    }

    func testRemovingAMemberTakesTheirShareOutOfACustomSplit() {
        var profile = Profile(name: "Trip", members: members, costs: [cost(1000, paidBy: a, between: [a, b, c], split: [a: 200, b: 500, c: 300])])
        removeMember(b, from: &profile)
        XCTAssertEqual(profile.costs[0].amount, 500)
        XCTAssertEqual(shares(profile.costs[0]), [a: 200, c: 300])
        XCTAssertEqual(costErrors(profile.costs[0]), [])
    }

    func testRemovingAMemberFindsLowerCaseSplitKeys() {
        var odd = cost(1000, paidBy: a, between: [a, b])
        odd.split = [a.uuidString: 400, b.uuidString.lowercased(): 600]
        var profile = Profile(name: "Trip", members: members, costs: [odd])
        XCTAssertEqual(memberUsage(b, profile).costs, 1)
        removeMember(b, from: &profile)
        XCTAssertEqual(profile.costs[0].amount, 400)
        XCTAssertEqual(profile.costs[0].split, [a.uuidString: 400])
        XCTAssertEqual(balances(profile.costs, profile.settlements).values.reduce(0, +), 0)
    }

    func testRemovingTheOnlySharerDeletesTheCost() {
        var profile = Profile(name: "Trip", members: members, costs: [cost(1000, paidBy: a, between: [b]), cost(100, paidBy: a, between: [], split: [c: 100])])
        removeMember(b, from: &profile)
        removeMember(c, from: &profile)
        XCTAssertEqual(profile.costs, [])
    }

    func testYouAreNeverRemoved() {
        var profile = Profile(name: "Trip", members: [Member(id: b, name: "Ben"), Member(id: a, name: "Anna", isYou: true)], costs: [cost(1000, paidBy: a, between: [a, b])])
        removeMember(a, from: &profile)
        XCTAssertEqual(profile.members.map(\.id), [b, a])
        XCTAssertEqual(profile.costs.count, 1)
        removeMember(b, from: &profile)
        XCTAssertEqual(profile.members.map(\.id), [a])
        XCTAssertEqual(profile.costs.map(\.amount), [500])
    }
}
