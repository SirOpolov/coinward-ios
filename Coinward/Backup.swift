import Foundation

/// All profiles and the account in one JSON file. `version` grows when the file format changes, new fields stay optional.
struct Backup: Codable {
    var version = 1
    var exportedAt = Date.now
    var profiles: [Profile] = []
    var account: Account?
}

/// What an import changed: profiles that were new, profiles that replaced older ones, how many stayed
/// because the iPhone already had the same or a newer version, and how many were skipped because their file
/// on the iPhone could not be read.
struct MergeSummary: Equatable {
    var added: [Profile] = []
    var updated: [Profile] = []
    var unchanged = 0
    var skipped = 0
}

/// The backup as pretty JSON with ISO 8601 dates and sorted keys.
func encodeBackup(_ backup: Backup) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    return try encoder.encode(backup)
}

/// The profiles of a backup file, or of a single profile file. Throws for anything else.
func decodeBackup(_ data: Data) throws -> [Profile] {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    do {
        return try decoder.decode(Backup.self, from: data).profiles
    } catch {
        guard let profile = try? decodeProfile(data) else { throw error }
        return [profile]
    }
}

/// Merges `incoming` profiles into `local` by id. A profile the iPhone does not have is added, a profile with a newer
/// `updatedAt` replaces the local one, and a profile that is the same age or older is left alone. When the backup
/// holds one id twice, the newest copy counts. Nothing is ever deleted.
func merge(_ local: [Profile], _ incoming: [Profile]) -> MergeSummary {
    var newest: [Profile] = []
    for profile in incoming {
        if let index = newest.firstIndex(where: { $0.id == profile.id }) {
            if profile.updatedAt > newest[index].updatedAt {
                newest[index] = profile
            }
        } else {
            newest.append(profile)
        }
    }
    var summary = MergeSummary()
    for profile in newest {
        if let existing = local.first(where: { $0.id == profile.id }) {
            if profile.updatedAt > existing.updatedAt {
                summary.updated.append(profile)
            } else {
                summary.unchanged += 1
            }
        } else {
            summary.added.append(profile)
        }
    }
    return summary
}

/// The account of a backup file, nil for backups without one, single profile files and anything else.
func decodeBackupAccount(_ data: Data) -> Account? {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return (try? decoder.decode(Backup.self, from: data))?.account
}

/// The account to keep after an import: the imported one only when the iPhone has none yet.
func mergeAccount(_ local: Account, _ incoming: Account?) -> Account {
    guard let incoming, local.isEmpty, !incoming.isEmpty else { return local }
    return incoming
}

/// Writes all profiles and the account as "Coinward Backup YYYY-MM-DD.json" into the temporary folder for sharing
/// and returns its URL. An empty account is left out.
func writeBackup(_ profiles: [Profile], account: Account = Account()) throws -> URL {
    let url = URL.temporaryDirectory.appending(path: "Coinward Backup \(isoDay(.now)).json")
    try encodeBackup(Backup(profiles: profiles, account: account.isEmpty ? nil : account)).write(to: url, options: [.atomic, .completeFileProtection])
    return url
}
