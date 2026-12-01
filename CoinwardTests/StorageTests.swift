import CryptoKit
import XCTest
@testable import Coinward

@MainActor
final class StorageTests: XCTestCase {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let key = SymmetricKey(size: .bits256)
    private let iban = "DE89370400440532013000"

    private func profileWithIBAN() -> Profile {
        let member = Member(name: "Anna", methods: [PayMethod(kind: .sepa, value: iban, name: "Anna Berg", bic: "COBADEFF")], isYou: true)
        return Profile(name: "Home", members: [member], updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
    }

    func testSealAndUnseal() throws {
        let sealed = try seal(iban, key)
        XCTAssertTrue(sealed.hasPrefix(sealedPrefix))
        XCTAssertFalse(sealed.contains(iban))
        XCTAssertEqual(try unseal(sealed, key), iban)
        XCTAssertEqual(try seal("", key), "")
        XCTAssertEqual(try unseal("plain", nil), "plain")
    }

    func testTextsThatLookSealedStayReadable() throws {
        XCTAssertEqual(try unseal("sealed: cash", nil), "sealed: cash")
        XCTAssertEqual(try unseal(seal("sealed: cash", key), key), "sealed: cash")
        let foreign = try seal(iban, SymmetricKey(size: .bits256))
        XCTAssertEqual(try unseal(seal(foreign, key), key), foreign)
    }

    func testBackupWithBadRoundsIsRefused() throws {
        let bad = try JSONEncoder().encode(SealedBackup(salt: Data(count: 16), rounds: -1, box: Data(count: 40)))
        XCTAssertThrowsError(try openBackup(bad, password: "whatever"))
        let huge = try JSONEncoder().encode(SealedBackup(salt: Data(count: 16), rounds: Int(UInt32.max) + 1, box: Data(count: 40)))
        XCTAssertThrowsError(try openBackup(huge, password: "whatever"))
    }

    func testSealedValuesNeedTheRightKey() throws {
        let sealed = try seal(iban, key)
        XCTAssertThrowsError(try unseal(sealed, nil))
        XCTAssertThrowsError(try unseal(sealed, SymmetricKey(size: .bits256)))
    }

    func testProfileFieldsRoundTrip() throws {
        let profile = profileWithIBAN()
        let sealed = try sealFields(profile, key)
        XCTAssertNotEqual(sealed.members[0].methods?[0].value, iban)
        XCTAssertEqual(try openFields(sealed, key), profile)
        XCTAssertEqual(try sealFields(profile, nil), profile)
    }

    func testAccountFieldsRoundTrip() throws {
        let account = Account(name: "Sam", email: "sam@example.com", phone: "+49 170 1234567")
        let sealed = try sealAccount(account, key)
        XCTAssertNotEqual(sealed.email, account.email)
        XCTAssertEqual(sealed.name, "Sam")
        XCTAssertEqual(try openAccount(sealed, key), account)
    }

    func testFileStorageNeverWritesPaymentDetailsInPlainText() throws {
        let storage = FileStorage(directory: directory, key: key)
        let profile = profileWithIBAN()
        try storage.save(profile)
        let text = try String(contentsOf: directory.appending(path: "profile-\(profile.id.uuidString).json"), encoding: .utf8)
        XCTAssertFalse(text.contains(iban))
        XCTAssertFalse(text.contains("COBADEFF"))
        XCTAssertEqual(storage.load().profiles, [profile])
    }

    func testFileWithoutItsKeyIsLeftAlone() throws {
        let profile = profileWithIBAN()
        try FileStorage(directory: directory, key: key).save(profile)
        let result = FileStorage(directory: directory, key: nil).load()
        XCTAssertEqual(result.profiles, [])
        XCTAssertEqual(result.broken, ["profile-\(profile.id.uuidString).json"])
        let store = Store(storage: FileStorage(directory: directory, key: nil), defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard)
        XCTAssertNotNil(store.error)
        XCTAssertEqual(FileStorage(directory: directory, key: key).load().profiles, [profile])
    }

    func testDetailsSealedWithAnotherKeyAreClearedAndTheOldFileKept() throws {
        let profile = profileWithIBAN()
        try FileStorage(directory: directory, key: key).save(profile)
        let result = FileStorage(directory: directory, key: SymmetricKey(size: .bits256)).load()
        XCTAssertEqual(result.broken, [])
        XCTAssertEqual(result.cleared, ["Home"])
        XCTAssertEqual(result.profiles.first?.members[0].methods?[0].value, "")
        XCTAssertEqual(result.profiles.first?.members[0].name, "Anna")
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appending(path: "profile-\(profile.id.uuidString).sealed").path(percentEncoded: false)))
    }

    func testAccountWithoutItsKeyIsNeverOverwritten() throws {
        let account = Account(name: "Sam", email: "sam@example.com")
        try FileStorage(directory: directory, key: key).saveAccount(account)
        XCTAssertThrowsError(try FileStorage(directory: directory, key: nil).saveAccount(Account(name: "Other")))
        XCTAssertEqual(FileStorage(directory: directory, key: key).load().account, account)
    }

    func testOldFilesAreMigratedAndNewerFilesRefused() throws {
        let old = try decodeProfile(Data("{\"id\": \"\(UUID().uuidString)\", \"name\": \"Old\"}".utf8))
        XCTAssertEqual(old.version, profileVersion)
        var newer = Profile(name: "Future")
        newer.version = profileVersion + 1
        XCTAssertThrowsError(try decodeProfile(encodeProfile(newer)))
        XCTAssertThrowsError(try decodeBackup(encodeBackup(Backup(profiles: [newer]))))
    }

    func testSavingStampsChangedRecordsAndNotesDeletions() {
        let rent = Payment(name: "Rent", amount: 900, date: "2026-01-01")
        let coffee = Payment(name: "Coffee", amount: 3, date: "2026-01-02")
        let first = Date(timeIntervalSince1970: 100)
        let second = Date(timeIntervalSince1970: 200)
        let stored = stamped(Profile(name: "Home", payments: [rent, coffee]), since: nil, at: first)
        XCTAssertEqual(stored.payments.map(\.updatedAt), [first, first])

        var changed = stored
        changed.payments[0].amount = 950
        changed.payments.remove(at: 1)
        let saved = stamped(changed, since: stored, at: second)
        XCTAssertEqual(saved.payments.map(\.updatedAt), [second])
        XCTAssertEqual(saved.deletions, [Deletion(id: coffee.id, at: second)])

        let untouched = stamped(saved, since: saved, at: Date(timeIntervalSince1970: 300))
        XCTAssertEqual(untouched, saved)
    }

    func testMergeKeepsTheNewerRecordOfEachSide() {
        let id = UUID()
        let old = Date(timeIntervalSince1970: 100)
        let new = Date(timeIntervalSince1970: 200)
        var phone = Profile(id: id, name: "Home", payments: [Payment(name: "Rent", amount: 900, date: "2026-01-01", updatedAt: old)], updatedAt: new)
        var tablet = phone
        tablet.payments[0].amount = 950
        tablet.payments[0].updatedAt = new
        tablet.updatedAt = old
        phone.payments.append(Payment(name: "Coffee", amount: 3, date: "2026-01-02", updatedAt: new))

        let merged = mergeProfile(phone, tablet)
        XCTAssertEqual(merged.payments.map(\.amount), [950, 3])
        XCTAssertEqual(merged.updatedAt, new)
    }

    func testMergeDoesNotBringBackDeletedRecords() {
        let id = UUID()
        let coffee = Payment(name: "Coffee", amount: 3, date: "2026-01-02", updatedAt: Date(timeIntervalSince1970: 100))
        let old = Profile(id: id, name: "Home", payments: [coffee], updatedAt: Date(timeIntervalSince1970: 100))
        let deleted = Profile(id: id, name: "Home", payments: [], updatedAt: Date(timeIntervalSince1970: 200), deletions: [Deletion(id: coffee.id, at: Date(timeIntervalSince1970: 200))])
        XCTAssertEqual(mergeProfile(old, deleted).payments, [])
        XCTAssertEqual(mergeProfile(deleted, old).payments, [])

        var edited = coffee
        edited.updatedAt = Date(timeIntervalSince1970: 300)
        var later = old
        later.payments = [edited]
        XCTAssertEqual(mergeProfile(deleted, later).payments, [edited])
    }

    func testSealedBackupRoundTrip() throws {
        let plain = try encodeBackup(Backup(profiles: [profileWithIBAN()]))
        let sealed = try sealBackup(plain, password: "correct horse", rounds: 1_000)
        XCTAssertTrue(isSealedBackup(sealed))
        XCTAssertFalse(isSealedBackup(plain))
        XCTAssertFalse(String(decoding: sealed, as: UTF8.self).contains(iban))
        XCTAssertEqual(try openBackup(sealed, password: "correct horse"), plain)
        XCTAssertThrowsError(try openBackup(sealed, password: "wrong horse"))
    }

    func testPasswordKeyIsStable() {
        let salt = Data(repeating: 7, count: 16)
        let one = passwordKey("secret password", salt: salt, rounds: 1_000).withUnsafeBytes { Data($0) }
        let two = passwordKey("secret password", salt: salt, rounds: 1_000).withUnsafeBytes { Data($0) }
        let other = passwordKey("secret passwort", salt: salt, rounds: 1_000).withUnsafeBytes { Data($0) }
        XCTAssertEqual(one, two)
        XCTAssertNotEqual(one, other)
    }

    func testBackupPasswordErrors() {
        XCTAssertEqual(backupPasswordErrors("long enough", "long enough"), [])
        XCTAssertEqual(backupPasswordErrors("short", "short"), [.shortPassword])
        XCTAssertEqual(backupPasswordErrors("long enough", "long enougj"), [.passwordMismatch])
    }
}
