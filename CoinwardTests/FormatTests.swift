import XCTest
@testable import Coinward

final class FormatTests: XCTestCase {
    func testParseCents() {
        XCTAssertEqual(parseCents("12.50"), 1250)
        XCTAssertEqual(parseCents("12,50"), 1250)
        XCTAssertEqual(parseCents("12,5"), 1250)
        XCTAssertEqual(parseCents("100"), 10000)
        XCTAssertEqual(parseCents("0.99"), 99)
        XCTAssertEqual(parseCents("0,29"), 29)
        XCTAssertEqual(parseCents(".5"), 50)
        XCTAssertEqual(parseCents("12,"), 1200)
        XCTAssertEqual(parseCents("0"), 0)
        XCTAssertEqual(parseCents(" 7 "), 700)
    }

    func testParseCentsWithGrouping() {
        XCTAssertEqual(parseCents("1.234,56"), 123456)
        XCTAssertEqual(parseCents("1,234.56"), 123456)
        XCTAssertEqual(parseCents("1.234.567"), 123456700)
        XCTAssertEqual(parseCents("1,234,567.89"), 123456789)
        XCTAssertEqual(parseCents("1 000"), 100000)
        XCTAssertEqual(parseCents("1\u{00A0}000,50"), 100050)
        XCTAssertEqual(parseCents("1'000.50"), 100050)
    }

    func testParseCentsRejects() {
        XCTAssertNil(parseCents(""))
        XCTAssertNil(parseCents("   "))
        XCTAssertNil(parseCents("abc"))
        XCTAssertNil(parseCents("-5"))
        XCTAssertNil(parseCents("5€"))
        XCTAssertNil(parseCents(","))
        XCTAssertNil(parseCents("1,234"))
        XCTAssertNil(parseCents("1.005"))
        XCTAssertNil(parseCents("1e5"))
        XCTAssertNil(parseCents("inf"))
        XCTAssertNil(parseCents("1234567890123"))
        XCTAssertNil(parseCents("١٢"))
    }

    func testParseCentsLargestAmount() {
        XCTAssertEqual(parseCents("999999999999,99"), 99_999_999_999_999)
    }

    func testCentsText() {
        XCTAssertEqual(centsText(1250), "12.50")
        XCTAssertEqual(centsText(10000), "100")
        XCTAssertEqual(centsText(99), "0.99")
        XCTAssertEqual(centsText(5), "0.05")
        XCTAssertEqual(centsText(0), "0")
        XCTAssertEqual(centsText(-1250), "-12.50")
    }

    func testCentsTextRoundTrip() {
        for cents in [0, 1, 10, 99, 100, 101, 123_456, 99_999_999_999_999] {
            XCTAssertEqual(parseCents(centsText(cents)), cents)
        }
    }

    func testFormatCents() {
        XCTAssertTrue(formatCents(1250, currency: "EUR").contains("12"))
        XCTAssertTrue(formatCents(1250, currency: "USD").contains("12"))
        XCTAssertTrue(formatCents(-500, currency: "EUR").contains("5"))
    }

    func testMonthNames() {
        XCTAssertFalse(monthName("2026-01").isEmpty)
        XCTAssertTrue(monthName("2026-01").contains("2026"))
        XCTAssertEqual(monthName("broken"), "broken")
        XCTAssertFalse(shortMonthName(1).isEmpty)
        XCTAssertFalse(shortMonthName(12).isEmpty)
        XCTAssertEqual(shortMonthName(13), "13")
        XCTAssertEqual(shortMonthName(0), "0")
    }

    func testInitials() {
        XCTAssertEqual(initials("anna berg"), "AB")
        XCTAssertEqual(initials("Calm Otter Three"), "CO")
        XCTAssertEqual(initials("Ben"), "B")
        XCTAssertEqual(initials("  "), "")
        XCTAssertEqual(initials(""), "")
    }

    func testCurrencySymbol() {
        XCTAssertEqual(currencySymbol("USD"), "$")
        XCTAssertEqual(currencySymbol("EUR"), "€")
    }

