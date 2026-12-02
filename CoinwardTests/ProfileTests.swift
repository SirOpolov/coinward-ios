import XCTest
@testable import Coinward

final class ProfileTests: XCTestCase {
    private let anna = Member(name: "Anna", color: "blue", income: 200_000, isYou: true)
    private let ben = Member(name: "Ben", color: "green", income: 100_000)

    func testUpsertAppendsAndReplaces() {
        var list = [Entry(name: "Rent", amount: 1)]
        let added = Entry(name: "Food", amount: 2)
        upsert(added, in: &list)
        XCTAssertEqual(list.map(\.name), ["Rent", "Food"])
        var changed = list[0]
        changed.amount = 5
        upsert(changed, in: &list)
        XCTAssertEqual(list.map(\.name), ["Rent", "Food"])
        XCTAssertEqual(list[0].amount, 5)
    }

    func testSaveMemberAddsAMember() {
        var profile = Profile(name: "Home", members: [anna])
        saveMember(ben, in: &profile)
        XCTAssertEqual(profile.members.map(\.name), ["Anna", "Ben"])
        XCTAssertEqual(profile.members[0].isYou, true)
    }

    func testOnlyOneMemberIsYou() {
        var profile = Profile(name: "Home", members: [anna, ben])
        var you = ben
        you.isYou = true
        saveMember(you, in: &profile)
        XCTAssertNil(profile.members[0].isYou)
        XCTAssertEqual(profile.members[1].isYou, true)
        XCTAssertEqual(profileErrors(profile), [])

        var newYou = Member(name: "Cleo", isYou: true)
        newYou.color = nextColor(profile.members.map(\.color))
        saveMember(newYou, in: &profile)
        XCTAssertEqual(profile.members.filter { $0.isYou == true }.map(\.name), ["Cleo"])
        XCTAssertEqual(profile.members[2].color, "orange")
    }

    func testSavingYouAgainKeepsTheMarker() {
        var profile = Profile(name: "Home", members: [anna, ben])
        var renamed = anna
        renamed.name = "Anna Berg"
        saveMember(renamed, in: &profile)
        XCTAssertEqual(profile.members[0].name, "Anna Berg")
        XCTAssertEqual(profile.members[0].isYou, true)
    }

    func testRemoveMemberClearsThePayer() {
        let coffee = Payment(name: "Coffee", amount: 350, date: "2026-03-02", memberId: ben.id)
        let rent = Payment(name: "Rent", amount: 90_000, date: "2026-03-01", memberId: anna.id)
        var profile = Profile(name: "Home", members: [anna, ben], payments: [coffee, rent])
        removeMember(ben.id, from: &profile)
        XCTAssertEqual(profile.members.map(\.id), [anna.id])
        XCTAssertEqual(profile.payments.count, 2)
        XCTAssertNil(profile.payments[0].memberId)
        XCTAssertEqual(profile.payments[0].amount, 350)
        XCTAssertEqual(profile.payments[1].memberId, anna.id)
    }

    func testRemoveMemberSharesTheirPlanEntries() {
        let gym = Entry(name: "Gym", kind: .spending, amount: 3_000, memberId: ben.id)
        let rent = Entry(name: "Rent", kind: .spending, amount: 90_000, memberId: anna.id)
        var profile = Profile(name: "Home", members: [anna, ben], plans: [Plan(name: "Plan", startMonth: "2026-01", entries: [gym, rent])])
        removeMember(ben.id, from: &profile)
        XCTAssertNil(profile.plans[0].entries[0].memberId)
        XCTAssertEqual(profile.plans[0].entries[1].memberId, anna.id)
    }

    func testOldEntriesAreShared() throws {
        let json = #"{"id": "\#(UUID().uuidString)", "name": "Rent", "kind": "spending", "amount": 100}"#
        let entry = try JSONDecoder().decode(Entry.self, from: Data(json.utf8))
        XCTAssertNil(entry.memberId)
        XCTAssertEqual(entry.amount, 100)
    }

    func testRemoveMemberKeepsTheLastOne() {
        var profile = Profile(name: "Solo", members: [anna])
        removeMember(anna.id, from: &profile)
        XCTAssertEqual(profile.members, [anna])
    }

    func testRemoveUnknownMemberChangesNothing() {
        var profile = Profile(name: "Home", members: [anna, ben])
        removeMember(UUID(), from: &profile)
        XCTAssertEqual(profile.members, [anna, ben])
    }

