import XCTest
@testable import Coinward
import GlassCore

final class PaymentDraftTests: XCTestCase {
    func testRoundTripOneTime() {
        let payment = Payment(name: "Coffee", amount: 350, date: "2026-03-02", memberId: UUID(), category: "Food")
        XCTAssertEqual(PaymentDraft(payment).payment, payment)
    }

    func testRoundTripRecurring() {
        let payment = Payment(name: "Insurance", amount: 12_000, date: "2026-01-31", every: 3, end: "2026-12")
        let draft = PaymentDraft(payment)
        XCTAssertTrue(draft.repeats)
        XCTAssertEqual(draft.every, 3)
        XCTAssertTrue(draft.hasEnd)
        XCTAssertEqual(draft.end, "2026-12")
        XCTAssertEqual(draft.amount, "120")
        XCTAssertEqual(draft.payment, payment)
    }

    func testRoundTripMoneyIn() {
        let payment = Payment(name: "Refund", amount: 5_000, date: "2026-03-02", isIncoming: true)
        let draft = PaymentDraft(payment)
        XCTAssertTrue(draft.incoming)
        XCTAssertEqual(draft.payment, payment)
        var out = draft
        out.incoming = false
        XCTAssertNil(out.payment.isIncoming)
    }

    func testUnnamedMoneyIn() {
        var draft = PaymentDraft()
        draft.amount = "5"
        draft.incoming = true
        XCTAssertEqual(draft.payment.name, tr("Money in"))
    }

    func testRoundTripLeapDay() {
        let payment = Payment(name: "Leap", amount: 1, date: "2028-02-29", every: 12)
        XCTAssertEqual(PaymentDraft(payment).payment, payment)
    }

    func testDraftOfOneTimePaymentDefaultsTheRepeatOptions() {
        let draft = PaymentDraft(Payment(name: "Coffee", amount: 350, date: "2026-03-02"))
        XCTAssertFalse(draft.repeats)
        XCTAssertEqual(draft.every, 1)
        XCTAssertFalse(draft.hasEnd)
        XCTAssertEqual(draft.end, "2026-03")
        XCTAssertEqual(draft.category, "")
    }

    func testNewPaymentHasNoAmountText() {
        XCTAssertEqual(PaymentDraft(Payment(date: "2026-03-02")).amount, "")
    }

    func testRepeatOptionsOnlyCountWhenRepeating() {
        var draft = PaymentDraft()
        draft.amount = "5"
        draft.every = 4
        draft.hasEnd = true
        draft.end = "2030-01"
        XCTAssertNil(draft.payment.every)
        XCTAssertNil(draft.payment.end)
        draft.repeats = true
        XCTAssertEqual(draft.payment.every, 4)
        XCTAssertEqual(draft.payment.end, "2030-01")
        draft.hasEnd = false
        XCTAssertNil(draft.payment.end)
    }

    func testNameFallsBackToCategoryThenExpense() {
        var draft = PaymentDraft()
        draft.amount = "3,50"
        draft.name = "  "
        draft.category = " Food "
        XCTAssertEqual(draft.payment.name, "Food")
        XCTAssertEqual(draft.payment.category, "Food")
        draft.category = ""
        XCTAssertEqual(draft.payment.name, String(localized: "Expense"))
        XCTAssertNil(draft.payment.category)
        draft.name = " Lunch "
        XCTAssertEqual(draft.payment.name, "Lunch")
        XCTAssertEqual(draft.payment.amount, 350)
    }

    func testBadAmountTextIsRejected() {
        var draft = PaymentDraft()
        draft.amount = "1,234"
        XCTAssertEqual(draft.payment.amount, 0)
        XCTAssertEqual(paymentErrors(draft.payment), [.noAmount])
        draft.amount = ""
        XCTAssertEqual(paymentErrors(draft.payment), [.noAmount])
        draft.amount = "12.5"
        XCTAssertEqual(paymentErrors(draft.payment), [])
    }

    func testQuickExpenseIsDatedToday() {
        var draft = PaymentDraft()
        draft.amount = "2"
        XCTAssertEqual(draft.payment.date, isoDay(.now))
        XCTAssertNil(draft.payment.every)
        XCTAssertFalse(due([draft.payment], isoMonth(.now)).isEmpty)
    }

    func testEndBeforeFirstPaymentIsRejected() {
        var draft = PaymentDraft(Payment(name: "Rent", amount: 100, date: "2026-05-01", every: 1))
        draft.hasEnd = true
        draft.end = "2026-04"
        XCTAssertEqual(paymentErrors(draft.payment), [.endBeforeStart])
    }

    func testIntervalAndRecurringText() {
        XCTAssertEqual(intervalText(1), String(localized: "Every month"))
        XCTAssertEqual(intervalText(3), String(localized: "Every \(3) months"))
        let open = recurringText(Payment(name: "Rent", amount: 1, date: "2026-03-01", every: 1))
        XCTAssertTrue(open.contains(monthName("2026-03")))
        XCTAssertTrue(open.contains(intervalText(1)))
        let closed = recurringText(Payment(name: "Rent", amount: 1, date: "2026-03-01", every: 2, end: "2026-12"))
        XCTAssertTrue(closed.contains(monthName("2026-12")))
        XCTAssertTrue(closed.contains(intervalText(2)))
    }

    func testPlanRangeAndTotals() {
        let plan = Plan(name: "Budget", startMonth: "2026-01", endMonth: "2026-06", entries: [
            Entry(name: "Salary", kind: .income, amount: 300_000),
            Entry(name: "Rent", kind: .spending, amount: 90_000),
            Entry(name: "Food", kind: .spending, amount: 40_000),
            Entry(name: "ETF", kind: .saving, amount: 20_000),
        ])
        XCTAssertEqual(planTotal(plan, .income), 300_000)
        XCTAssertEqual(planTotal(plan, .spending), 130_000)
        XCTAssertEqual(planTotal(plan, .saving), 20_000)
        XCTAssertTrue(planRange(plan).contains(monthName("2026-06")))
        XCTAssertFalse(planRange(Plan(name: "Open", startMonth: "2026-01")).contains(monthName("2026-06")))
    }

    func testIsUntouched() {
        XCTAssertTrue(PaymentDraft().isUntouched)
        XCTAssertTrue(PaymentDraft(date: Date(timeIntervalSince1970: 0), memberId: UUID()).isUntouched)
        XCTAssertFalse(PaymentDraft(amount: "5").isUntouched)
        XCTAssertFalse(PaymentDraft(name: "Coffee").isUntouched)
        XCTAssertFalse(PaymentDraft(category: "Food").isUntouched)
        XCTAssertFalse(PaymentDraft(repeats: true).isUntouched)
    }
}
