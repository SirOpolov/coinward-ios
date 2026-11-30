import XCTest
@testable import Coinward

final class BudgetTests: XCTestCase {
    private func make(income: Int = 0, plans: [Plan] = [], payments: [Payment] = []) -> Profile {
        Profile(name: "Test", members: income > 0 ? [Member(name: "Anna", income: income)] : [], plans: plans, payments: payments)
    }

    private func pay(_ amount: Int, _ date: String, every: Int? = nil, end: String? = nil) -> Payment {
        Payment(name: "Payment", amount: amount, date: date, every: every, end: end)
    }

    private func plan(_ start: String, _ end: String? = nil, _ entries: [Entry] = []) -> Plan {
        Plan(name: "Plan", startMonth: start, endMonth: end, entries: entries)
    }

    private func dueMonths(_ payment: Payment, _ months: [String]) -> [String] {
        months.filter { !due([payment], $0).isEmpty }
    }

    func testMonthStrings() {
        XCTAssertEqual(ym(year: 2026, month: 1), "2026-01")
        XCTAssertEqual(ym(year: 2026, month: 12), "2026-12")
        XCTAssertEqual(yearMonth("2026-03")?.year, 2026)
        XCTAssertEqual(yearMonth("2026-03")?.month, 3)
        XCTAssertEqual(yearMonth("2026-03-15")?.month, 3)
        XCTAssertNil(yearMonth("2026-13"))
        XCTAssertNil(yearMonth("2026-00"))
        XCTAssertNil(yearMonth("2026"))
        XCTAssertNil(yearMonth(""))
        XCTAssertNil(yearMonth("abc-de"))
        XCTAssertNil(yearMonth("26-01"))
        XCTAssertNil(yearMonth("2026-01-02-03"))
    }

    func testAddMonths() {
        XCTAssertEqual(addMonths("2026-12", 1), "2027-01")
        XCTAssertEqual(addMonths("2026-01", -1), "2025-12")
        XCTAssertEqual(addMonths("2026-05", 0), "2026-05")
        XCTAssertEqual(addMonths("2026-05", 24), "2028-05")
        XCTAssertEqual(addMonths("2026-01", -13), "2024-12")
        XCTAssertEqual(addMonths("2026-11", 14), "2028-01")
    }

    func testMonthsBetween() {
        XCTAssertEqual(monthsBetween("2025-11", "2026-02"), 3)
        XCTAssertEqual(monthsBetween("2026-02", "2025-11"), -3)
        XCTAssertEqual(monthsBetween("2026-02", "2026-02"), 0)
        XCTAssertEqual(monthsBetween("2016-01", "2026-01"), 120)
    }

    func testDays() throws {
        let leap = try XCTUnwrap(parseDay("2028-02-29"))
        XCTAssertEqual(isoDay(leap), "2028-02-29")
        XCTAssertEqual(isoMonth(leap), "2028-02")
        XCTAssertNil(parseDay("2027-02-29"))
        XCTAssertNil(parseDay("2026-13-01"))
        XCTAssertNil(parseDay("2026-04-31"))
        XCTAssertNil(parseDay("2026-04"))
        XCTAssertEqual(isoDay(try XCTUnwrap(parseDay("2026-12-31"))), "2026-12-31")
    }

    func testOneTimeOnlyInItsMonth() {
        let payment = pay(500, "2026-03-31")
        XCTAssertEqual(dueMonths(payment, ["2026-02", "2026-03", "2026-04", "2027-03"]), ["2026-03"])
    }

    func testOneTimeOnLeapDay() {
        XCTAssertEqual(dueMonths(pay(100, "2028-02-29"), ["2028-01", "2028-02", "2028-03", "2029-02"]), ["2028-02"])
    }

    func testRecurringEveryMonth() {
        let payment = pay(100, "2026-01-31", every: 1)
        XCTAssertEqual(dueMonths(payment, ["2025-12", "2026-01", "2026-02", "2026-12", "2027-01", "2036-06"]), ["2026-01", "2026-02", "2026-12", "2027-01", "2036-06"])
    }

