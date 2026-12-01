import XCTest
@testable import Coinward

final class ValidationTests: XCTestCase {
    private func validPlan() -> Plan {
        Plan(name: "Budget", startMonth: "2026-01", endMonth: "2026-12", entries: [Entry(name: "Rent", kind: .spending, amount: 90_000)])
    }

    func testEveryErrorHasAMessage() {
        for error in FormError.allCases {
            XCTAssertFalse(error.message.isEmpty, "\(error)")
        }
        XCTAssertEqual(Set(FormError.allCases.map(\.message)).count, FormError.allCases.count)
    }

    func testIsBlank() {
        XCTAssertTrue(isBlank(""))
        XCTAssertTrue(isBlank("  \n\t"))
        XCTAssertFalse(isBlank(" a "))
    }

    func testValidProfile() {
        let profile = Profile(name: "Home", members: [Member(name: "Anna", isYou: true), Member(name: "Ben")])
        XCTAssertEqual(profileErrors(profile), [])
    }

    func testProfileErrors() {
        XCTAssertEqual(profileErrors(Profile(name: "   ")), [.noName, .noMembers])
        XCTAssertEqual(profileErrors(Profile(name: "Trip", members: [Member(name: "Anna"), Member(name: " ")])), [.memberWithoutName])
        XCTAssertEqual(profileErrors(Profile(name: "Trip", members: [Member(name: "Anna", isYou: true), Member(name: "Ben", isYou: true)])), [.severalYou])
        XCTAssertEqual(profileErrors(Profile(name: "Trip", members: [Member(name: "Anna", isYou: false), Member(name: "Ben", isYou: true)])), [])
        XCTAssertEqual(profileErrors(Profile(name: "", members: [Member(name: "", isYou: true), Member(name: "", isYou: true)])), [.noName, .memberWithoutName, .severalYou])
    }

    func testMemberErrors() {
        XCTAssertEqual(memberErrors(Member(name: "Anna")), [])
        XCTAssertEqual(memberErrors(Member(name: "Anna", income: 250_000, incomes: [NamedIncome(name: "Side job", amount: 30_000)])), [])
        XCTAssertEqual(memberErrors(Member(name: " ")), [.noName])
        XCTAssertEqual(memberErrors(Member(name: "Anna", income: -1)), [.badAmount])
        XCTAssertEqual(memberErrors(Member(name: "Anna", incomes: [NamedIncome(name: "", amount: 100)])), [.incomeWithoutName])
        XCTAssertEqual(memberErrors(Member(name: "Anna", incomes: [NamedIncome(name: "Benefit", amount: 0)])), [.incomeWithoutName])
        XCTAssertEqual(memberErrors(Member(name: "", income: -1, incomes: [NamedIncome()])), [.noName, .badAmount, .incomeWithoutName])
        XCTAssertEqual(memberErrors(Member(name: "Anna", incomes: [])), [])
    }

    func testValidPlans() {
        XCTAssertEqual(planErrors(validPlan()), [])
        var open = validPlan()
        open.endMonth = nil
        XCTAssertEqual(planErrors(open), [])
        var single = validPlan()
        single.endMonth = single.startMonth
        XCTAssertEqual(planErrors(single), [])
    }

    func testPlanNeedsAName() {
        var plan = validPlan()
        plan.name = " \n"
        XCTAssertEqual(planErrors(plan), [.noName])
    }

    func testPlanNeedsAnEntry() {
        var plan = validPlan()
        plan.entries = []
        XCTAssertEqual(planErrors(plan), [.noEntries])
    }

    func testPlanEndNotBeforeStart() {
        var plan = validPlan()
        plan.endMonth = "2025-12"
        XCTAssertEqual(planErrors(plan), [.endBeforeStart])
        plan.startMonth = "2026-12"
        plan.endMonth = "2027-01"
        XCTAssertEqual(planErrors(plan), [])
    }

    func testPlanMonthsMustBeValid() {
        var plan = validPlan()
        plan.startMonth = ""
        XCTAssertEqual(planErrors(plan), [.badMonth])
        plan.startMonth = "2026-13"
        XCTAssertEqual(planErrors(plan), [.badMonth])
        plan.startMonth = "2026-01"
        plan.endMonth = "broken"
        XCTAssertEqual(planErrors(plan), [.badMonth])
    }

    func testPlanWithEveryProblem() {
        XCTAssertEqual(planErrors(Plan(name: "", startMonth: "2026-05", endMonth: "2026-04")), [.noName, .endBeforeStart, .noEntries])
    }

    func testEntryErrors() {
        XCTAssertEqual(entryErrors(Entry(name: "Rent", amount: 1)), [])
        XCTAssertEqual(entryErrors(Entry(name: "", amount: 100)), [.noName])
        XCTAssertEqual(entryErrors(Entry(name: "Rent", amount: 0)), [.noAmount])
        XCTAssertEqual(entryErrors(Entry(name: "Rent", amount: -5)), [.noAmount])
        XCTAssertEqual(entryErrors(Entry()), [.noName, .noAmount])
    }

    func testValidPayments() {
        XCTAssertEqual(paymentErrors(Payment(name: "Coffee", amount: 350, date: "2026-03-02")), [])
        XCTAssertEqual(paymentErrors(Payment(amount: 350, date: "2026-03-02")), [])
        XCTAssertEqual(paymentErrors(Payment(name: "Rent", amount: 90_000, date: "2026-01-01", every: 1)), [])
        XCTAssertEqual(paymentErrors(Payment(name: "Rent", amount: 90_000, date: "2026-01-31", every: 3, end: "2026-01")), [])
        XCTAssertEqual(paymentErrors(Payment(name: "Rent", amount: 90_000, date: "2028-02-29", every: 12, end: "2030-02")), [])
    }

    func testPaymentNeedsAnAmount() {
        XCTAssertEqual(paymentErrors(Payment(amount: 0, date: "2026-03-02")), [.noAmount])
        XCTAssertEqual(paymentErrors(Payment(amount: -1, date: "2026-03-02")), [.noAmount])
    }

    func testPaymentNeedsAValidDate() {
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "")), [.badDate])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-02-30")), [.badDate])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03")), [.badDate])
    }

    func testRecurringPaymentRules() {
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03-02", every: 0)), [.badInterval])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03-02", every: -2)), [.badInterval])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03-02", every: 1, end: "2026-02")), [.endBeforeStart])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03-02", every: 1, end: "2026-3")), [.badMonth])
        XCTAssertEqual(paymentErrors(Payment(amount: 100, date: "2026-03-02", every: 1, end: "2026-03")), [])
    }

    func testPaymentWithEveryProblem() {
        XCTAssertEqual(paymentErrors(Payment(amount: 0, date: "nope", every: 0, end: "bad")), [.noAmount, .badDate, .badInterval, .badMonth])
        XCTAssertEqual(paymentErrors(Payment(amount: 0, date: "nope", every: 1, end: "2020-01")), [.noAmount, .badDate])
    }

    func testTemporaryProfileErrors() {
        let members = [Member(name: "Anna", isYou: true)]
        var trip = Profile(name: "Trip", members: members, expires: "2026-05-10")
        trip.starts = "2026-05-03"
        trip.limit = 90_000
        XCTAssertEqual(profileErrors(trip), [])
        trip.starts = "2026-05-11"
        XCTAssertEqual(profileErrors(trip), [.endBeforeStart])
        trip.starts = "2026-05-10"
        trip.limit = -1
        XCTAssertEqual(profileErrors(trip), [.badAmount])
    }
}
