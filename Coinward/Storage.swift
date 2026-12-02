import CryptoKit
import Foundation
import GlassCore
import GlassStorage

/// Where profiles and the account are kept. `Store` only talks to this, so a cloud storage can be added later as
/// another implementation without touching the views or the money logic.
protocol ProfileStorage {
    /// Every readable profile, the account when there is one, the names of what could not be read, and the names of
    /// profiles (or the account) whose sealed details could not be opened and were cleared.
    func load() -> (profiles: [Profile], account: Account?, broken: [String], cleared: [String])
    func save(_ profile: Profile) throws
    func delete(_ id: UUID) throws
    func saveAccount(_ account: Account) throws
    /// True when something is stored under this id, also when it could not be read.
    func contains(_ id: UUID) -> Bool
}

/// One JSON file per profile and `account.json` in a folder, written atomically with complete file protection.
/// Payment details, email and phone are sealed with `key` inside the files, so a copied file alone does not reveal
/// them. Without a key they are stored as they are. When the key was replaced, the sealed details are cleared so
/// the budget stays usable, and the old file is kept once next to it with the extension `.sealed`. Without any key,
/// for example while the Keychain cannot be read, files with sealed details are reported and left untouched.
struct FileStorage: ProfileStorage {
    let directory: URL
    var key: SymmetricKey? = fieldKey()

    func load() -> (profiles: [Profile], account: Account?, broken: [String], cleared: [String]) {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        var profiles: [Profile] = []
        var broken: [String] = []
        var cleared: [String] = []
        for url in files where url.lastPathComponent.hasPrefix("profile-") && url.pathExtension == "json" {
            do {
                let opened = openFieldsClearing(try decodeProfile(Data(contentsOf: url)), key)
                if opened.cleared && key == nil {
                    broken.append(url.lastPathComponent)
                    continue
                }
                if opened.cleared {
                    keepCopy(url)
                    cleared.append(opened.profile.name)
                }
                profiles.append(opened.profile)
            } catch {
                broken.append(url.lastPathComponent)
            }
        }
        var account: Account?
        if let data = try? Data(contentsOf: accountFile) {
            if let decoded = try? decodeAccount(data) {
                let opened = openAccountClearing(decoded, key)
                if opened.cleared && key == nil {
                    broken.append(accountFile.lastPathComponent)
                } else {
                    if opened.cleared {
                        keepCopy(accountFile)
                        cleared.append(tr("your account"))
                    }
                    account = opened.account
                }
            } else {
                broken.append(accountFile.lastPathComponent)
            }
        }
        return (profiles, account, broken, cleared)
    }

    /// Copies a file once to the same name with the extension `.sealed`, which `load` never reads.
    private func keepCopy(_ url: URL) {
        let copy = url.deletingPathExtension().appendingPathExtension("sealed")
        if !FileManager.default.fileExists(atPath: copy.path(percentEncoded: false)) {
            try? FileManager.default.copyItem(at: url, to: copy)
        }
    }

    func save(_ profile: Profile) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encodeProfile(sealFields(profile, key)).write(to: file(profile.id), options: [.atomic, .completeFileProtection])
    }

    func delete(_ id: UUID) throws {
        if contains(id) {
            try FileManager.default.removeItem(at: file(id))
        }
    }

    /// Writes the account, but never over an account file that `load` reports as unreadable.
    func saveAccount(_ account: Account) throws {
        if accountUnreadable {
            throw StorageError(tr("Could not read \(accountFile.lastPathComponent). The file was left unchanged."))
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encodeAccount(sealAccount(account, key)).write(to: accountFile, options: [.atomic, .completeFileProtection])
    }

    func contains(_ id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: file(id).path(percentEncoded: false))
    }

    /// True when the account file exists but cannot be decoded, or holds sealed details while there is no key.
    private var accountUnreadable: Bool {
        guard let data = try? Data(contentsOf: accountFile) else { return false }
        guard let decoded = try? decodeAccount(data) else { return true }
        return key == nil && openAccountClearing(decoded, nil).cleared
    }

    private var accountFile: URL {
        directory.appending(path: "account.json")
    }

    private func file(_ id: UUID) -> URL {
        directory.appending(path: "profile-\(id.uuidString).json")
    }
}

/// The payment methods of every member with value, name and BIC changed by `change`.
private func changingMethods(_ profile: Profile, _ change: (String) throws -> String) rethrows -> Profile {
    var result = profile
    for memberIndex in result.members.indices {
        guard var methods = result.members[memberIndex].methods else { continue }
        for index in methods.indices {
            methods[index].value = try change(methods[index].value)
            methods[index].name = try methods[index].name.map(change)
            methods[index].bic = try methods[index].bic.map(change)
        }
        result.members[memberIndex].methods = methods
    }
    return result
}

/// The profile with its payment details sealed, or unchanged without a key.
func sealFields(_ profile: Profile, _ key: SymmetricKey?) throws -> Profile {
    guard let key else { return profile }
    return try changingMethods(profile) { try seal($0, key) }
}

/// The profile with its payment details opened.
func openFields(_ profile: Profile, _ key: SymmetricKey?) throws -> Profile {
    try changingMethods(profile) { try unseal($0, key) }
}

/// The profile with its payment details opened, and every sealed detail that `key` cannot open cleared.
/// `cleared` tells whether anything was cleared.
func openFieldsClearing(_ profile: Profile, _ key: SymmetricKey?) -> (profile: Profile, cleared: Bool) {
    var cleared = false
    let result = changingMethods(profile) { text in
        if let plain = try? unseal(text, key) {
            return plain
        }
        cleared = true
        return ""
    }
    return (result, cleared)
}

/// The account with email and phone opened, and what `key` cannot open cleared.
func openAccountClearing(_ account: Account, _ key: SymmetricKey?) -> (account: Account, cleared: Bool) {
    var result = account
    var cleared = false
    func open(_ text: String?) -> String? {
        guard let text else { return nil }
        if let plain = try? unseal(text, key) {
            return plain
        }
        cleared = true
        return nil
    }
    result.email = open(account.email)
    result.phone = open(account.phone)
    return (result, cleared)
}

/// The account with email and phone sealed, or unchanged without a key.
func sealAccount(_ account: Account, _ key: SymmetricKey?) throws -> Account {
    guard let key else { return account }
    var result = account
    result.email = try account.email.map { try seal($0, key) }
    result.phone = try account.phone.map { try seal($0, key) }
    return result
}

/// The account with email and phone opened.
func openAccount(_ account: Account, _ key: SymmetricKey?) throws -> Account {
    var result = account
    result.email = try account.email.map { try unseal($0, key) }
    result.phone = try account.phone.map { try unseal($0, key) }
    return result
}

/// The key that seals payment details, kept in the Keychain of the app and created on first use. Nil when the Keychain
/// is not available.
func fieldKey() -> SymmetricKey? {
    keychainKey(Keychain(service: "de.siropolov.coinward"))
}
