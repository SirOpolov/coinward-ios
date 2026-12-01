import XCTest
@testable import Coinward

@MainActor
final class BackupTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard

    private func makeStore() -> Store {
        Store(directory: directory, defaults: defaults)
    }

    private func profile(_ name: String, at seconds: TimeInterval, id: UUID = UUID()) -> Profile {
        Profile(id: id, name: name, updatedAt: Date(timeIntervalSince1970: seconds))
    }

    func testMergeAddsNewProfiles() {
        let summary = merge([profile("Home", at: 100)], [profile("Trip", at: 50)])
        XCTAssertEqual(summary.added.map(\.name), ["Trip"])
        XCTAssertEqual(summary.updated, [])
        XCTAssertEqual(summary.unchanged, 0)
    }

    func testMergeNewerReplacesOlder() {
        let id = UUID()
        let summary = merge([profile("Old", at: 100, id: id)], [profile("New", at: 200, id: id)])
        XCTAssertEqual(summary.updated.map(\.name), ["New"])
        XCTAssertEqual(summary.added, [])
    }

    func testMergeKeepsNewerAndEqualLocalProfiles() {
        let newer = UUID()
        let same = UUID()
        let summary = merge([profile("Local", at: 300, id: newer), profile("Same", at: 100, id: same)],
                            [profile("Backup", at: 200, id: newer), profile("Same copy", at: 100, id: same)])
        XCTAssertEqual(summary.added, [])
        XCTAssertEqual(summary.updated, [])
        XCTAssertEqual(summary.unchanged, 2)
    }

    func testMergeTakesTheNewestDuplicateOfTheBackup() {
        let id = UUID()
        let summary = merge([], [profile("First", at: 100, id: id), profile("Newest", at: 300, id: id), profile("Middle", at: 200, id: id)])
        XCTAssertEqual(summary.added.map(\.name), ["Newest"])
        XCTAssertEqual(summary.unchanged, 0)
    }

    func testMergeOfNothing() {
        XCTAssertEqual(merge([profile("Home", at: 1)], []), MergeSummary())
        XCTAssertEqual(merge([], []), MergeSummary())
    }

    func testBackupRoundTrip() throws {
        let member = Member(name: "Anna", income: 200_000, methods: [PayMethod(kind: .sepa, value: "DE89370400440532013000", name: "Anna", bic: "COBADEFF")], isYou: true)
        let full = Profile(name: "Home", members: [member], payments: [Payment(name: "Rent", amount: 90_000, date: "2026-01-01", every: 1)], expires: "2026-12-31", updatedAt: Date(timeIntervalSince1970: 1_780_000_000))
        let trip = profile("Trip", at: 1_700_000_000)
        let data = try encodeBackup(Backup(profiles: [full, trip]))
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(json.contains("\"version\" : 1"))
        XCTAssertEqual(try decodeBackup(data), [full, trip])
    }

    func testOldBackupsHaveNoAccount() throws {
        let json = """
        {"version": 1, "exportedAt": "2026-01-01T00:00:00Z", "profiles": []}
        """
        XCTAssertEqual(try decodeBackup(Data(json.utf8)), [])
        XCTAssertNil(decodeBackupAccount(Data(json.utf8)))
        XCTAssertNil(decodeBackupAccount(try encodeProfile(profile("Single", at: 1_700_000_000))))
    }

    func testAccountRoundTripsThroughABackup() throws {
        let account = Account(name: "Anna", username: "anna", photo: Data([9, 8, 7]), stats: ["saved"])
        let url = try writeBackup([profile("Home", at: 1_700_000_000)], account: account)
        let data = try Data(contentsOf: url)
        XCTAssertEqual(decodeBackupAccount(data), account)
        XCTAssertEqual(try decodeBackup(data).map(\.name), ["Home"])
        let empty = try writeBackup([], account: Account())
        XCTAssertNil(decodeBackupAccount(try Data(contentsOf: empty)))
    }

    func testImportedAccountOnlyFillsAnEmptyOne() {
        let local = Account(name: "Local")
        let incoming = Account(name: "Backup")
        XCTAssertEqual(mergeAccount(local, incoming), local)
        XCTAssertEqual(mergeAccount(Account(), incoming), incoming)
        XCTAssertEqual(mergeAccount(Account(), nil), Account())
        XCTAssertEqual(mergeAccount(Account(), Account()), Account())
    }

    func testDecodesASingleProfileFile() throws {
        let single = profile("Single", at: 1_700_000_000)
        XCTAssertEqual(try decodeBackup(encodeProfile(single)), [single])
    }

    func testRejectsOtherFiles() {
        XCTAssertThrowsError(try decodeBackup(Data("not json".utf8)))
        XCTAssertThrowsError(try decodeBackup(Data("{\"name\": \"no id\"}".utf8)))
        XCTAssertThrowsError(try decodeBackup(Data()))
    }

    func testDecodesAnEmptyBackup() throws {
        let data = try encodeBackup(Backup())
        XCTAssertEqual(try decodeBackup(data), [])
    }

    func testWriteBackupCreatesAReadableFile() throws {
        let url = try writeBackup([profile("Home", at: 1_700_000_000)])
        XCTAssertEqual(url.pathExtension, "json")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("Coinward Backup "))
        XCTAssertEqual(try decodeBackup(Data(contentsOf: url)).map(\.name), ["Home"])
    }

    func testRestoreKeepsTimestampsAndSavesToDisk() throws {
        let store = makeStore()
        let local = store.create(name: "Local", currency: "EUR")
        var older = local
        older.name = "Older"
        older.updatedAt = Date(timeIntervalSince1970: 1)
        let trip = profile("Trip", at: 1_700_000_000)

        let summary = store.restore([older, trip])
        XCTAssertEqual(summary.added.map(\.name), ["Trip"])
        XCTAssertEqual(summary.updated, [])
        XCTAssertEqual(summary.unchanged, 1)
        XCTAssertEqual(store.profiles.map(\.name), ["Local", "Trip"])

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.profile(trip.id)?.updatedAt, trip.updatedAt)
        XCTAssertEqual(reloaded.profile(local.id)?.name, "Local")
    }

    func testRestoreReplacesOlderProfiles() throws {
        let store = makeStore()
        var local = store.create(name: "Local", currency: "EUR")
        local.name = "From backup"
        local.updatedAt = Date(timeIntervalSince1970: 4_000_000_000)
        let summary = store.restore([local])
        XCTAssertEqual(summary.updated.map(\.name), ["From backup"])
        XCTAssertEqual(makeStore().profile(local.id)?.name, "From backup")
        XCTAssertEqual(makeStore().profile(local.id)?.updatedAt, local.updatedAt)
    }

    func testRestoreIntoAnEmptyStoreSelectsAProfile() {
        let store = makeStore()
        store.restore([profile("Trip", at: 1)])
        XCTAssertEqual(store.active?.name, "Trip")
        XCTAssertEqual(store.personal?.name, "Trip")
    }

    func testRestoreKeepsTheLocalPersonalSpace() {
        let store = makeStore()
        let local = store.create(name: "Local", currency: "EUR")
        var other = profile("Other phone", at: 1)
        other.isPersonal = true
        store.restore([other])
        XCTAssertEqual(store.personal?.id, local.id)
        XCTAssertNil(store.profile(other.id)?.isPersonal)
        XCTAssertEqual(makeStore().profiles.filter { $0.isPersonal == true }.map(\.id), [local.id])
    }

    func testLockedProfilesCannotBeChanged() throws {
        let store = makeStore()
        store.create(name: "Home", currency: "EUR")
        let created = store.create(name: "Trip", currency: "EUR")
        store.unlock(created.id, until: "2000-01-01")
        XCTAssertTrue(isLocked(try XCTUnwrap(store.profile(created.id)), today: isoDay(.now)))

        store.update(created.id) { $0.name = "Changed" }
        XCTAssertEqual(store.profile(created.id)?.name, "Trip")
        XCTAssertEqual(makeStore().profile(created.id)?.name, "Trip")
    }

    func testUnlockRemovesOrExtendsTheEndDate() throws {
        let store = makeStore()
        store.create(name: "Home", currency: "EUR")
        let created = store.create(name: "Trip", currency: "EUR")
        store.unlock(created.id, until: "2000-01-01")

        let later = try XCTUnwrap(addDays(isoDay(.now), 7))
        store.unlock(created.id, until: later)
        XCTAssertEqual(store.profile(created.id)?.expires, later)
        store.update(created.id) { $0.name = "Open again" }
        XCTAssertEqual(store.profile(created.id)?.name, "Open again")

        store.unlock(created.id, until: "2000-01-01")
        store.unlock(created.id, until: nil)
        XCTAssertNil(makeStore().profile(created.id)?.expires)
        store.update(created.id) { $0.name = "Forever" }
        XCTAssertEqual(makeStore().profile(created.id)?.name, "Forever")
    }

    func testProfilesEndingTodayCanStillBeChanged() {
        let store = makeStore()
        store.create(name: "Home", currency: "EUR")
        let created = store.create(name: "Trip", currency: "EUR")
        store.unlock(created.id, until: isoDay(.now))
        store.update(created.id) { $0.name = "Last day" }
        XCTAssertEqual(store.profile(created.id)?.name, "Last day")
    }

    func testAddDays() {
        XCTAssertEqual(addDays("2026-01-31", 1), "2026-02-01")
        XCTAssertEqual(addDays("2026-12-25", 7), "2027-01-01")
        XCTAssertEqual(addDays("2028-02-28", 1), "2028-02-29")
        XCTAssertEqual(addDays("2026-03-01", -1), "2026-02-28")
        XCTAssertEqual(addDays("2026-03-29", 30), "2026-04-28")
        XCTAssertEqual(addDays("2026-05-05", 0), "2026-05-05")
        XCTAssertNil(addDays("2026-02-30", 1))
        XCTAssertNil(addDays("broken", 1))
    }

    func testIsLockedAfterExtending() throws {
        var trip = Profile(name: "Trip", expires: "2026-08-31")
        XCTAssertTrue(isLocked(trip, today: "2026-09-02"))
        trip.expires = try XCTUnwrap(addDays("2026-09-02", 7))
        XCTAssertFalse(isLocked(trip, today: "2026-09-02"))
        XCTAssertFalse(isLocked(trip, today: "2026-09-09"))
        XCTAssertTrue(isLocked(trip, today: "2026-09-10"))
        trip.expires = nil
        XCTAssertFalse(isLocked(trip, today: "2099-12-31"))
    }

    func testRestoreSkipsProfilesWhoseFileCannotBeRead() throws {
        let id = UUID()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let broken = directory.appending(path: "profile-\(id.uuidString).json")
        let content = Data("{\"name\": \"broken\"".utf8)
        try content.write(to: broken)

        let store = makeStore()
        let summary = store.restore([profile("Backup", at: 1, id: id), profile("Trip", at: 1)])
        XCTAssertEqual(summary.added.map(\.name), ["Trip"])
        XCTAssertEqual(summary.skipped, 1)
        XCTAssertEqual(try Data(contentsOf: broken), content)
        XCTAssertNil(store.profile(id))
        XCTAssertEqual(makeStore().profiles.map(\.name), ["Trip"])
    }

    func testUpdateReportsWhetherItSaved() throws {
        let store = makeStore()
        store.create(name: "Home", currency: "EUR")
        let created = store.create(name: "Trip", currency: "EUR")
        XCTAssertTrue(store.update(created.id) { $0.name = "Open" })
        XCTAssertNil(store.error)
        XCTAssertFalse(store.update(UUID()) { $0.name = "Nobody" })
        XCTAssertNil(store.error)

        store.unlock(created.id, until: "2000-01-01")
        XCTAssertFalse(store.update(created.id) { $0.name = "Changed" })
        XCTAssertNotNil(store.error)
        XCTAssertEqual(store.profile(created.id)?.name, "Open")
    }
}
