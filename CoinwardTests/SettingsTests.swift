import SwiftUI
import XCTest
@testable import Coinward
import GlassCore
import GlassUI

final class SettingsTests: XCTestCase {
    private var stored: Any?

    override func setUp() {
        super.setUp()
        stored = UserDefaults.standard.object(forKey: "language")
    }

    override func tearDown() {
        UserDefaults.standard.set(stored, forKey: "language")
        super.tearDown()
    }

    private func strings(_ language: String) throws -> [String: String] {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language))
        return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    private func placeholders(_ text: String) -> [String] {
        ["%@", "%lld"].map { String(repeating: $0, count: text.components(separatedBy: $0).count - 1) }
    }

    func testEveryKeyHasAGermanTranslation() throws {
        let english = try strings("en")
        let german = try strings("de")
        XCTAssertGreaterThan(english.count, 250)
        XCTAssertEqual(Set(english.keys).subtracting(german.keys), [])
        XCTAssertEqual(Set(german.keys).subtracting(english.keys), [])
        for (key, value) in german {
            XCTAssertEqual(placeholders(value), placeholders(key), key)
            XCTAssertFalse(value.contains("\u{2013}") || value.contains("\u{2014}"), key)
        }
        for (key, value) in english {
            XCTAssertEqual(value, key)
        }
    }

    func testTextsFollowTheChosenLanguage() {
        UserDefaults.standard.set("de", forKey: "language")
        XCTAssertEqual(appLanguage(), "de")
        XCTAssertEqual(tr("Save"), "Speichern")
        XCTAssertEqual(tr("Every \(3) months"), "Alle 3 Monate")
        XCTAssertEqual(tr("Pay \("Ben") with"), "Ben bezahlen mit")
        XCTAssertEqual(FormError.badIBAN.message, "Gib eine gültige IBAN ein.")
        XCTAssertEqual(methodTitle(.sepa), "Überweisung")

        UserDefaults.standard.set("en", forKey: "language")
        XCTAssertEqual(tr("Save"), "Save")
        XCTAssertEqual(tr("Every \(3) months"), "Every 3 months")
        XCTAssertEqual(methodTitle(.sepa), "Bank transfer")
    }

    func testDatesFollowTheChosenLanguage() {
        UserDefaults.standard.set("de", forKey: "language")
        XCTAssertEqual(monthName("2026-03"), "März 2026")
        XCTAssertEqual(longDayName("2026-03-02"), "2. März 2026")
        UserDefaults.standard.set("en", forKey: "language")
        XCTAssertEqual(monthName("2026-03"), "March 2026")
        XCTAssertEqual(longDayName("broken"), "broken")
    }

    func testErrorMessagesAreUniqueInGerman() {
        UserDefaults.standard.set("de", forKey: "language")
        XCTAssertEqual(Set(FormError.allCases.map(\.message)).count, FormError.allCases.count)
    }

    func testUnknownLanguageFallsBackToTheIPhone() {
        UserDefaults.standard.set("fr", forKey: "language")
        XCTAssertEqual(appLanguage(), systemLanguage())
        UserDefaults.standard.removeObject(forKey: "language")
        XCTAssertEqual(appLanguage(), systemLanguage())
        XCTAssertTrue(["en", "de"].contains(systemLanguage()))
    }

    func testBrandGroundCarriesWhiteText() {
        XCTAssertGreaterThanOrEqual(contrastRatio("#FFFFFF", brandGroundHex), 4.5)
        XCTAssertGreaterThanOrEqual(contrastRatio(brandGroundHex, "#FFFFFF"), 4.5)
    }

    func testSwitchTintKeepsKnobVisible() {
        XCTAssertEqual(switchTint(brandAccentShade, dark: true), accentShades[2].shade.light)
        XCTAssertEqual(switchTint(Shade("#FFFFFF"), dark: false), accentShades[2].shade.light)
        XCTAssertEqual(switchTint(brandAccentShade, dark: false), brandAccentShade.light)
        XCTAssertEqual(switchTint(accentSwatches[2], dark: true), accentSwatches[2].dark)
        for shade in accentSwatches + [brandAccentShade, Shade("#FAFAFA")] {
            for dark in [false, true] {
                XCTAssertGreaterThanOrEqual(contrastRatio(switchTint(shade, dark: dark), "#FFFFFF"), 1.5)
            }
        }
    }

    func testProminentTextIsBlackOrWhiteByContrast() {
        XCTAssertEqual(prominentFill(brandAccentShade, isDefault: true, dark: true), brandGroundHex)
        XCTAssertEqual(contrastForeground(prominentFill(brandAccentShade, isDefault: true, dark: true)), "#FFFFFF")
        XCTAssertEqual(contrastForeground(prominentFill(Shade(light: "#18793F", dark: "#4CD787"), isDefault: false, dark: true)), "#000000")
        XCTAssertEqual(contrastForeground(prominentFill(Shade(light: "#18793F", dark: "#4CD787"), isDefault: false, dark: false)), "#FFFFFF")
        XCTAssertEqual(contrastForeground(prominentFill(Shade("#FFFFFF"), isDefault: false, dark: false)), "#000000")
    }

    func testAccentContrast() {
        XCTAssertGreaterThanOrEqual(contrastRatio(brandAccentShade.light, cardShade.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrastRatio(brandAccentShade.dark, cardShade.dark), 4.5)
        XCTAssertGreaterThanOrEqual(contrastRatio("#FFFFFF", brandAccentShade.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrastRatio(brandAccentShade.light, appBackgroundShade.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrastRatio(brandAccentShade.dark, appBackgroundShade.dark), 4.5)
    }

    func testPaletteContrast() {
        XCTAssertEqual(contrastRatio("#FFFFFF", "#000000"), 21, accuracy: 0.01)
        XCTAssertEqual(contrastRatio("#777777", "#777777"), 1, accuracy: 0.001)
        for item in moneyShades {
            XCTAssertGreaterThanOrEqual(contrastRatio(item.text.light, cardShade.light), 4.5, item.name)
            XCTAssertGreaterThanOrEqual(contrastRatio(item.text.dark, cardShade.dark), 4.5, item.name)
            if item.name != "left" {
                XCTAssertGreaterThanOrEqual(contrastRatio(item.fill.light, cardShade.light), 3, item.name)
                XCTAssertGreaterThanOrEqual(contrastRatio(item.fill.dark, cardShade.dark), 3, item.name)
            }
        }
        for item in accentShades {
            XCTAssertGreaterThanOrEqual(contrastRatio("#FFFFFF", item.shade.light), 4.5, item.key)
            XCTAssertGreaterThanOrEqual(contrastRatio("#FFFFFF", item.shade.dark), 4.5, item.key)
        }
    }

    func testPlainAmountHasTwoDecimalsAndNoGrouping() {
        let text = plainAmount(123_456)
        XCTAssertTrue(text == "1234.56" || text == "1234,56", text)
        XCTAssertTrue(["0.05", "0,05"].contains(plainAmount(5)))
    }

    func testTourOnlyOnAFreshInstall() {
        XCTAssertTrue(shouldShowTour(seen: false, hasProfiles: false))
        XCTAssertFalse(shouldShowTour(seen: true, hasProfiles: false))
        XCTAssertFalse(shouldShowTour(seen: false, hasProfiles: true))
        XCTAssertFalse(shouldShowTour(seen: true, hasProfiles: true))
    }
}