    func testDefaultMember() {
        XCTAssertNil(defaultMember(Profile(name: "Empty")))
        XCTAssertEqual(defaultMember(Profile(name: "Home", members: [ben, anna]))?.id, anna.id)
        XCTAssertEqual(defaultMember(Profile(name: "Trip", members: [ben, Member(name: "Cleo")]))?.id, ben.id)
    }

    func testMemberIncomesMoveIntoPlans() throws {
        let busy = Member(name: "Dora", income: 150_000, incomes: [NamedIncome(name: "Side job", amount: 30_000), NamedIncome(name: "Benefit", amount: 0)])
        var old = Profile(name: "Home", members: [busy, Member(name: "Trip friend")], payments: [Payment(name: "Car", amount: 100, date: "2026-02-10")])
        old.version = 2
        let moved = try migrate(old)
        XCTAssertEqual(moved.version, profileVersion)
        XCTAssertEqual(moved.members.map(\.income), [0, 0])
        XCTAssertEqual(moved.members.map(\.incomes), [nil, nil])
        XCTAssertEqual(moved.plans.map(\.startMonth), ["2026-02", "2026-02"])
        XCTAssertEqual(moved.plans.flatMap(\.entries).map(\.amount), [150_000, 30_000])
        XCTAssertEqual(moved.plans.flatMap(\.entries).map(\.memberId), [busy.id, busy.id])
        XCTAssertEqual(moved.plans.flatMap(\.entries).map(\.kind), [.income, .income])
        XCTAssertEqual(month(moved, "2026-03").income, 180_000)
        XCTAssertEqual(try migrate(old).plans.map(\.id), moved.plans.map(\.id))
        XCTAssertEqual(mergeProfile(moved, try migrate(old)).plans.count, 2)
        XCTAssertEqual(try migrate(moved), moved)
    }

    func testCategories() {
        let profile = Profile(
            name: "Home",
            plans: [Plan(name: "Budget", startMonth: "2026-01", entries: [
                Entry(name: "Rent", category: "Home", amount: 1),
                Entry(name: "Food", category: " food ", amount: 1),
                Entry(name: "Misc", amount: 1),
            ])],
            payments: [
                Payment(name: "Lunch", amount: 1, date: "2026-01-02", category: "Food"),
                Payment(name: "Bus", amount: 1, date: "2026-01-02", category: "Transport"),
                Payment(name: "Blank", amount: 1, date: "2026-01-02", category: "   "),
                Payment(name: "Sofa", amount: 1, date: "2026-01-02", category: "home"),
            ]
        )
        XCTAssertEqual(categories(profile), ["food", "Home", "Transport"])
        XCTAssertEqual(categories(Profile(name: "Empty")), [])
    }

    func testEnsurePersonalMarksThePreferredOpenProfile() {
        let home = Profile(name: "Home")
        let trip = Profile(name: "Trip", expires: "2026-05-10")
        XCTAssertEqual(ensurePersonal([], preferred: nil), [])
        XCTAssertEqual(ensurePersonal([home, trip], preferred: home.id).map(\.id), [home.id])
        XCTAssertEqual(ensurePersonal([home, trip], preferred: home.id).first?.isPersonal, true)
        XCTAssertEqual(ensurePersonal([trip, home], preferred: trip.id).map(\.id), [home.id])
        let only = ensurePersonal([trip], preferred: trip.id)
        XCTAssertEqual(only.first?.isPersonal, true)
        XCTAssertNil(only.first?.expires)
    }

    func testEnsurePersonalKeepsOneMarkedProfile() {
        var home = Profile(name: "Home")
        home.isPersonal = true
        var other = Profile(name: "Other")
        other.isPersonal = true
        XCTAssertEqual(ensurePersonal([home, Profile(name: "Trip")], preferred: nil), [])
        let changed = ensurePersonal([home, other], preferred: other.id)
        XCTAssertEqual(changed.map(\.id), [home.id])
        XCTAssertNil(changed.first?.isPersonal)
    }

    func testPersonalSurvivesEncoding() throws {
        var home = Profile(name: "Home")
        home.isPersonal = true
        XCTAssertEqual(try decodeProfile(encodeProfile(home)).isPersonal, true)
        XCTAssertNil(try decodeProfile(encodeProfile(Profile(name: "Trip"))).isPersonal)
    }
}