    func testRecurringEveryThreeMonthsOverYearEnd() {
        let payment = pay(100, "2026-11-01", every: 3)
        let months = (0..<9).map { addMonths("2026-10", $0) }
        XCTAssertEqual(dueMonths(payment, months), ["2026-11", "2027-02", "2027-05"])
    }

    func testRecurringEveryTwelveMonths() {
        let payment = pay(100, "2024-02-29", every: 12)
        let months = (0..<60).map { addMonths("2024-01", $0) }
        XCTAssertEqual(dueMonths(payment, months), ["2024-02", "2025-02", "2026-02", "2027-02", "2028-02"])
    }

    func testRecurringEndIsInclusive() {
        let payment = pay(100, "2026-01-10", every: 1, end: "2026-03")
        XCTAssertEqual(dueMonths(payment, ["2026-01", "2026-02", "2026-03", "2026-04"]), ["2026-01", "2026-02", "2026-03"])
    }

    func testRecurringEndNotOnInterval() {
        let payment = pay(100, "2026-01-10", every: 2, end: "2026-04")
        XCTAssertEqual(dueMonths(payment, ["2026-01", "2026-02", "2026-03", "2026-04", "2026-05"]), ["2026-01", "2026-03"])
    }

    func testRecurringEndInStartMonth() {
        XCTAssertEqual(dueMonths(pay(100, "2026-05-01", every: 1, end: "2026-05"), ["2026-04", "2026-05", "2026-06"]), ["2026-05"])
    }

    func testRecurringEndBeforeStartIsNeverDue() {
        XCTAssertEqual(dueMonths(pay(100, "2026-05-01", every: 1, end: "2026-04"), ["2026-04", "2026-05", "2026-06"]), [])
    }

    func testInvalidIntervalCountsAsOneTime() {
        XCTAssertEqual(dueMonths(pay(100, "2026-05-01", every: 0), ["2026-05", "2026-06"]), ["2026-05"])
        XCTAssertEqual(dueMonths(pay(100, "2026-05-01", every: -3), ["2026-05", "2026-08"]), ["2026-05"])
    }

    func testMalformedDateIsNeverDue() {
        XCTAssertEqual(dueMonths(pay(100, "", every: 1), ["0000-01", "2026-01"]), [])
        XCTAssertEqual(dueMonths(pay(100, "soon"), ["2026-01"]), [])
    }

    func testDueKeepsOrderAndFilters() {
        let a = pay(1, "2026-01-01")
        let b = pay(2, "2026-02-01")
        let c = pay(3, "2025-11-01", every: 1)
        XCTAssertEqual(due([a, b, c], "2026-01").map(\.amount), [1, 3])
    }

    func testPlanBounds() {
        let profile = make(plans: [plan("2026-03", "2026-06", [Entry(kind: .income, amount: 1000)])])
        XCTAssertEqual(month(profile, "2026-02").income, 0)
        XCTAssertEqual(month(profile, "2026-03").income, 1000)
        XCTAssertEqual(month(profile, "2026-06").income, 1000)
        XCTAssertEqual(month(profile, "2026-07").income, 0)
    }

    func testOpenPlanRunsForever() {
        let open = plan("2026-03")
        XCTAssertFalse(isActive(open, "2026-02"))
        XCTAssertTrue(isActive(open, "2026-03"))
        XCTAssertTrue(isActive(open, "2099-12"))
    }

    func testPlanEndBeforeStartNeverRuns() {
        let broken = plan("2026-06", "2026-03")
        XCTAssertFalse(isActive(broken, "2026-03"))
        XCTAssertFalse(isActive(broken, "2026-06"))
        XCTAssertFalse(isActive(plan(""), "2026-01"))
    }

