import XCTest
@testable import Coinward
import GlassCore

final class FormatTests: XCTestCase {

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

    func testMonthNames() {
        XCTAssertFalse(monthName("2026-01").isEmpty)
        XCTAssertTrue(monthName("2026-01").contains("2026"))
        XCTAssertEqual(monthName("broken"), "broken")
        XCTAssertFalse(shortMonthName(1).isEmpty)
        XCTAssertFalse(shortMonthName(12).isEmpty)
        XCTAssertEqual(shortMonthName(13), "13")
        XCTAssertEqual(shortMonthName(0), "0")
    }

    func testSignedCents() {
        XCTAssertEqual(signedCents(1250, currency: "EUR"), "+" + formatCents(1250, currency: "EUR"))
        XCTAssertEqual(signedCents(-1250, currency: "EUR"), formatCents(-1250, currency: "EUR"))
        XCTAssertEqual(signedCents(0, currency: "EUR"), formatCents(0, currency: "EUR"))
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

}
