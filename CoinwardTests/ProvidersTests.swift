import UIKit
import XCTest
@testable import Coinward

final class ProvidersTests: XCTestCase {
    private let iban = "DE89370400440532013000"

    private func payMethod(_ kind: PayMethod.Kind, _ value: String, name: String? = nil, bic: String? = nil) -> PayMethod {
        PayMethod(kind: kind, value: value, name: name, bic: bic)
    }

    func testHandle() {
        XCTAssertEqual(handle("anna"), "anna")
        XCTAssertEqual(handle("  @anna\n"), "anna")
        XCTAssertEqual(handle("anna.b-c_d"), "anna.b-c_d")
        XCTAssertEqual(handle("https://paypal.me/anna/"), "anna")
        XCTAssertEqual(handle("paypal.me/anna?locale=de"), "anna")
        XCTAssertEqual(handle("https://revolut.me/anna#top"), "anna")
        XCTAssertEqual(handle("https://wise.com/pay/me/annab"), "annab")
        XCTAssertNil(handle(""))
        XCTAssertNil(handle("   "))
        XCTAssertNil(handle("@"))
        XCTAssertNil(handle("anna smith"))
        XCTAssertNil(handle("änna"))
        XCTAssertNil(handle("anna&x=1"))
        XCTAssertNil(handle(String(repeating: "a", count: 65)))
        XCTAssertEqual(handle(String(repeating: "a", count: 64))?.count, 64)
    }

