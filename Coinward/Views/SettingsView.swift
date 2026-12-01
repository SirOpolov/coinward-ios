import SwiftUI
import UniformTypeIdentifiers

/// The screens pushed inside the Settings stack. All of them are resolved by one `navigationDestination` on the
/// stack root, because value links whose destination sits on a pushed view are resolved unreliably.
enum SettingsRoute: Hashable {
    case account, profiles, profile(UUID)
}

/// The account, profiles, the app lock, backups, language and information about the app, in that order.
struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("language") private var language = systemLanguage()
    @AppStorage("lock") private var lockEnabled = false
    @State private var exporting = false
    @State private var sealed: Data?
    @State private var password = ""
    @State private var importing = false
    @State private var incoming: [Profile]?
    @State private var incomingAccount: Account?
    @State private var touring = false
    @State private var summary: MergeSummary?
    @State private var failure: String?
    @State private var changed = 0

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink(value: SettingsRoute.account) {
                        AccountRow(account: store.account)
                    }
                }
                Section {
                    NavigationLink(value: SettingsRoute.profiles) {
                        LabeledContent {
                            Text(verbatim: store.active?.name ?? "")
                        } label: {
                            SettingsLabel(title: "Profiles", systemImage: "person.2.fill", color: accentShades[1].shade.color)
                        }
                    }
                } header: {
                    Text("Profile")
                } footer: {
                    Text("Create, switch and delete profiles, members and their incomes.")
                }
                security
                backupSection
                Section {
                    Picker(selection: $language) {
                        Text(verbatim: "English").tag("en")
                        Text(verbatim: "Deutsch").tag("de")
                    } label: {
                        SettingsLabel(title: "Language", systemImage: "globe", color: accentShades[5].shade.color)
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Language")
                } footer: {
                    Text("System dialogs switch after the next launch.")
                }
                Section {
                    Button {
                        touring = true
                    } label: {
                        SettingsLabel(title: "Welcome Tour", systemImage: "sparkles", color: accentShades[3].shade.color)
                    }
                    .tint(Color.primary)
                    LabeledContent {
                        Text(verbatim: version)
                    } label: {
                        SettingsLabel(title: "Version", systemImage: "info", color: accentShades[7].shade.color)
                    }
                    if let url = URL(string: "https://github.com/SirOpolov/coinward-ios") {
                        Link(destination: url) {
                            SettingsLabel(title: "Source Code", systemImage: "chevron.left.forwardslash.chevron.right", color: accentShades[7].shade.color)
                        }
                        .tint(Color.primary)
                    }
                } header: {
                    Text("About")
                } footer: {
                    Text("Your data is stored on this iPhone.")
                }
            }
            .brandBackground()
            .navigationTitle("Settings")
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .account: AccountView()
                case .profiles: ProfilesView()
                case .profile(let id): ProfileDetailView(profileId: id)
                }
            }
            .sensoryFeedback(.success, trigger: changed)
            .sheet(isPresented: $touring) {
                TourView {
                    touring = false
                }
            }
            .sheet(isPresented: $exporting) {
                BackupExportView()
            }
            .alert("Backup Password", isPresented: Binding(get: { sealed != nil }, set: { if !$0 { sealed = nil } }), presenting: sealed) { data in
                SecureField("Password", text: $password)
                Button("Open") {
                    open(data)
                }
                Button("Cancel", role: .cancel) {
                    password = ""
                }
            } message: { _ in
                Text("Enter the password the backup was created with.")
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                read(result)
            }
            .confirmationDialog("Import this backup?", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }), titleVisibility: .visible, presenting: incoming) { profiles in
                Button("Import") {
                    summary = store.restore(profiles)
                    let account = mergeAccount(store.account, incomingAccount)
                    if account != store.account {
                        store.saveAccount(account)
                    }
                    changed += 1
                }
            } message: { profiles in
                profiles.count == 1
                    ? Text("It holds 1 profile. Profiles on both sides are merged entry by entry: newer changes win and entries deleted in the backup are deleted here too.")
                    : Text("It holds \(profiles.count) profiles. Profiles on both sides are merged entry by entry: newer changes win and entries deleted in the backup are deleted here too.")
            }
            .alert("Backup Imported", isPresented: Binding(get: { summary != nil }, set: { if !$0 { summary = nil } }), presenting: summary) { _ in
                Button("OK", role: .cancel) {}
            } message: { result in
                if result.skipped > 0 {
                    Text("\(result.added.count) added, \(result.updated.count) updated, \(result.unchanged) already up to date, \(result.skipped) skipped because their file on this iPhone could not be read.")
                } else {
                    Text("\(result.added.count) added, \(result.updated.count) updated, \(result.unchanged) already up to date.")
                }
            }
            .alert("Import Failed", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } }), presenting: failure) { _ in
                Button("OK", role: .cancel) {}
            } message: { text in
                Text(verbatim: text)
            }
        }
    }

    private var security: some View {
        let available = canLock()
        let name = lockName()
        return Section {
            Toggle(isOn: Binding(get: { lockEnabled }, set: { setLock($0) })) {
                SettingsLabel(title: "Lock with \(name)", systemImage: "lock.fill", color: accentShades[0].shade.color)
            }
            .disabled(!available && !lockEnabled)
        } header: {
            Text("Privacy")
        } footer: {
            if available || lockEnabled {
                Text("Asks for \(name) when you come back to the app. The app switcher never shows your amounts.")
            } else {
                Text("Set a passcode in the iPhone settings to lock the app.")
            }
        }
    }

    private var backupSection: some View {
        Section {
            Button {
                exporting = true
            } label: {
                SettingsLabel(title: "Export Backup", systemImage: "square.and.arrow.up", color: accentShades[2].shade.color)
            }
            .tint(Color.primary)
            .disabled(store.profiles.isEmpty)
            Button {
                importing = true
            } label: {
                SettingsLabel(title: "Import Backup", systemImage: "square.and.arrow.down", color: accentShades[2].shade.color)
            }
            .tint(Color.primary)
        } header: {
            Text("Data")
        } footer: {
            Text("One file with every profile and your account, encrypted with a password, to keep in Files or iCloud Drive. Importing adds new profiles and merges the others entry by entry, including entries deleted in the backup.")
        }
    }

    /// Turns the lock on only after Face ID, Touch ID or the passcode confirmed it works, turns it off right away.
    private func setLock(_ on: Bool) {
        guard on else {
            lockEnabled = false
            return
        }
        Task {
            if await authenticate() {
                lockEnabled = true
                changed += 1
            }
        }
    }

    /// Reads a picked file with security scoped access. A readable file without access rights, like one in the
    /// app's own folders, is read as well.
    private func read(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }
        do {
            let data = try Data(contentsOf: url)
            if isSealedBackup(data) {
                password = ""
                sealed = data
                return
            }
            accept(data)
        } catch {
            failure = tr("This file is no Coinward backup.")
        }
    }

    /// Opens the sealed backup with the typed password away from the main thread, the key takes a moment on purpose.
    private func open(_ data: Data) {
        let typed = password
        password = ""
        sealed = nil
        Task {
            let plain = await Task.detached {
                try? openBackup(data, password: typed)
            }.value
            if let plain {
                accept(plain)
            } else {
                failure = tr("Wrong password, or the file is damaged.")
            }
        }
    }

    /// Reads profiles and account of plain backup JSON and asks whether to import them.
    private func accept(_ data: Data) {
        do {
            let profiles = try decodeBackup(data)
            incomingAccount = decodeBackupAccount(data)
            if profiles.isEmpty {
                failure = tr("This file is no Coinward backup.")
            } else {
                incoming = profiles
            }
        } catch let error as StorageError {
            failure = error.message
        } catch {
            failure = tr("This file is no Coinward backup.")
        }
    }
}

