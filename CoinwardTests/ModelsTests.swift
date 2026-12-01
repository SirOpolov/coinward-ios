import XCTest
@testable import Coinward

final class ModelsTests: XCTestCase {
    private let you = UUID()
    private let friend = UUID()

    private func fullProfile() -> Profile {
        Profile(
            name: "Home",
            currency: "USD",
            members: [
                Member(id: you, name: "Anna", color: "blue", income: 250_000, incomes: [NamedIncome(name: "Side job", amount: 30_000)], methods: [PayMethod(kind: .paypal, value: "anna", name: "PayPal")], isYou: true),
                Member(id: friend, name: "Ben", color: "green"),
            ],
            plans: [Plan(name: "2026", startMonth: "2026-01", endMonth: "2026-12", entries: [
                Entry(name: "Salary", kind: .income, amount: 10_000),
                Entry(name: "Rent", kind: .spending, category: "Home", amount: 90_000),
                Entry(name: "ETF", kind: .saving, amount: 20_000),
            ])],
            payments: [
                Payment(name: "Coffee", amount: 350, date: "2026-03-02", memberId: you, category: "Food"),
                Payment(name: "Insurance", amount: 12_000, date: "2026-01-15", every: 3, end: "2026-12"),
            ],
            costs: [Cost(name: "Hotel", amount: 30_000, date: "2026-05-01", paidBy: you, between: [you, friend], split: [you.uuidString: 10_000, friend.uuidString: 20_000])],
            settlements: [Settlement(from: friend, to: you, amount: 20_000, date: "2026-05-03")],
            expires: "2026-12-31",
            updatedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    func testRoundTrip() throws {
        let profile = fullProfile()
        let decoded = try decodeProfile(encodeProfile(profile))
        XCTAssertEqual(decoded, profile)
    }

    func testEncodesReadableJSON() throws {
        let json = try XCTUnwrap(String(data: encodeProfile(fullProfile()), encoding: .utf8))
        XCTAssertTrue(json.contains("\"updatedAt\":\"2026-05-28T"))
        XCTAssertTrue(json.contains("\"kind\":\"saving\""))
        XCTAssertTrue(json.contains("\"\(you.uuidString)\":10000"))
    }

    func testDecodesMinimalOldFile() throws {
        let id = UUID()
        let json = """
        {"id": "\(id.uuidString)", "name": "Old", "currency": "USD", "updatedAt": "2026-01-01T00:00:00Z"}
        """
        let profile = try decodeProfile(Data(json.utf8))
        XCTAssertEqual(profile.id, id)
        XCTAssertEqual(profile.name, "Old")
        XCTAssertEqual(profile.currency, "USD")
        XCTAssertEqual(profile.updatedAt, Date(timeIntervalSince1970: 1_767_225_600))
        XCTAssertTrue(profile.members.isEmpty)
        XCTAssertTrue(profile.plans.isEmpty)
        XCTAssertTrue(profile.payments.isEmpty)
        XCTAssertTrue(profile.costs.isEmpty)
        XCTAssertTrue(profile.settlements.isEmpty)
        XCTAssertNil(profile.expires)
    }

    func testOldPaymentsAreMoneyOut() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "payments": [{"id": "\(UUID().uuidString)", "name": "Beer", "amount": 500, "date": "2026-01-02"}]}
        """
        let payment = try XCTUnwrap(decodeProfile(Data(json.utf8)).payments.first)
        XCTAssertNil(payment.isIncoming)
        XCTAssertEqual(payment.signedAmount, -500)
    }

    func testOldPaymentsHaveNoSkips() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "payments": [{"id": "\(UUID().uuidString)", "name": "Rent", "amount": 500, "date": "2026-01-02", "every": 1}]}
        """
        let payment = try XCTUnwrap(decodeProfile(Data(json.utf8)).payments.first)
        XCTAssertNil(payment.skips)
        XCTAssertEqual(payment.every, 1)
    }

    func testSkipsRoundTrip() throws {
        let profile = Profile(name: "Home", payments: [Payment(name: "Rent", amount: 500, date: "2026-01-02", every: 1, skips: ["2026-03"])])
        XCTAssertEqual(try decodeProfile(encodeProfile(profile)).payments.first?.skips, ["2026-03"])
    }

    func testMoneyInRoundTrips() throws {
        let profile = Profile(name: "In", payments: [Payment(name: "Refund", amount: 5_000, date: "2026-01-02", isIncoming: true)])
        let decoded = try decodeProfile(encodeProfile(profile))
        XCTAssertEqual(decoded.payments.first?.isIncoming, true)
        XCTAssertEqual(decoded.payments.first?.signedAmount, 5_000)
    }

    func testDecodesOnlyAnId() throws {
        let profile = try decodeProfile(Data("{\"id\": \"\(UUID().uuidString)\"}".utf8))
        XCTAssertEqual(profile.name, "")
        XCTAssertEqual(profile.currency, "EUR")
        XCTAssertEqual(profile.updatedAt, Date(timeIntervalSince1970: 0))
    }

