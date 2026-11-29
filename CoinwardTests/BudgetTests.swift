import XCTest
@testable import Coinward

final class BudgetTests: XCTestCase {
    func testParseCents() {
        XCTAssertEqual(Format.parseCents("12.50"), 1250)
        XCTAssertEqual(Format.parseCents("100"), 10000)
        XCTAssertEqual(Format.parseCents("0.99"), 99)
        XCTAssertEqual(Format.parseCents("1,50"), 150)
        XCTAssertNil(Format.parseCents("abc"))
        XCTAssertNil(Format.parseCents("-5"))
    }

    func testCentsToText() {
        XCTAssertEqual(Format.centsToText(1250), "12.50")
        XCTAssertEqual(Format.centsToText(10000), "100")
        XCTAssertEqual(Format.centsToText(99), "0.99")
        XCTAssertEqual(Format.centsToText(0), "0")
    }

    func testFormatCents() {
        let result = Format.cents(1250, currency: "EUR")
        XCTAssertTrue(result.contains("12"))
    }

    func testMonthName() {
        let name = Format.monthName(year: 2026, month: 1)
        XCTAssertFalse(name.isEmpty)
    }

    func testShortMonth() {
        let name = Format.shortMonth(month: 1)
        XCTAssertFalse(name.isEmpty)
    }

    func testYmString() {
        XCTAssertEqual(Budget.ymString(year: 2026, month: 1), "2026-01")
        XCTAssertEqual(Budget.ymString(year: 2026, month: 12), "2026-12")
    }

    func testCurrentYearMonth() {
        let (year, month) = Budget.currentYearMonth()
        XCTAssertGreaterThan(year, 2020)
        XCTAssertTrue((1...12).contains(month))
    }
}