    func testIncomeRule() {
        var profile = make(plans: [plan("2026-01", nil, [
            Entry(kind: .income, amount: 5_000),
            Entry(kind: .spending, amount: 70_000),
            Entry(kind: .saving, amount: 20_000),
        ])])
        profile.members = [
            Member(name: "Anna", income: 300_000, incomes: [NamedIncome(name: "Side job", amount: 20_000)]),
            Member(name: "Ben", income: 150_000),
            Member(name: "Trip friend"),
        ]
        let totals = month(profile, "2026-01")
        XCTAssertEqual(totals.income, 475_000)
        XCTAssertEqual(totals.fixed, 70_000)
        XCTAssertEqual(totals.saving, 20_000)
        XCTAssertEqual(totals.spent, 0)
        XCTAssertEqual(totals.left, 385_000)
    }

    func testFixedCostsReduceLeftInEveryActiveMonth() {
        let profile = make(income: 1000, plans: [plan("2026-01", "2026-02", [Entry(kind: .spending, amount: 800)])])
        XCTAssertEqual(month(profile, "2026-01").left, 200)
        XCTAssertEqual(month(profile, "2026-02").left, 400)
        XCTAssertEqual(month(profile, "2026-03").fixed, 0)
        XCTAssertEqual(month(profile, "2026-03").left, 1400)
    }

    func testFixedCostsAndExpensesBothCount() {
        let profile = make(income: 1000, plans: [plan("2026-01", nil, [
            Entry(kind: .spending, amount: 200),
            Entry(kind: .spending, amount: 100),
            Entry(kind: .saving, amount: 100),
        ])], payments: [pay(700, "2026-01-10")])
        let january = month(profile, "2026-01")
        XCTAssertEqual(january.fixed, 300)
        XCTAssertEqual(january.spent, 700)
        XCTAssertEqual(january.left, -100)
        XCTAssertEqual(month(profile, "2026-02").overspendIn, 100)
        XCTAssertEqual(month(profile, "2026-02").left, 500)
    }

    func testEmptyProfile() {
        let profile = make()
        XCTAssertNil(firstMonth(profile))
        XCTAssertEqual(month(profile, "2026-01"), MonthTotals(month: "2026-01"))
        let totals = year(profile, 2026)
        XCTAssertEqual(totals.months.count, 12)
        XCTAssertEqual(totals.months.map(\.month).first, "2026-01")
        XCTAssertEqual(totals.months.map(\.month).last, "2026-12")
        XCTAssertEqual(totals.income, 0)
        XCTAssertEqual(totals.left, 0)
        XCTAssertEqual(savedTotal(profile, upTo: "2026-12"), 0)
    }

    func testFirstMonth() {
        let profile = make(plans: [plan("2026-03"), plan("broken")], payments: [pay(1, "2025-11-20"), pay(1, "")])
        XCTAssertEqual(firstMonth(profile), "2025-11")
    }

    func testLeftoverCarriesIn() {
        let profile = make(income: 1000, plans: [plan("2026-01")], payments: [pay(300, "2026-01-05")])
        XCTAssertEqual(month(profile, "2026-01").left, 700)
        let february = month(profile, "2026-02")
        XCTAssertEqual(february.carryIn, 700)
        XCTAssertEqual(february.overspendIn, 0)
        XCTAssertEqual(february.left, 1700)
    }

    func testOverspendCarriesIntoNextMonth() {
        let profile = make(payments: [pay(500, "2026-01-05")])
        XCTAssertEqual(month(profile, "2026-01").left, -500)
        let february = month(profile, "2026-02")
        XCTAssertEqual(february.carryIn, 0)
        XCTAssertEqual(february.overspendIn, 500)
        XCTAssertEqual(february.left, -500)
    }

    func testChainOverThreeMonths() {
        let profile = make(income: 1000, payments: [pay(1500, "2026-01-05"), pay(200, "2026-02-05")])
        let january = month(profile, "2026-01")
        let february = month(profile, "2026-02")
        let march = month(profile, "2026-03")
        XCTAssertEqual(january.carryIn, 0)
        XCTAssertEqual(january.left, -500)
        XCTAssertEqual(february.overspendIn, 500)
        XCTAssertEqual(february.left, 300)
        XCTAssertEqual(march.carryIn, 300)
        XCTAssertEqual(march.overspendIn, 0)
        XCTAssertEqual(march.left, 1300)
    }

