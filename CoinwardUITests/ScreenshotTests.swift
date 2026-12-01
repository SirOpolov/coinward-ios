import XCTest

/// Walks through the main screens with the demo profile and keeps a screenshot of each, in light and dark mode.
/// Missing elements never fail the test, so a changed screen still gives every other screenshot.
final class ScreenshotTests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = true
    }

    func testLight() {
        walk(theme: "1", suffix: "light")
    }

    func testDark() {
        walk(theme: "2", suffix: "dark")
    }

    private func walk(theme: String, suffix: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-theme", theme, "-language", "en", "-AppleLanguages", "(en)", "-lock", "NO", "-tourSeen", "YES"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 10)
        tab("Overview")
        snap("01-overview-\(suffix)")
        app.swipeUp()
        snap("02-overview-bottom-\(suffix)")
        if tap(app.buttons["Payments of the month"]) || tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Payments of'")).firstMatch) {
            snap("03-month-payments-\(suffix)")
            back()
        }
        app.swipeDown()
        if tap(app.buttons["Year"]) {
            snap("04-overview-year-\(suffix)")
            tap(app.buttons["Month"])
        }
        tab("Plans")
        snap("05-plans-\(suffix)")
        if tap(app.buttons["Living costs"].firstMatch) || tap(app.staticTexts["Living costs"].firstMatch) {
            snap("06-plan-detail-\(suffix)")
            back()
        }
        if tap(app.buttons["Add"].firstMatch), tap(app.buttons["New Plan"].firstMatch) {
            sleep(1)
            snap("07-plan-form-\(suffix)")
            if tap(app.textFields.firstMatch) {
                snap("07b-plan-form-keyboard-\(suffix)")
                hideKeyboard()
            }
            tap(app.buttons["Cancel"].firstMatch)
        }
        tab("Expense")
        sleep(1)
        snap("08-expense-keyboard-\(suffix)")
        hideKeyboard()
        snap("08b-expense-no-keyboard-\(suffix)")
        app.swipeUp()
        snap("09-expense-list-\(suffix)")
        tab("Costs")
        snap("10-costs-\(suffix)")
        tab("Settings")
        snap("11-settings-\(suffix)")
        if tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sam Carter'")).firstMatch) || tap(app.staticTexts["Sam Carter"].firstMatch) {
            snap("13-account-\(suffix)")
            app.swipeUp()
            snap("14-account-card-\(suffix)")
            back()
        }
        app.swipeUp()
        snap("12-settings-bottom-\(suffix)")
        if tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Welcome Tour'")).firstMatch) {
            snap("15-tour-\(suffix)")
            tap(app.buttons["Next"].firstMatch)
            snap("16-tour-page-2-\(suffix)")
            tap(app.buttons["Skip"].firstMatch)
        }
    }

    private func hideKeyboard() {
        let button = app.buttons["Hide Keyboard"]
        if button.waitForExistence(timeout: 2) {
            button.tap()
            sleep(1)
        }
        if app.keyboards.count > 0 {
            app.swipeDown()
            sleep(1)
        }
    }

    private func tab(_ name: String) {
        let button = app.tabBars.buttons[name]
        for _ in 0..<3 where !(button.exists && button.isHittable) {
            app.swipeDown()
            sleep(1)
        }
        if button.waitForExistence(timeout: 3), button.isHittable {
            button.tap()
        }
        sleep(1)
    }

    @discardableResult
    private func tap(_ element: XCUIElement) -> Bool {
        guard element.waitForExistence(timeout: 2), element.isHittable else { return false }
        element.tap()
        sleep(1)
        return true
    }

    private func back() {
        let button = app.navigationBars.buttons.element(boundBy: 0)
        if button.exists {
            button.tap()
        }
        sleep(1)
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