    func testSignedCents() {
        XCTAssertEqual(signedCents(1250, currency: "EUR"), "+" + formatCents(1250, currency: "EUR"))
        XCTAssertEqual(signedCents(-1250, currency: "EUR"), formatCents(-1250, currency: "EUR"))
        XCTAssertEqual(signedCents(0, currency: "EUR"), formatCents(0, currency: "EUR"))
    }

    func testAmountText() {
        XCTAssertEqual(amountText(1250, separator: ","), "12,50")
        XCTAssertEqual(amountText(5, separator: "."), "0.05")
        XCTAssertEqual(amountText(10000, separator: ","), "100,00")
        XCTAssertEqual(amountText(0, separator: ","), "")
    }

    func testTypedAmountTyping() {
        var text = ""
        for key in ["1", "2", ",", "5"] {
            text = typedAmount(text + key, separator: ",")
        }
        XCTAssertEqual(text, "12,5")
        XCTAssertEqual(parseCents(text), 1250)
        XCTAssertEqual(parseCents(typedAmount("12", separator: ",")), 1200)
        XCTAssertEqual(typedAmount("12.5", separator: ","), "12,5")
        XCTAssertEqual(typedAmount("12,5", separator: "."), "12.5")
        XCTAssertEqual(typedAmount(",5", separator: ","), "0,5")
        XCTAssertEqual(typedAmount("007", separator: ","), "7")
        XCTAssertEqual(typedAmount("", separator: ","), "")
    }

    func testTypedAmountRefusesMoreThanTwoDecimalsAndASecondSeparator() {
        XCTAssertEqual(typedAmount("12,505", separator: ","), "12,50")
        XCTAssertEqual(typedAmount("12,5,", separator: ","), "12,5")
        XCTAssertEqual(typedAmount("1,2,3", separator: ","), "1,23")
    }

    func testTypedAmountPasteAndLimit() {
        XCTAssertEqual(typedAmount("12,50 €", separator: ","), "12,50")
        XCTAssertEqual(typedAmount("1.234,56", separator: ","), "1234,56")
        XCTAssertEqual(typedAmount("1,234.56", separator: "."), "1234.56")
        XCTAssertEqual(typedAmount("1234567890123", separator: "."), "123456789012")
        XCTAssertEqual(parseCents(typedAmount("999999999999,99", separator: ",")), 99_999_999_999_999)
    }

    func testTypedAmountShowsStoredCents() {
        XCTAssertEqual(typedAmount(centsText(1250), separator: ","), "12,50")
        XCTAssertEqual(typedAmount(centsText(1200), separator: ","), "12")
    }

    func testMemberTitle() {
        let anna = Member(name: "Anna")
        XCTAssertEqual(memberTitle(anna, username: "sam"), "Anna")
        let you = Member(name: "Sam", isYou: true)
        XCTAssertEqual(memberTitle(you, username: "samc"), "Sam [samc]")
        XCTAssertEqual(memberTitle(you, username: nil), "Sam")
        XCTAssertEqual(memberTitle(you, username: "  "), "Sam")
        XCTAssertEqual(memberTitle(Member(name: "You", isYou: true), username: "samc"), "samc [samc]")
        XCTAssertEqual(memberTitle(Member(name: "", isYou: true), username: "samc"), "samc [samc]")
        XCTAssertEqual(memberDisplayName(Member(name: "You", isYou: true), username: "samc"), "samc")
        XCTAssertEqual(memberDisplayName(you, username: "samc"), "Sam")
        XCTAssertEqual(memberDisplayName(Member(name: "You"), username: "samc"), "You")
    }

    func testCompletedAmountHasTwoDecimals() {
        XCTAssertEqual(completedAmount("12", separator: ","), "12,00")
        XCTAssertEqual(completedAmount("12,5", separator: ","), "12,50")
        XCTAssertEqual(completedAmount("12.5", separator: ","), "12,50")
        XCTAssertEqual(completedAmount("0", separator: "."), "0.00")
        XCTAssertEqual(completedAmount("", separator: ","), "")
        XCTAssertEqual(completedAmount("abc", separator: ","), "abc")
        XCTAssertEqual(parseCents(completedAmount("1234,56", separator: ",")), 123_456)
    }
}
