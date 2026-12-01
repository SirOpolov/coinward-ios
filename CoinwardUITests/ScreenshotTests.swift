import XCTest

/// Walks through the main screens with the demo profile and keeps a screenshot of each, in light and dark mode.
/// Missing elements never fail the test, so a changed screen still gives every other screenshot.
final class ScreenshotTests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = true
    }

    func testLight() {
        walk(suffix: "light")
    }

    func testDark() {
        walk(suffix: "dark")
    }

    func testFirstLaunchLight() {
        firstLaunch(suffix: "light")
    }

    func testFirstLaunchDark() {
        firstLaunch(suffix: "dark")
    }

    private func firstLaunch(suffix: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-demoScheme", suffix, "-demoEmpty", "YES", "-language", "en", "-AppleLanguages", "(en)", "-lock", "NO", "-tourSeen", "NO"]
        app.launch()
        sleep(2)
        snap("00-tour-first-\(suffix)")
        tap(app.buttons["Skip"].firstMatch)
        snap("00b-welcome-\(suffix)")
    }

    private func walk(suffix: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-demoScheme", suffix, "-language", "en", "-AppleLanguages", "(en)", "-lock", "NO", "-tourSeen", "YES"]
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
            if tap(app.buttons["Next Year"]) {
                snap("04b-overview-next-year-\(suffix)")
                tap(app.buttons["Month"])
                app.swipeUp()
                snap("04c-future-month-\(suffix)")
                app.swipeDown()
                tap(app.buttons["Year"])
                tap(app.buttons["Previous Year"])
            }
            tap(app.buttons["Month"])
        }
        tab("Plans")
        snap("05-plans-\(suffix)")
        if tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Rent'")).firstMatch) {
            hideKeyboard()
            snap("06-plan-item-\(suffix)")
            tap(app.buttons["Cancel"].firstMatch)
        }
        if tap(app.buttons["Add Fixed Cost"].firstMatch) {
            sleep(1)
            snap("07b-plan-form-keyboard-\(suffix)")
            hideKeyboard()
            snap("07-plan-form-\(suffix)")
            tap(app.buttons["Cancel"].firstMatch)
        }
        tab("Expense")
        sleep(1)
        snap("08-expense-opened-\(suffix)")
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
        if tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Spaces'")).firstMatch) || tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Profiles'")).firstMatch) {
            snap("17-spaces-\(suffix)")
            if tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Household'")).firstMatch) {
                snap("18-space-detail-\(suffix)")
                back()
                snap("19-spaces-after-back-\(suffix)")
            }
            if tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Lisbon'")).firstMatch) {
                snap("20-trip-detail-\(suffix)")
                tap(app.buttons["Use this space"].firstMatch)
                back()
            }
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
        tab("Overview")
        snap("21-trip-overview-\(suffix)")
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
