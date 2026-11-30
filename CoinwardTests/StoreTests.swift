import XCTest
@testable import Coinward

@MainActor
final class StoreTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard

    private func makeStore() -> Store {
        Store(directory: directory, defaults: defaults)
    }

    func testStartsEmpty() {
        let store = makeStore()
        XCTAssertTrue(store.profiles.isEmpty)
        XCTAssertNil(store.active)
        XCTAssertNil(store.error)
    }

    func testCreateSavesAndSelects() {
        let store = makeStore()
        let profile = store.create(name: "Home", currency: "USD")
        XCTAssertEqual(store.activeId, profile.id)
        XCTAssertEqual(store.active?.name, "Home")
        XCTAssertEqual(profile.members.count, 1)
        XCTAssertEqual(profile.members.first?.isYou, true)
        XCTAssertEqual(profile.members.first?.color, "blue")

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.profiles, store.profiles)
        XCTAssertEqual(reloaded.activeId, profile.id)
    }

    func testSaveSetsWholeSecondUpdatedAt() throws {
        let store = makeStore()
        var profile = store.create(name: "Home", currency: "EUR")
        profile.updatedAt = Date(timeIntervalSince1970: 0)
        store.save(profile)
        let saved = try XCTUnwrap(store.profile(profile.id))
        XCTAssertGreaterThan(saved.updatedAt, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(saved.updatedAt.timeIntervalSince1970.rounded(.down), saved.updatedAt.timeIntervalSince1970)
        XCTAssertEqual(makeStore().profile(profile.id), saved)
    }

    func testUpdate() {
        let store = makeStore()
        let profile = store.create(name: "Home", currency: "EUR")
        store.update(profile.id) { $0.payments.append(Payment(name: "Coffee", amount: 350, date: "2026-03-02")) }
        store.update(UUID()) { $0.name = "Nobody" }
        XCTAssertEqual(makeStore().profile(profile.id)?.payments.map(\.name), ["Coffee"])
        XCTAssertEqual(store.profiles.count, 1)
    }

    func testProfilesAreSortedByName() {
        let store = makeStore()
        store.create(name: "Trip", currency: "EUR")
        store.create(name: "home", currency: "EUR")
        XCTAssertEqual(store.profiles.map(\.name), ["home", "Trip"])
        XCTAssertEqual(makeStore().profiles.map(\.name), ["home", "Trip"])
    }

    func testDeleteSelectsAnotherProfile() {
        let store = makeStore()
        let first = store.create(name: "A", currency: "EUR")
        let second = store.create(name: "B", currency: "EUR")
        XCTAssertEqual(store.activeId, second.id)
        store.delete(second.id)
        XCTAssertEqual(store.profiles.map(\.id), [first.id])
        XCTAssertEqual(store.activeId, first.id)
        XCTAssertEqual(makeStore().profiles.map(\.id), [first.id])
        store.delete(first.id)
        XCTAssertNil(store.active)
        XCTAssertNil(store.error)
    }

    func testBrokenFileIsKeptAndReported() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let broken = directory.appending(path: "profile-\(UUID().uuidString).json")
        let content = Data("{\"name\": \"no id\"".utf8)
        try content.write(to: broken)

        let store = makeStore()
        XCTAssertTrue(store.profiles.isEmpty)
        XCTAssertNotNil(store.error)

        store.create(name: "New", currency: "EUR")
        XCTAssertEqual(try Data(contentsOf: broken), content)
        XCTAssertEqual(makeStore().profiles.map(\.name), ["New"])
    }

    func testIgnoresOtherFiles() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: directory.appending(path: "notes.txt"))
        try Data("x".utf8).write(to: directory.appending(path: "profile-old.json.bak"))
        let store = makeStore()
        XCTAssertTrue(store.profiles.isEmpty)
        XCTAssertNil(store.error)
    }

    func testUnknownActiveIdFallsBackToFirstProfile() {
        let store = makeStore()
        let profile = store.create(name: "Home", currency: "EUR")
        store.activeId = UUID()
        XCTAssertEqual(store.active?.id, profile.id)
    }
}