    func testWithoutCarryShowsOnlyTheMonth() {
        let profile = make(income: 1000, plans: [plan("2026-01", nil, [Entry(kind: .spending, amount: 200)])], payments: [pay(1500, "2026-01-05"), pay(100, "2026-03-05")])
        let march = month(profile, "2026-03")
        XCTAssertEqual(march.overspendIn, 0)
        XCTAssertEqual(march.carryIn, 100)
        XCTAssertEqual(march.left, 800)
        let own = march.withoutCarry
        XCTAssertEqual(own.carryIn, 0)
        XCTAssertEqual(own.overspendIn, 0)
        XCTAssertEqual(own.income, march.income)
        XCTAssertEqual(own.fixed, march.fixed)
        XCTAssertEqual(own.spent, march.spent)
        XCTAssertEqual(own.left, 700)
        XCTAssertEqual(month(profile, "2026-01").withoutCarry.left, -700)
        XCTAssertEqual(month(profile, "2026-02").withoutCarry.left, 800)
    }

    func testOwnMonthsAddUpToTheYear() {
        let profile = make(income: 1000, plans: [plan("2025-06", nil, [Entry(kind: .spending, amount: 300), Entry(kind: .saving, amount: 50)])], payments: [pay(2000, "2025-11-01"), pay(400, "2026-02-01", every: 2), pay(90, "2026-07-14")])
        let totals = year(profile, 2026)
        let own = totals.months.map(\.withoutCarry.left).reduce(0, +)
        XCTAssertEqual(totals.carryIn - totals.overspendIn + own, totals.left)
        for item in totals.months {
            XCTAssertEqual(item.withoutCarry.left, item.income - item.fixed - item.spent - item.saving)
        }
    }

    func testSavingReducesLeftAndCarry() {
        let profile = make(income: 1000, plans: [plan("2026-01", nil, [Entry(kind: .saving, amount: 400)])])
        XCTAssertEqual(month(profile, "2026-01").left, 600)
        XCTAssertEqual(month(profile, "2026-02").carryIn, 600)
    }

    func testMonthsBeforeFirstMonthHaveNoCarry() {
        let profile = make(income: 1000, payments: [pay(100, "2026-06-01")])
        let may = month(profile, "2026-05")
        XCTAssertEqual(may.carryIn, 0)
        XCTAssertEqual(may.overspendIn, 0)
        XCTAssertEqual(month(profile, "2026-06").carryIn, 0)
        XCTAssertEqual(month(profile, "2026-07").carryIn, 900)
    }

    func testDecemberCarriesIntoJanuary() {
        let profile = make(income: 1000, payments: [pay(250, "2026-12-24")])
        let december = month(profile, "2026-12")
        let january = month(profile, "2027-01")
        XCTAssertEqual(january.carryIn, december.left)
    }

    func testYearCarryFromPreviousDecember() {
        let profile = make(income: 1000, plans: [plan("2025-01")], payments: [pay(300, "2025-03-01", every: 1)])
        let previous = month(profile, "2025-12")
        let totals = year(profile, 2026)
        XCTAssertEqual(previous.left, 12 * 1000 - 10 * 300)
        XCTAssertEqual(totals.carryIn, previous.left)
        XCTAssertEqual(totals.overspendIn, 0)
        XCTAssertEqual(totals.months[0], month(profile, "2026-01"))
    }

    func testYearSumsAndLeft() {
        let profile = make(income: 2000, plans: [plan("2026-01", nil, [Entry(kind: .saving, amount: 100), Entry(kind: .spending, amount: 50)])], payments: [pay(300, "2026-01-01", every: 3)])
        let totals = year(profile, 2026)
        XCTAssertEqual(totals.income, 24_000)
        XCTAssertEqual(totals.saving, 1200)
        XCTAssertEqual(totals.fixed, 600)
        XCTAssertEqual(totals.spent, 1200)
        XCTAssertEqual(totals.left, 24_000 - 1200 - 1200 - 600)
        XCTAssertEqual(totals.left, totals.months[11].left)
        XCTAssertEqual(totals.months, (1...12).map { month(profile, ym(year: 2026, month: $0)) })
    }