/// Asks for a password twice, then encrypts every profile and the account into one backup file to share.
struct BackupExportView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var repeated = ""
    @State private var file: URL?
    @State private var working = false
    @State private var failed = false

    var body: some View {
        let errors = backupPasswordErrors(password, repeated)
        let shown = repeated.isEmpty ? errors.filter { $0 != .passwordMismatch && !password.isEmpty } : errors
        NavigationStack {
            Form {
                Section {
                    SecureField("Password", text: $password)
                        .textContentType(.newPassword)
                    SecureField("Repeat Password", text: $repeated)
                        .textContentType(.newPassword)
                } footer: {
                    if shown.isEmpty {
                        Text("Nobody can open the file without this password, not even you. Keep it somewhere safe.")
                    } else {
                        ErrorText(errors: shown)
                    }
                }
                Section {
                    if let file {
                        ShareLink(item: file) {
                            Label("Share Backup", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button {
                            create()
                        } label: {
                            if working {
                                ProgressView()
                            } else {
                                Label("Create Backup", systemImage: "lock.doc")
                            }
                        }
                        .disabled(!errors.isEmpty || working)
                    }
                }
            }
            .brandBackground()
            .navigationTitle("Export Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onChange(of: password) {
                file = nil
            }
            .onChange(of: repeated) {
                file = nil
            }
            .alert("Export Failed", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The backup could not be sealed.")
            }
        }
    }

    /// Seals the backup away from the main thread, the password key takes a moment on purpose.
    private func create() {
        working = true
        let profiles = store.profiles
        let account = store.account
        let secret = password
        Task {
            let url = await Task.detached {
                try? writeBackup(profiles, account: account, password: secret)
            }.value
            working = false
            if let url {
                file = url
            } else {
                failed = true
            }
        }
    }
}
