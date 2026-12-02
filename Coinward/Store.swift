import Foundation
import Observation
import GlassCore

/// The profile as JSON with ISO 8601 dates and sorted keys.
func encodeProfile(_ profile: Profile) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(profile)
}

/// A profile from JSON written by `encodeProfile` of this or any older app version, migrated to `profileVersion`.
/// Throws for a file of a newer app version.
func decodeProfile(_ data: Data) throws -> Profile {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try migrate(decoder.decode(Profile.self, from: data))
}

/// A profile of an older file format brought to `profileVersion`, one version step after the other. Throws for
/// a profile of a newer app version, which must not be read or overwritten here.
func migrate(_ profile: Profile) throws -> Profile {
    guard profile.version <= profileVersion else {
        throw StorageError(message: tr("A space was saved by a newer version of Coinward. Update the app to open it."))
    }
    var result = profile
    if result.version < 2 {
        result.version = 2
    }
    if result.version < 3 {
        result = movingIncomesToPlans(result, month: isoMonth(.now))
        result.version = 3
    }
    return result
}

/// A storage problem with a message for the user.
struct StorageError: LocalizedError {
    let message: String

    var errorDescription: String? {
        message
    }
}

/// The account as JSON with sorted keys.
func encodeAccount(_ account: Account) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(account)
}

/// An account from JSON written by `encodeAccount`.
func decodeAccount(_ data: Data) throws -> Account {
    try JSONDecoder().decode(Account.self, from: data)
}

