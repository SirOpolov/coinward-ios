import XCTest
@testable import Coinward

final class PlanItemTests: XCTestCase {
    private let rent = Entry(name: "Rent", kind: .spending, amount: 90_000)
    private let salary = Entry(name: "Salary", kind: .income, amount: 300_000)
    private let savings = Entry(name: "Savings", kind: .saving, amount: 20_000)

    private func oldProfile() -> Profile {
        Profile(name: "Home", plans: [Plan(name: "Living costs", startMonth: "2026-01", endMonth: "2026-12", entries: [rent, salary, savings])])
    }

    func testOldPlansListEveryEntryWithItsMonths() {
        let items = planItems(oldProfile())
        XCTAssertEqual(items.map(\.entry.name), ["Rent", "Salary", "Savings"])
        XCTAssertTrue(items.allSatisfy { $0.startMonth == "2026-01" && $0.endMonth == "2026-12" })
    }

    func testNewItemGetsItsOwnPlan() {
        var profile = Profile(name: "Home")
        let item = PlanItem(entry: rent, startMonth: "2026-03")
        saveItem(item, in: &profile)
        XCTAssertEqual(profile.plans.count, 1)
        XCTAssertEqual(profile.plans[0].name, "Rent")
        XCTAssertEqual(profile.plans[0].startMonth, "2026-03")
        XCTAssertNil(profile.plans[0].endMonth)
        XCTAssertEqual(planItems(profile), [item])
    }

    func testEditingASingleItemKeepsItsPlan() {
        var profile = Profile(name: "Home")
        saveItem(PlanItem(entry: rent, startMonth: "2026-03"), in: &profile)
        let id = profile.plans[0].id
        var changed = rent
        changed.amount = 95_000
        saveItem(PlanItem(entry: changed, startMonth: "2026-04", endMonth: "2027-03"), in: &profile)
        XCTAssertEqual(profile.plans.count, 1)
        XCTAssertEqual(profile.plans[0].id, id)
        XCTAssertEqual(profile.plans[0].entries, [changed])
        XCTAssertEqual(profile.plans[0].endMonth, "2027-03")
    }

    func testEditingAnEntryOfAnOldPlanMovesItOut() {
        var profile = oldProfile()
        saveItem(PlanItem(entry: rent, startMonth: "2026-06", endMonth: "2026-12"), in: &profile)
        XCTAssertEqual(profile.plans.count, 2)
        XCTAssertEqual(profile.plans[0].entries, [salary, savings])
        XCTAssertEqual(profile.plans[1].entries, [rent])
        XCTAssertEqual(profile.plans[1].startMonth, "2026-06")
    }

    func testMovingOutWithTheSameMonthsKeepsEveryTotal() {
        let before = oldProfile()
        var after = before
        saveItem(PlanItem(entry: rent, startMonth: "2026-01", endMonth: "2026-12"), in: &after)
        for value in ["2025-12", "2026-01", "2026-06", "2026-12", "2027-01"] {
            XCTAssertEqual(month(after, value), month(before, value), value)
        }
    }

    func testRemovingTheLastEntryRemovesThePlan() {
        var profile = oldProfile()
        removeItem(rent.id, from: &profile)
        XCTAssertEqual(profile.plans[0].entries, [salary, savings])
        removeItem(salary.id, from: &profile)
        removeItem(savings.id, from: &profile)
        XCTAssertEqual(profile.plans, [])
    }

    func testItemErrors() {
        XCTAssertEqual(itemErrors(PlanItem(entry: rent, startMonth: "2026-01")), [])
        XCTAssertEqual(itemErrors(PlanItem(entry: Entry(kind: .spending), startMonth: "2026-01")), [.noName, .noAmount])
        XCTAssertEqual(itemErrors(PlanItem(entry: rent, startMonth: "2026-05", endMonth: "2026-04")), [.endBeforeStart])
        XCTAssertEqual(itemErrors(PlanItem(entry: rent, startMonth: "soon")), [.badMonth])
    }

    func testNewItemBelongsToTheDefaultMember() {
        let anna = Member(name: "Anna")
        let ben = Member(name: "Ben", isYou: true)
        let item = newItem(.spending, in: Profile(name: "Home", members: [anna, ben]), month: "2026-03")
        XCTAssertEqual(item.entry.kind, .spending)
        XCTAssertEqual(item.entry.memberId, ben.id)
        XCTAssertEqual(item.startMonth, "2026-03")
        XCTAssertNil(newItem(.saving, in: Profile(name: "Empty"), month: "2026-03").entry.memberId)
    }
}