    func testPayPalLinkFillsInAmountAndCurrency() {
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 1234, currency: "EUR", note: "Trip")?.absoluteString, "https://paypal.me/anna/12.34EUR")
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 500, currency: "USD", note: "")?.absoluteString, "https://paypal.me/anna/5.00USD")
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 7, currency: "eur", note: "")?.absoluteString, "https://paypal.me/anna/0.07EUR")
        XCTAssertEqual(link(payMethod(.paypal, "@anna"), cents: 123_456, currency: "EUR", note: "")?.absoluteString, "https://paypal.me/anna/1234.56EUR")
    }

    func testPayPalLinkWithoutAmountOpensTheProfile() {
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 0, currency: "EUR", note: "")?.absoluteString, "https://paypal.me/anna")
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: -5, currency: "EUR", note: "")?.absoluteString, "https://paypal.me/anna")
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 100, currency: "EURO", note: "")?.absoluteString, "https://paypal.me/anna")
        XCTAssertEqual(link(payMethod(.paypal, "anna"), cents: 100, currency: "", note: "")?.absoluteString, "https://paypal.me/anna")
    }

    func testRevolutAndWiseOpenThePlainProfile() {
        XCTAssertEqual(link(payMethod(.revolut, "anna"), cents: 1234, currency: "EUR", note: "Trip")?.absoluteString, "https://revolut.me/anna")
        XCTAssertEqual(link(payMethod(.revolut, "https://revolut.me/anna"), cents: 1, currency: "EUR", note: "")?.absoluteString, "https://revolut.me/anna")
        XCTAssertEqual(link(payMethod(.wise, "annab"), cents: 1234, currency: "EUR", note: "Trip")?.absoluteString, "https://wise.com/pay/me/annab")
    }

    func testInvalidUsernamesGiveNoLink() {
        XCTAssertNil(link(payMethod(.paypal, "anna smith"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.revolut, ""), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.wise, "a b"), cents: 100, currency: "EUR", note: ""))
    }

    func testCustomLink() {
        XCTAssertEqual(link(payMethod(.link, " https://example.com/pay?x=1 "), cents: 100, currency: "EUR", note: "")?.absoluteString, "https://example.com/pay?x=1")
        XCTAssertNil(link(payMethod(.link, "http://example.com"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNotNil(link(payMethod(.link, "HTTPS://EXAMPLE.COM"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.link, "example.com"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.link, "javascript:alert(1)"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.link, "ftp://example.com"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.link, "https://"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.link, ""), cents: 100, currency: "EUR", note: ""))
    }

    func testBankTransferAndManualHaveNoLink() {
        XCTAssertNil(link(payMethod(.sepa, iban, name: "Jane Doe"), cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(link(payMethod(.manual, "Cash"), cents: 100, currency: "EUR", note: ""))
    }

    func testOnlyPayPalFillsInTheAmount() {
        XCTAssertEqual(PayMethod.Kind.allCases.filter(prefillsAmount), [.paypal])
    }

    func testDecimalAmount() {
        XCTAssertEqual(decimalAmount(1234), "12.34")
        XCTAssertEqual(decimalAmount(5), "0.05")
        XCTAssertEqual(decimalAmount(100), "1.00")
        XCTAssertEqual(decimalAmount(1), "0.01")
        XCTAssertEqual(decimalAmount(99_999_999_999), "999999999.99")
    }

    func testIBANValidation() {
        XCTAssertTrue(isValidIBAN(iban))
        XCTAssertTrue(isValidIBAN("GB82WEST12345698765432"))
        XCTAssertTrue(isValidIBAN("NL91ABNA0417164300"))
        XCTAssertTrue(isValidIBAN("AT611904300234573201"))
        XCTAssertTrue(isValidIBAN("de89 3704 0044 0532 0130 00"))
        XCTAssertFalse(isValidIBAN("DE89370400440532013001"))
        XCTAssertFalse(isValidIBAN("DE88370400440532013000"))
        XCTAssertFalse(isValidIBAN("DE89"))
        XCTAssertFalse(isValidIBAN(""))
        XCTAssertFalse(isValidIBAN("DEAB370400440532013000"))
        XCTAssertFalse(isValidIBAN("1289370400440532013000"))
        XCTAssertFalse(isValidIBAN("DE89-3704-0044-0532-0130-00"))
        XCTAssertFalse(isValidIBAN("DE89370400440532013000123456789012345"))
        XCTAssertFalse(isValidIBAN("DE893704004405320130ü0"))
    }

    func testBICValidation() {
        XCTAssertTrue(isValidBIC("COBADEFFXXX"))
        XCTAssertTrue(isValidBIC("COBADEFF"))
        XCTAssertTrue(isValidBIC(" cobade ff "))
        XCTAssertTrue(isValidBIC("DEUTDEDB110"))
        XCTAssertFalse(isValidBIC("COBADEF"))
        XCTAssertFalse(isValidBIC("COBADEFF1"))
        XCTAssertFalse(isValidBIC("C0BADEFF"))
        XCTAssertFalse(isValidBIC("COBADEFF-XX"))
        XCTAssertFalse(isValidBIC(""))
    }

    func testFormatIBAN() {
        XCTAssertEqual(formatIBAN(iban), "DE89 3704 0044 0532 0130 00")
        XCTAssertEqual(formatIBAN("de89 37040044 0532013000"), "DE89 3704 0044 0532 0130 00")
        XCTAssertEqual(formatIBAN(""), "")
    }

    func testEPCPayloadMatchesTheSpecification() {
        let payload = epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: "Trip Lisbon")
        XCTAssertEqual(payload, "BCD\n002\n1\nSCT\n\nJane Doe\nDE89370400440532013000\nEUR12.34\n\n\nTrip Lisbon")
    }

    func testEPCPayloadWithBIC() {
        let payload = epcPayload(name: "Jane Doe", iban: iban, bic: "cobadeffxxx", cents: 1234, currency: "EUR", note: "Trip")
        XCTAssertEqual(payload, "BCD\n002\n1\nSCT\nCOBADEFFXXX\nJane Doe\nDE89370400440532013000\nEUR12.34\n\n\nTrip")
        XCTAssertEqual(epcPayload(name: "Jane Doe", iban: iban, bic: " ", cents: 1234, currency: "EUR", note: "Trip"), epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: "Trip"))
    }

    func testEPCPayloadWithoutNoteEndsWithTheAmount() {
        XCTAssertEqual(epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: ""), "BCD\n002\n1\nSCT\n\nJane Doe\nDE89370400440532013000\nEUR12.34")
        XCTAssertEqual(epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: " \n "), "BCD\n002\n1\nSCT\n\nJane Doe\nDE89370400440532013000\nEUR12.34")
    }

    func testEPCPayloadUsesLineFeedsOnly() throws {
        let payload = try XCTUnwrap(epcPayload(name: "Jane\r\nDoe", iban: iban, cents: 100, currency: "EUR", note: "Line\nbreak"))
        XCTAssertFalse(payload.contains("\r"))
        XCTAssertEqual(payload.split(separator: "\n", omittingEmptySubsequences: false).count, 11)
        XCTAssertTrue(payload.hasSuffix("\nLine break"))
    }

    func testEPCPayloadCleansTheIBAN() throws {
        let payload = try XCTUnwrap(epcPayload(name: "Jane Doe", iban: "de89 3704 0044 0532 0130 00", cents: 100, currency: "EUR", note: ""))
        XCTAssertTrue(payload.contains("\nDE89370400440532013000\n"))
    }

    func testEPCAmountLimits() {
        XCTAssertTrue(epcPayload(name: "Jane Doe", iban: iban, cents: 1, currency: "EUR", note: "")?.hasSuffix("\nEUR0.01") == true)
        XCTAssertTrue(epcPayload(name: "Jane Doe", iban: iban, cents: 99_999_999_999, currency: "EUR", note: "")?.hasSuffix("\nEUR999999999.99") == true)
        XCTAssertTrue(epcPayload(name: "Jane Doe", iban: iban, cents: 1000, currency: "EUR", note: "")?.hasSuffix("\nEUR10.00") == true)
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, cents: 0, currency: "EUR", note: ""))
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, cents: -100, currency: "EUR", note: ""))
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, cents: 100_000_000_000, currency: "EUR", note: ""))
    }

    func testEPCPayloadIsEuroOnly() {
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, cents: 100, currency: "USD", note: ""))
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, cents: 100, currency: "eur", note: ""))
    }

    func testEPCPayloadRejectsBadAccounts() {
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: "DE89370400440532013001", cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(epcPayload(name: "Jane Doe", iban: iban, bic: "NOPE", cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(epcPayload(name: "", iban: iban, cents: 100, currency: "EUR", note: ""))
        XCTAssertNil(epcPayload(name: " \n ", iban: iban, cents: 100, currency: "EUR", note: ""))
    }

    func testEPCPayloadShortensNameAndNote() throws {
        let payload = try XCTUnwrap(epcPayload(name: String(repeating: "N", count: 80), iban: iban, cents: 100, currency: "EUR", note: String(repeating: "x", count: 200)))
        let lines = payload.split(separator: "\n", omittingEmptySubsequences: false)
        XCTAssertEqual(lines[5].count, 70)
        XCTAssertEqual(lines[10].count, 140)
        XCTAssertLessThanOrEqual(payload.utf8.count, 331)
    }

    func testEPCPayloadStaysWithin331Bytes() throws {
        let payload = try XCTUnwrap(epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: String(repeating: "ü", count: 140)))
        XCTAssertEqual(payload.utf8.count, 330)
        XCTAssertTrue(payload.hasSuffix("\n" + String(repeating: "ü", count: 136)))
    }

    func testEPCPayloadShortensTheNoteForALongName() throws {
        let name = String(repeating: "😀", count: 70)
        let payload = try XCTUnwrap(epcPayload(name: name, iban: iban, cents: 1234, currency: "EUR", note: "Trip"))
        XCTAssertEqual(payload.utf8.count, 331)
        XCTAssertTrue(payload.hasSuffix("EUR12.34\n\n\nT"))
        XCTAssertNil(epcPayload(name: name, iban: iban, bic: "COBADEFFXXX", cents: 1234, currency: "EUR", note: "Trip"))
    }

    func testEPCPayloadOfAMethod() {
        let account = payMethod(.sepa, iban, name: "Jane Doe", bic: "COBADEFFXXX")
        XCTAssertEqual(epcPayload(account, cents: 1234, currency: "EUR", note: "Trip"), "BCD\n002\n1\nSCT\nCOBADEFFXXX\nJane Doe\nDE89370400440532013000\nEUR12.34\n\n\nTrip")
        XCTAssertNil(epcPayload(payMethod(.sepa, iban), cents: 1234, currency: "EUR", note: "Trip"))
        XCTAssertNil(epcPayload(payMethod(.paypal, "anna", name: "Jane Doe"), cents: 1234, currency: "EUR", note: "Trip"))
    }

    func testCleanMethod() {
        let paypal = cleanMethod(payMethod(.paypal, " @Anna ", name: "PayPal", bic: "X"))
        XCTAssertEqual(paypal.value, "Anna")
        XCTAssertNil(paypal.name)
        XCTAssertNil(paypal.bic)

        let bank = cleanMethod(payMethod(.sepa, " de89 3704 0044 0532 0130 00 ", name: " Jane Doe ", bic: " cobadeff "))
        XCTAssertEqual(bank.value, iban)
        XCTAssertEqual(bank.name, "Jane Doe")
        XCTAssertEqual(bank.bic, "COBADEFF")
        XCTAssertNil(cleanMethod(payMethod(.sepa, iban, name: "Jane", bic: "  ")).bic)

        let custom = cleanMethod(payMethod(.link, " https://example.com ", name: " Splitwise "))
        XCTAssertEqual(custom.value, "https://example.com")
        XCTAssertEqual(custom.name, "Splitwise")
        XCTAssertNil(cleanMethod(payMethod(.link, "https://example.com", name: "  ")).name)

        let cash = cleanMethod(payMethod(.manual, "  Cash  ", name: "x"))
        XCTAssertEqual(cash.value, "Cash")
        XCTAssertNil(cash.name)

        XCTAssertEqual(cleanMethod(payMethod(.wise, "not valid!")).value, "not valid!")
    }

    func testMethodErrors() {
        XCTAssertEqual(methodErrors(payMethod(.paypal, "anna")), [])
        XCTAssertEqual(methodErrors(payMethod(.paypal, "")), [.badHandle])
        XCTAssertEqual(methodErrors(payMethod(.revolut, "a b")), [.badHandle])
        XCTAssertEqual(methodErrors(payMethod(.wise, "annab")), [])
        XCTAssertEqual(methodErrors(payMethod(.sepa, iban, name: "Jane Doe")), [])
        XCTAssertEqual(methodErrors(payMethod(.sepa, iban, name: "Jane Doe", bic: "COBADEFF")), [])
        XCTAssertEqual(methodErrors(payMethod(.sepa, "DE00", name: " ")), [.noName, .badIBAN])
        XCTAssertEqual(methodErrors(payMethod(.sepa, iban, name: "Jane Doe", bic: "BAD")), [.badBIC])
        XCTAssertEqual(methodErrors(payMethod(.link, "https://example.com")), [])
        XCTAssertEqual(methodErrors(payMethod(.link, "example.com")), [.badLink])
        XCTAssertEqual(methodErrors(payMethod(.manual, "Cash")), [])
        XCTAssertEqual(methodErrors(payMethod(.manual, "  ")), [.noInstructions])
    }

    func testMethodDetailAndName() {
        XCTAssertEqual(methodDetail(payMethod(.paypal, "anna")), "paypal.me/anna")
        XCTAssertEqual(methodDetail(payMethod(.revolut, "anna")), "revolut.me/anna")
        XCTAssertEqual(methodDetail(payMethod(.wise, "anna")), "wise.com/pay/me/anna")
        XCTAssertEqual(methodDetail(payMethod(.sepa, iban)), "DE89 3704 0044 0532 0130 00")
        XCTAssertEqual(methodDetail(payMethod(.link, "https://pay.example.com/anna")), "pay.example.com")
        XCTAssertEqual(methodDetail(payMethod(.manual, "Cash")), "Cash")
        XCTAssertEqual(methodName(payMethod(.link, "https://example.com", name: "Splitwise")), "Splitwise")
        XCTAssertEqual(methodName(payMethod(.link, "https://example.com")), methodTitle(.link))
        XCTAssertEqual(methodName(payMethod(.paypal, "anna", name: "Ignored")), "PayPal")
    }

    func testEveryKindHasATitleAndIcon() {
        for kind in PayMethod.Kind.allCases {
            XCTAssertFalse(methodTitle(kind).isEmpty)
            XCTAssertFalse(methodIcon(kind).isEmpty)
        }
        XCTAssertEqual(Set(PayMethod.Kind.allCases.map(methodTitle)).count, PayMethod.Kind.allCases.count)
    }

    func testQRCodeIsSharpAndSquare() throws {
        let payload = try XCTUnwrap(epcPayload(name: "Jane Doe", iban: iban, cents: 1234, currency: "EUR", note: "Trip Lisbon"))
        let image = try XCTUnwrap(qrCode(payload))
        XCTAssertEqual(image.size.width, image.size.height)
        XCTAssertGreaterThan(image.size.width, 200)
        XCTAssertEqual(Int(image.size.width) % 10, 0)
    }

    func testOldMethodsDecodeWithoutBIC() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "members": [{"id": "\(UUID().uuidString)", "name": "Anna", "methods": [{"id": "\(UUID().uuidString)", "kind": "sepa", "value": "\(iban)", "name": "Anna"}]}]}
        """
        let profile = try decodeProfile(Data(json.utf8))
        let stored = try XCTUnwrap(profile.members.first?.methods?.first)
        XCTAssertEqual(stored.kind, .sepa)
        XCTAssertNil(stored.bic)
    }

    func testHandleTakesTheNameAfterTheHost() {
        XCTAssertEqual(handle("paypal.me/anna/20EUR"), "anna")
        XCTAssertEqual(handle("https://www.paypal.me/anna/12.34EUR?locale=de"), "anna")
        XCTAssertEqual(handle("https://revolut.me/anna/extra"), "anna")
        XCTAssertEqual(handle("https://revolut.me/@anna"), "anna")
        XCTAssertEqual(handle("https://wise.com/pay/me/annab/more"), "annab")
        XCTAssertEqual(handle("WISE.COM/pay/me/annab"), "annab")
        XCTAssertNil(handle("https://paypal.me/"))
        XCTAssertNil(handle("https://wise.com/pay/"))
        XCTAssertNil(handle("https://wise.com/other/annab"))
    }

    func testPaymentLinksNeedHTTPS() {
        XCTAssertNil(webURL("http://example.com"))
        XCTAssertNil(link(payMethod(.link, "http://example.com/pay"), cents: 100, currency: "EUR", note: ""))
        XCTAssertEqual(methodErrors(payMethod(.link, "http://example.com")), [.badLink])
        XCTAssertEqual(webURL("https://example.com/pay")?.absoluteString, "https://example.com/pay")
    }
}
