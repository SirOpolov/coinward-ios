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
            error = String(localized: "Could not read \(broken.joined(separator: ", ")). The file was left unchanged.")
        }
    }

    /// Writes the profile atomically with a fresh `updatedAt` and puts it into `profiles`.
    func save(_ profile: Profile) {
        var saved = profile
        saved.updatedAt = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down))
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encodeProfile(saved).write(to: file(saved.id), options: [.atomic, .completeFileProtection])
        } catch {
            self.error = error.localizedDescription
            return
        }
        var list = profiles.filter { $0.id != saved.id }
        list.append(saved)
        profiles = sortedProfiles(list)
    }

    /// Changes the stored profile with this id and saves it. Does nothing for an unknown id.
    func update(_ id: UUID, _ change: (inout Profile) -> Void) {
        guard var copy = profile(id) else { return }
        change(&copy)
        save(copy)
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
        let member = Member(name: String(localized: "You"), color: nextColor([]), isYou: true)
        let profile = Profile(name: name, currency: currency, members: [member])
        save(profile)
        activeId = profile.id
        return self.profile(profile.id) ?? profile
    }

    private func file(_ id: UUID) -> URL {
        directory.appending(path: "profile-\(id.uuidString).json")
    }
}
