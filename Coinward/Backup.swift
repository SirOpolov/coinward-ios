import CommonCrypto
import CryptoKit
import Foundation
import GlassCore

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

/// The profiles of a backup file, or of a single profile file. Details of a single profile file that are sealed
/// with the key of another iPhone are cleared. Throws for anything else, with the newer version message when the
/// file comes from a newer app.
func decodeBackup(_ data: Data) throws -> [Profile] {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    do {
        return try decoder.decode(Backup.self, from: data).profiles.map(migrate)
    } catch let error as StorageError {
        throw error
    } catch {
        let single: Profile
        do {
            single = try decodeProfile(data)
        } catch let newer as StorageError {
            throw newer
        } catch {
            throw error
        }
        return [openFieldsClearing(single, fieldKey()).profile]
    }
}

/// Merges `incoming` profiles into `local` by id. A profile the iPhone does not have is added, a profile on both sides
/// is merged record by record with `mergeProfile` and counts as updated when that changed anything. When the backup
/// holds one id twice, the newest copy counts. Only records deleted after their last change go away.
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
            let merged = mergeProfile(existing, profile)
            if merged != existing {
                summary.updated.append(merged)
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
/// and returns its URL. With a password the file is sealed with `sealBackup`. An empty account is left out.
func writeBackup(_ profiles: [Profile], account: Account = Account(), password: String? = nil) throws -> URL {
    let url = URL.temporaryDirectory.appending(path: "Coinward Backup \(isoDay(.now)).json")
    var data = try encodeBackup(Backup(profiles: profiles, account: account.isEmpty ? nil : account))
    if let password {
        data = try sealBackup(data, password: password)
    }
    try data.write(to: url, options: [.atomic, .completeFileProtection])
    return url
}

/// A backup sealed with a password: AES-GCM with a key derived from the password by PBKDF2-SHA256 with `rounds`
/// rounds and a random `salt`. Without the password the file reveals nothing but its own format.
struct SealedBackup: Codable {
    var format = "coinward-sealed-backup"
    var version = 1
    var salt: Data
    var rounds: Int
    var box: Data
}

/// The shortest password a sealed backup accepts.
let minimumPasswordLength = 8

/// The 256 bit key of a password and salt after PBKDF2-SHA256.
func passwordKey(_ password: String, salt: Data, rounds: Int) -> SymmetricKey {
    let secret = Array(password.utf8)
    var derived = [UInt8](repeating: 0, count: 32)
    _ = salt.withUnsafeBytes { saltBytes in
        CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), secret.map { Int8(bitPattern: $0) }, secret.count,
                             saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                             CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(rounds), &derived, derived.count)
    }
    return SymmetricKey(data: derived)
}

/// Backup JSON sealed with a password as `SealedBackup` JSON.
func sealBackup(_ data: Data, password: String, rounds: Int = 600_000) throws -> Data {
    let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
    guard let box = try AES.GCM.seal(data, using: passwordKey(password, salt: salt, rounds: rounds)).combined else {
        throw StorageError(message: tr("The backup could not be sealed."))
    }
    return try JSONEncoder().encode(SealedBackup(salt: salt, rounds: rounds, box: box))
}

/// True when the file is a sealed backup that needs a password.
func isSealedBackup(_ data: Data) -> Bool {
    (try? JSONDecoder().decode(SealedBackup.self, from: data))?.format == "coinward-sealed-backup"
}

/// The backup JSON inside a sealed backup. Throws for a wrong password or a damaged file.
func openBackup(_ data: Data, password: String) throws -> Data {
    let sealed = try JSONDecoder().decode(SealedBackup.self, from: data)
    guard (1...5_000_000).contains(sealed.rounds) else {
        throw StorageError(message: tr("Wrong password, or the file is damaged."))
    }
    do {
        return try AES.GCM.open(AES.GCM.SealedBox(combined: sealed.box), using: passwordKey(password, salt: sealed.salt, rounds: sealed.rounds))
    } catch {
        throw StorageError(message: tr("Wrong password, or the file is damaged."))
    }
}