    func testDecodesOldMembersAndPlans() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "name": "Old", "currency": "EUR", "updatedAt": "2026-01-01T00:00:00Z",
         "members": [{"id": "\(you.uuidString)", "name": "Anna", "color": "pink"}],
         "plans": [{"id": "\(UUID().uuidString)", "name": "Budget", "startMonth": "2026-01"}],
         "payments": [{"id": "\(UUID().uuidString)", "name": "Rent", "amount": 1000, "date": "2026-01-01"}]}
        """
        let profile = try decodeProfile(Data(json.utf8))
        XCTAssertEqual(profile.members.first?.income, 0)
        XCTAssertNil(profile.members.first?.incomes)
        XCTAssertNil(profile.members.first?.methods)
        XCTAssertNil(profile.members.first?.isYou)
        XCTAssertEqual(profile.plans.first?.entries, [])
        XCTAssertNil(profile.plans.first?.endMonth)
        XCTAssertNil(profile.payments.first?.every)
        XCTAssertNil(profile.payments.first?.end)
    }

    func testIgnoresUnknownFields() throws {
        let json = """
        {"id": "\(UUID().uuidString)", "name": "New", "future": {"x": 1}, "members": [], "updatedAt": "2026-01-01T00:00:00Z"}
        """
        XCTAssertEqual(try decodeProfile(Data(json.utf8)).name, "New")
    }

    func testRejectsFileWithoutId() {
        XCTAssertThrowsError(try decodeProfile(Data("{\"name\": \"No id\"}".utf8)))
        XCTAssertThrowsError(try decodeProfile(Data("not json".utf8)))
        XCTAssertThrowsError(try decodeProfile(Data()))
    }

    func testIsLocked() {
        var profile = Profile(name: "Trip")
        XCTAssertFalse(isLocked(profile, today: "2030-01-01"))
        profile.expires = ""
        XCTAssertFalse(isLocked(profile, today: "2030-01-01"))
        profile.expires = "2026-08-31"
        XCTAssertFalse(isLocked(profile, today: "2026-08-30"))
        XCTAssertFalse(isLocked(profile, today: "2026-08-31"))
        XCTAssertTrue(isLocked(profile, today: "2026-09-01"))
        XCTAssertTrue(isLocked(profile, today: "2027-01-01"))
    }

    func testIsLockedAcrossYearEnd() {
        let profile = Profile(name: "New Year", expires: "2026-12-31")
        XCTAssertFalse(isLocked(profile, today: "2026-12-31"))
        XCTAssertTrue(isLocked(profile, today: "2027-01-01"))
    }

    func testNextColor() {
        XCTAssertEqual(nextColor([]), "blue")
        XCTAssertEqual(nextColor(["blue", "orange"]), "green")
        XCTAssertEqual(nextColor(memberColors), "blue")
    }

    func testSortedProfiles() {
        let names = sortedProfiles([Profile(name: "trip"), Profile(name: "Home"), Profile(name: "anna")]).map(\.name)
        XCTAssertEqual(names, ["anna", "Home", "trip"])
    }

    func testHasSplits() {
        var profile = Profile(name: "Trip", members: [Member(id: you, name: "Anna"), Member(id: friend, name: "Ben")])
        XCTAssertFalse(hasSplits(profile))
        profile.settlements = [Settlement(from: friend, to: you, amount: 500, date: "2026-05-02")]
        XCTAssertTrue(hasSplits(profile))
        profile.settlements = []
        profile.costs = [Cost(amount: 1000, date: "2026-05-01", paidBy: you, between: [you, friend])]
        XCTAssertTrue(hasSplits(profile))
    }

    func testMemberOrDefault() {
        let profile = Profile(name: "Home", members: [Member(id: friend, name: "Ben"), Member(id: you, name: "Anna", isYou: true)])
        XCTAssertEqual(memberOrDefault(friend, profile), friend)
        XCTAssertEqual(memberOrDefault(UUID(), profile), you)
        XCTAssertEqual(memberOrDefault(nil, profile), you)
        XCTAssertNil(memberOrDefault(UUID(), Profile(name: "Empty")))
    }

    func testRankedCategories() {
        let profile = Profile(name: "Test", plans: [Plan(name: "Plan", startMonth: "2026-01", entries: [Entry(name: "Rent", kind: .spending, category: "Home", amount: 1)])], payments: [
            Payment(name: "Beer", amount: 1, date: "2026-01-01", category: "Going out"),
            Payment(name: "Wine", amount: 1, date: "2026-01-02", category: " going out "),
            Payment(name: "Bread", amount: 1, date: "2026-01-03", category: "Groceries"),
            Payment(name: "Milk", amount: 1, date: "2026-01-04", category: "Groceries"),
            Payment(name: "Apples", amount: 1, date: "2026-01-05", category: "groceries"),
            Payment(name: "Empty", amount: 1, date: "2026-01-06", category: "  "),
        ])
        XCTAssertEqual(rankedCategories(profile), ["Groceries", "Going out", "Home"])
    }

    func testMatchingCategories() {
        let all = ["Groceries", "Going out", "Home", "Car"]
        XCTAssertEqual(matchingCategories("", all), all)
        XCTAssertEqual(matchingCategories("gro", all), ["Groceries"])
        XCTAssertEqual(matchingCategories(" G ", all), ["Groceries", "Going out"])
        XCTAssertEqual(matchingCategories("o", all), ["Groceries", "Going out", "Home"])
        XCTAssertEqual(matchingCategories("home", all), [])
        XCTAssertEqual(matchingCategories("xyz", all), [])
    }

    func testCategoryForName() {
        let profile = Profile(name: "Test", plans: [Plan(name: "Plan", startMonth: "2026-01", entries: [Entry(name: "Rent", kind: .spending, category: "Home", amount: 1)])], payments: [
            Payment(name: "Beer", amount: 1, date: "2026-01-01", category: "Drinks"),
            Payment(name: "Beer", amount: 1, date: "2026-01-02", category: "Going out"),
            Payment(name: "Beer", amount: 1, date: "2026-01-03"),
        ])
        XCTAssertEqual(categoryFor(" beer ", profile), "Going out")
        XCTAssertEqual(categoryFor("Rent", profile), "Home")
        XCTAssertNil(categoryFor("Coffee", profile))
        XCTAssertNil(categoryFor("", profile))
    }
}