    func testNegativeCarryChainOverAYear() {
        let profile = make(payments: [pay(100, "2026-01-01", every: 1)])
        let totals = year(profile, 2026)
        XCTAssertEqual(totals.months.map(\.left), (1...12).map { -100 * $0 })
        XCTAssertEqual(totals.months[11].overspendIn, 1100)
        XCTAssertEqual(totals.left, -1200)
        let next = year(profile, 2027)
        XCTAssertEqual(next.overspendIn, 1200)
        XCTAssertEqual(next.carryIn, 0)
        XCTAssertEqual(next.left, -2400)
    }

    func testOverspendRecoversLater() {
        let profile = make(income: 1000, payments: [pay(3500, "2026-01-01")])
        let lefts = year(profile, 2026).months.map(\.left)
        XCTAssertEqual(Array(lefts.prefix(5)), [-2500, -1500, -500, 500, 1500])
        XCTAssertEqual(month(profile, "2026-04").overspendIn, 500)
        XCTAssertEqual(month(profile, "2026-05").carryIn, 500)
    }

    func testSavedTotal() {
        let profile = make(plans: [
            plan("2026-01", "2026-06", [Entry(kind: .saving, amount: 100), Entry(kind: .spending, amount: 50)]),
            plan("2026-04", nil, [Entry(kind: .saving, amount: 10)]),
            plan("2026-09", "2026-08", [Entry(kind: .saving, amount: 1_000)]),
        ])
        XCTAssertEqual(savedTotal(profile, upTo: "2025-12"), 0)
        XCTAssertEqual(savedTotal(profile, upTo: "2026-01"), 100)
        XCTAssertEqual(savedTotal(profile, upTo: "2026-03"), 300)
        XCTAssertEqual(savedTotal(profile, upTo: "2026-12"), 600 + 90)
        XCTAssertEqual(savedTotal(profile, upTo: "2036-03"), 600 + 120 * 10)
    }

    func testSavedTotalMatchesMonthlySums() {
        let profile = make(plans: [plan("2026-02", "2026-11", [Entry(kind: .saving, amount: 7)])])
        let sum = (1...12).map { month(profile, ym(year: 2026, month: $0)).saving }.reduce(0, +)
        XCTAssertEqual(savedTotal(profile, upTo: "2026-12"), sum)
    }

    func testLargeValuesOverACentury() {
        let income = 100_000_000_000
        let profile = make(income: income, plans: [plan("1926-01")])
        let totals = month(profile, "2026-01")
        XCTAssertEqual(totals.carryIn, 1200 * income)
        XCTAssertEqual(totals.left, 1201 * income)
    }

    func testDailyExpensesForTenYears() throws {
        var payments: [Payment] = []
        let start = try XCTUnwrap(parseDay("2016-01-01"))
        for offset in 0..<3653 {
            let day = try XCTUnwrap(Calendar(identifier: .gregorian).date(byAdding: .day, value: offset, to: start))
            payments.append(pay(100, isoDay(day)))
        }
        let profile = make(income: 100_000, payments: payments)
        XCTAssertEqual(year(profile, 2020).spent, 366 * 100)
        XCTAssertEqual(year(profile, 2025).spent, 365 * 100)
        XCTAssertEqual(month(profile, "2024-02").spent, 29 * 100)
        XCTAssertEqual(year(profile, 2026).carryIn, 120 * 100_000 - 3653 * 100)
    }

    func testYearMatchesMonthBeforeTheFirstMonth() {
        let profile = make(income: 1000, payments: [pay(2500, "2026-03-10")])
        let totals = year(profile, 2026)
        XCTAssertEqual(totals.months, (1...12).map { month(profile, ym(year: 2026, month: $0)) })
        XCTAssertEqual(totals.months[1].carryIn, 0)
        XCTAssertEqual(totals.months[3].overspendIn, 1500)
    }

