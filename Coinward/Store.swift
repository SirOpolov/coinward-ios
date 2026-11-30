import Foundation
import Observation

/// The profile as JSON with ISO 8601 dates and sorted keys.
func encodeProfile(_ profile: Profile) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(profile)
}

/// A profile from JSON written by `encodeProfile` of this or any older app version.
func decodeProfile(_ data: Data) throws -> Profile {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode(Profile.self, from: data)
}

/// Profiles sorted by name, ignoring case.
func sortedProfiles(_ profiles: [Profile]) -> [Profile] {
    profiles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}

/// App state. One JSON file per profile in Application Support, the active profile in `UserDefaults`.
/// Only `load()`, `save(_:)` and `delete(_:)` touch the disk.
@MainActor
@Observable
final class Store {
    var profiles: [Profile] = []
    var error: String?
    var activeId: UUID? {
        didSet {
            defaults.set(activeId?.uuidString, forKey: "activeProfile")
        }
    }

    private let directory: URL
    private let defaults: UserDefaults

    /// Tests pass their own directory and defaults, the app uses Application Support and the standard defaults.
    init(directory: URL = .applicationSupportDirectory, defaults: UserDefaults = .standard) {
        self.directory = directory
        self.defaults = defaults
        activeId = defaults.string(forKey: "activeProfile").flatMap { UUID(uuidString: $0) }
        load()
    }

    /// The selected profile, or the first one when none is selected.
    var active: Profile? {
        profiles.first { $0.id == activeId } ?? profiles.first
    }

    /// The profile with this id.
    func profile(_ id: UUID) -> Profile? {
        profiles.first { $0.id == id }
    }

    /// Reads every `profile-<id>.json`. A file that cannot be read or decoded is skipped, left on disk unchanged
    /// and reported in `error`, so it is never overwritten: saving only writes the profiles that loaded.
    func load() {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        var loaded: [Profile] = []
        var broken: [String] = []
        for url in files where url.lastPathComponent.hasPrefix("profile-") && url.pathExtension == "json" {
            do {
                let profile = try decodeProfile(Data(contentsOf: url))
                loaded.append(profile)
            } catch {
                broken.append(url.lastPathComponent)
            }
        }
        profiles = sortedProfiles(loaded)
        if !broken.isEmpty {
            error = tr("Could not read \(broken.joined(separator: ", ")). The file was left unchanged.")
        }
    }

    /// Writes the profile atomically with a fresh `updatedAt` and puts it into `profiles`. False when writing failed.
    @discardableResult
    func save(_ profile: Profile) -> Bool {
        var saved = profile
        saved.updatedAt = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down))
        return write(saved)
    }

    /// Changes the stored profile with this id and saves it. True when it was saved. Does nothing and returns false
    /// for an unknown id, and for a profile that is locked because it expired, which also sets `error`:
    /// only `unlock(_:until:)` changes those.
    @discardableResult
    func update(_ id: UUID, _ change: (inout Profile) -> Void) -> Bool {
        guard var copy = profile(id) else { return false }
        guard !isLocked(copy, today: isoDay(.now)) else {
            error = tr("This profile ended on \(longDayName(copy.expires ?? "")). Unlock it to make changes.")
            return false
        }
        change(&copy)
        return save(copy)
    }

    /// Sets a new expiry day of a profile, nil keeps it open for good. Works on locked profiles too.
    func unlock(_ id: UUID, until day: String?) {
        guard var copy = profile(id) else { return }
        copy.expires = day
        save(copy)
    }

    /// Merges profiles from a backup: new ones are added, newer ones replace the stored ones, everything else stays.
    /// Imported profiles keep their `updatedAt`. A profile whose file is on disk but could not be read is skipped,
    /// so its file is never overwritten.
    @discardableResult
    func restore(_ incoming: [Profile]) -> MergeSummary {
        var summary = merge(profiles, incoming)
        let broken = summary.added.filter { FileManager.default.fileExists(atPath: file($0.id).path(percentEncoded: false)) }
        summary.added.removeAll { item in broken.contains { $0.id == item.id } }
        summary.skipped = broken.count
        for profile in summary.added + summary.updated {
            write(profile)
        }
        return summary
    }

    /// Removes the profile file and selects another profile when it was the active one.
    func delete(_ id: UUID) {
        let url = file(id)
        if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                self.error = error.localizedDescription
                return
            }
        }
        profiles.removeAll { $0.id == id }
        if activeId == id {
            activeId = profiles.first?.id
        }
    }

    /// Creates, saves and selects a profile with one member marked as "You".
    @discardableResult
    func create(name: String, currency: String) -> Profile {
        let member = Member(name: tr("You"), color: nextColor([]), isYou: true)
        let profile = Profile(name: name, currency: currency, members: [member])
        save(profile)
        activeId = profile.id
        return self.profile(profile.id) ?? profile
    }

    @discardableResult
    private func write(_ profile: Profile) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encodeProfile(profile).write(to: file(profile.id), options: [.atomic, .completeFileProtection])
        } catch {
            self.error = error.localizedDescription
            return false
        }
        var list = profiles.filter { $0.id != profile.id }
        list.append(profile)
        profiles = sortedProfiles(list)
        return true
    }

    private func file(_ id: UUID) -> URL {
        directory.appending(path: "profile-\(id.uuidString).json")
    }
}
