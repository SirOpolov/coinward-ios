import SwiftUI
import GlassCore

/// The interface style the screenshot tests ask for with `-demoScheme dark` or `light`. Unspecified outside demo
/// mode, so the app always follows the iPhone.
func demoStyle() -> UIUserInterfaceStyle {
    guard isDemo() else { return .unspecified }
    switch UserDefaults.standard.string(forKey: "demoScheme") {
    case "dark": return .dark
    case "light": return .light
    default: return .unspecified
    }
}

/// Sets `demoStyle` once on every window of the app. Used instead of `preferredColorScheme`, which kept the app busy
/// and stalled the screenshot tests.
@MainActor
func applyDemoStyle() {
    let style = demoStyle()
    guard style != .unspecified else { return }
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
        for window in scene.windows {
            window.overrideUserInterfaceStyle = style
        }
    }
}

/// True when the app was started with `-demo YES`, as the screenshot tests do.
func isDemo() -> Bool {
    UserDefaults.standard.bool(forKey: "demo")
}

/// The store of the app. In demo mode it lives in a fresh temporary folder with its own defaults and holds
/// the demo household as the personal space and a trip, so real data is never read or written. With `-demoEmpty YES` it starts without any profile,
/// like a fresh install.
@MainActor
func launchStore() -> Store {
    guard isDemo() else { return Store() }
    let directory = FileManager.default.temporaryDirectory.appending(path: "demo-\(UUID().uuidString)")
    let defaults = UserDefaults(suiteName: "coinward-demo") ?? .standard
    defaults.removeObject(forKey: "activeProfile")
    let store = Store(directory: directory, defaults: defaults)
    guard !UserDefaults.standard.bool(forKey: "demoEmpty") else { return store }
    let profile = demoProfile(today: .now)
    store.save(profile)
    store.save(demoTrip(today: .now, you: profile.members[0]))
    store.activeId = profile.id
    store.saveAccount(Account(name: "Sam Carter", username: "samcarter", stats: ["saved", "plusMonths", "streak", "yearLeft"]))
    return store
}

/// A household with two members, a plan, expenses in the last months and shared costs, relative to `today`.
func demoProfile(today: Date) -> Profile {
    let month = isoMonth(today)
    let previous = addMonths(month, -1)
    let start = addMonths(month, -10)
    func day(_ value: String, _ number: Int) -> String {
        "\(value)-" + String(format: "%02d", number)
    }
    let you = Member(name: "You", color: "blue", isYou: true)
    let alex = Member(name: "Alex", color: "orange")
    let plan = Plan(name: "Living costs", startMonth: start, entries: [
        Entry(name: "Salary", kind: .income, amount: 240_000, memberId: you.id),
        Entry(name: "Rent", kind: .spending, category: "Home", amount: 90_000),
        Entry(name: "Groceries", kind: .spending, category: "Food", amount: 30_000),
        Entry(name: "Insurance", kind: .spending, category: "Home", amount: 8_000, memberId: alex.id),
        Entry(name: "ETF", kind: .saving, amount: 20_000, memberId: you.id),
    ])
    let payments = [
        Payment(name: "Gym", amount: 3_000, date: day(start, 1), every: 1, memberId: you.id, category: "Sport"),
        Payment(name: "Beer", amount: 1_200, date: day(month, 1), memberId: you.id, category: "Going out"),
        Payment(name: "Fuel", amount: 6_500, date: day(month, 2), memberId: you.id, category: "Car"),
        Payment(name: "Concert", amount: 8_900, date: day(previous, 12), memberId: you.id, category: "Going out"),
        Payment(name: "New phone", amount: 79_900, date: day(previous, 20), memberId: you.id, category: "Tech"),
        Payment(name: "Dinner", amount: 4_800, date: day(addMonths(month, -2), 8), memberId: you.id, category: "Going out"),
    ]
    let costs = [
        Cost(name: "Holiday flat", amount: 64_000, date: day(previous, 3), paidBy: you.id, between: [you.id, alex.id]),
        Cost(name: "Train tickets", amount: 12_800, date: day(previous, 4), paidBy: alex.id, between: [you.id, alex.id]),
    ]
    return Profile(name: "Household", currency: "EUR", members: [you, alex], plans: [plan], payments: payments, costs: costs, isPersonal: true)
}

/// A trip that started 5 days before `today` and ends 10 days after it, with a spending limit and shared costs of
/// `today`, so the shown month of the personal space lists it under other spaces.
/// `household` is the member marked as you in the household, copied without its payment methods, so the trip counts in the personal
/// space and only holds trip money.
func demoTrip(today: Date, you household: Member) -> Profile {
    let now = isoDay(today)
    let you = Member(id: household.id, name: household.name, color: household.color, isYou: true)
    let alex = Member(name: "Alex", color: "orange")
    let kim = Member(name: "Kim", color: "green")
    let costs = [
        Cost(name: "Apartment", amount: 48_000, date: now, paidBy: you.id, between: [you.id, alex.id, kim.id]),
        Cost(name: "Dinner", amount: 9_600, date: now, paidBy: alex.id, between: [you.id, alex.id, kim.id]),
        Cost(name: "Museum", amount: 4_500, date: now, paidBy: kim.id, between: [you.id, alex.id, kim.id]),
    ]
    return Profile(name: "Lisbon", currency: "EUR", members: [you, alex, kim], costs: costs, expires: addDays(now, 10), starts: addDays(now, -5), limit: 90_000)
}