    func testYearOfAProfileWithOnlyIncomeHasNoCarry() {
        let profile = make(income: 1000)
        let totals = year(profile, 2026)
        XCTAssertEqual(totals.months, (1...12).map { month(profile, ym(year: 2026, month: $0)) })
        XCTAssertTrue(totals.months.allSatisfy { $0.carryIn == 0 && $0.left == 1000 })
    }

    func testDaysInMonth() {
        XCTAssertEqual(daysInMonth("2026-01"), 31)
        XCTAssertEqual(daysInMonth("2026-02"), 28)
        XCTAssertEqual(daysInMonth("2028-02"), 29)
        XCTAssertEqual(daysInMonth("2000-02"), 29)
        XCTAssertEqual(daysInMonth("1900-02"), 28)
        XCTAssertEqual(daysInMonth("2026-04"), 30)
        XCTAssertEqual(daysInMonth("2026-06"), 30)
        XCTAssertEqual(daysInMonth("2026-09"), 30)
        XCTAssertEqual(daysInMonth("2026-11"), 30)
        XCTAssertEqual(daysInMonth("2026-12"), 31)
        XCTAssertEqual(daysInMonth("broken"), 30)
    }

    func testOccurrenceDay() {
        XCTAssertEqual(occurrenceDay(pay(1, "2026-01-15", every: 1), "2026-03"), "2026-03-15")
        XCTAssertEqual(occurrenceDay(pay(1, "2026-01-31", every: 1), "2026-04"), "2026-04-30")
        XCTAssertEqual(occurrenceDay(pay(1, "2026-01-31", every: 1), "2026-02"), "2026-02-28")
        XCTAssertEqual(occurrenceDay(pay(1, "2028-01-30", every: 1), "2028-02"), "2028-02-29")
        XCTAssertEqual(occurrenceDay(pay(1, "2026-01-01"), "2026-01"), "2026-01-01")
        XCTAssertEqual(occurrenceDay(pay(1, "2026-01"), "2026-01"), "2026-01-01")
    }

    func testTimelineGroupsByDay() {
        let rent = pay(90_000, "2026-01-01", every: 1)
        let coffee = Payment(name: "Coffee", amount: 350, date: "2026-03-15")
        let lunch = Payment(name: "Lunch", amount: 1200, date: "2026-03-15")
        let gym = pay(3000, "2026-01-31", every: 1)
        let old = Payment(name: "Old", amount: 500, date: "2026-02-15")
        let days = timeline([coffee, gym, old, rent, lunch], "2026-03")
        XCTAssertEqual(days.map(\.day), ["2026-03-01", "2026-03-15", "2026-03-31"])
        XCTAssertEqual(days[0].payments, [rent])
        XCTAssertEqual(days[1].payments, [coffee, lunch])
        XCTAssertEqual(days[1].total, 1550)
        XCTAssertEqual(days[2].payments, [gym])
        XCTAssertEqual(days.map(\.id), days.map(\.day))
    }

    func testTimelineClampsToShortMonths() {
        let gym = pay(3000, "2026-01-31", every: 1)
        let insurance = pay(100, "2026-01-30", every: 1)
        let days = timeline([gym, insurance], "2026-02")
        XCTAssertEqual(days.count, 1)
        XCTAssertEqual(days[0].day, "2026-02-28")
        XCTAssertEqual(days[0].payments, [gym, insurance])
    }

    func testTimelineOnlyHoldsDuePayments() {
        let quarterly = pay(100, "2026-01-10", every: 3)
        XCTAssertTrue(timeline([quarterly], "2026-02").isEmpty)
        XCTAssertEqual(timeline([quarterly], "2026-04").map(\.day), ["2026-04-10"])
        XCTAssertTrue(timeline([], "2026-04").isEmpty)
        XCTAssertEqual(timeline([quarterly], "2026-04").reduce(0) { $0 + $1.total }, month(make(payments: [quarterly]), "2026-04").spent)
    }
}