/// Profiles with the personal space first, then sorted by name, ignoring case.
func sortedProfiles(_ profiles: [Profile]) -> [Profile] {
    profiles.sorted {
        if ($0.isPersonal == true) != ($1.isPersonal == true) {
            return $0.isPersonal == true
        }
        return $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
}

/// App state on top of a `ProfileStorage`: the profiles, the account, the active profile in `UserDefaults` and
/// the last error. Only `load()`, `save(_:)`, `restore(_:)`, `saveAccount(_:)` and `delete(_:)` reach the storage,
/// so a cloud storage can replace the files later without touching any view.
@MainActor
@Observable
final class Store {
    var profiles: [Profile] = []
    var account = Account()
    var error: String?
    var activeId: UUID? {
        didSet {
            defaults.set(activeId?.uuidString, forKey: "activeProfile")
        }
    }

    private let storage: ProfileStorage
    private let defaults: UserDefaults

    /// The app uses files in Application Support and the standard defaults, tests pass their own.
    init(storage: ProfileStorage = FileStorage(directory: .applicationSupportDirectory), defaults: UserDefaults = .standard) {
        self.storage = storage
        self.defaults = defaults
        activeId = defaults.string(forKey: "activeProfile").flatMap { UUID(uuidString: $0) }
        load()
    }

    /// A store on files in `directory`.
    convenience init(directory: URL, defaults: UserDefaults = .standard) {
        self.init(storage: FileStorage(directory: directory), defaults: defaults)
    }

    /// The selected profile, or the first one when none is selected.
    var active: Profile? {
        profiles.first { $0.id == activeId } ?? profiles.first
    }

    /// The personal space of the account.
    var personal: Profile? {
        profiles.first { $0.isPersonal == true }
    }

    /// The profile with this id.
    func profile(_ id: UUID) -> Profile? {
        profiles.first { $0.id == id }
    }

    /// Reads every profile and the account. What cannot be read is reported in `error` and left in the storage
    /// unchanged, so it is never overwritten: saving only writes the profiles that loaded. Sealed details that cannot
    /// be opened any more are cleared and reported too.
    func load() {
        let result = storage.load()
        profiles = sortedProfiles(result.profiles)
        account = result.account ?? Account()
        if !result.broken.isEmpty {
            error = tr("Could not read \(result.broken.joined(separator: ", ")). The file was left unchanged.")
        } else if !result.cleared.isEmpty {
            error = tr("Payment details in \(result.cleared.joined(separator: ", ")) could not be opened on this iPhone and were removed. Enter them again. A copy of the old file was kept.")
        }
        keepOnePersonal(preferred: activeId)
    }

    /// Saves the profile with a fresh `updatedAt` and puts it into `profiles`. Records that changed since the stored
    /// version get the same time, records that are gone are noted as deleted. False when saving failed.
    @discardableResult
    func save(_ profile: Profile) -> Bool {
        let now = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down))
        var saved = stamped(profile, since: self.profile(profile.id), at: now)
        saved.updatedAt = now
        return write(saved)
    }

    /// Changes the stored profile with this id and saves it. True when it was saved. Does nothing and returns false
    /// for an unknown id, and for a profile that is locked because it expired, which also sets `error`:
    /// only `unlock(_:until:)` changes those.
    @discardableResult
    func update(_ id: UUID, _ change: (inout Profile) -> Void) -> Bool {
        guard var copy = profile(id) else { return false }
        guard !isLocked(copy, today: isoDay(.now)) else {
            error = tr("This space ended on \(longDayName(copy.expires ?? "")). Unlock it to make changes.")
            return false
        }
        change(&copy)
        return save(copy)
    }

    /// Sets a new expiry day of a profile, nil keeps it open for good. Works on locked profiles too. The personal
    /// space never ends, so it always stays open.
    func unlock(_ id: UUID, until day: String?) {
        guard var copy = profile(id) else { return }
        copy.expires = copy.isPersonal == true ? nil : day
        save(copy)
    }

    /// Makes this profile the personal space: it loses its end date and the old personal space becomes a normal one.
    func makePersonal(_ id: UUID) {
        guard var copy = profile(id), copy.isPersonal != true else { return }
        if var old = personal {
            old.isPersonal = nil
            save(old)
        }
        copy.isPersonal = true
        copy.expires = nil
        save(copy)
    }

    /// Merges profiles from a backup: new ones are added, profiles on both sides are merged record by record,
    /// everything else stays. A profile that is in the storage but could not be read is skipped, so it is never
    /// overwritten.
    @discardableResult
    func restore(_ incoming: [Profile]) -> MergeSummary {
        let before = personal?.id
        var summary = merge(profiles, incoming)
        let broken = summary.added.filter { storage.contains($0.id) }
        summary.added.removeAll { item in broken.contains { $0.id == item.id } }
        summary.skipped = broken.count
        for profile in summary.added + summary.updated {
            write(profile)
        }
        keepOnePersonal(preferred: before)
        return summary
    }

    /// Saves the account and keeps it. False when saving failed. An account that could not be read is never
    /// overwritten.
    @discardableResult
    func saveAccount(_ updated: Account) -> Bool {
        do {
            try storage.saveAccount(updated)
        } catch {
            self.error = error.localizedDescription
            return false
        }
        account = updated
        return true
    }

    /// Removes the profile and selects another profile when it was the active one. The personal space is never
    /// removed, which sets `error`.
    func delete(_ id: UUID) {
        guard profile(id)?.isPersonal != true else {
            error = tr("Your personal space can't be deleted.")
            return
        }
        do {
            try storage.delete(id)
        } catch {
            self.error = error.localizedDescription
            return
        }
        profiles.removeAll { $0.id == id }
        if activeId == id {
            activeId = profiles.first?.id
        }
    }

    /// Creates, saves and selects a profile with one member marked as "You". The first profile is the personal space.
    @discardableResult
    func create(name: String, currency: String) -> Profile {
        let member = Member(name: tr("You"), color: nextColor([]), isYou: true)
        let profile = Profile(name: name, currency: currency, members: [member])
        save(profile)
        keepOnePersonal(preferred: profile.id)
        activeId = profile.id
        return self.profile(profile.id) ?? profile
    }

    /// Saves the profiles that must change so exactly one is the personal space.
    private func keepOnePersonal(preferred: UUID?) {
        for profile in ensurePersonal(profiles, preferred: preferred) {
            save(profile)
        }
    }

    @discardableResult
    private func write(_ profile: Profile) -> Bool {
        do {
            try storage.save(profile)
        } catch {
            self.error = error.localizedDescription
            return false
        }
        var list = profiles.filter { $0.id != profile.id }
        list.append(profile)
        profiles = sortedProfiles(list)
        return true
    }
}
