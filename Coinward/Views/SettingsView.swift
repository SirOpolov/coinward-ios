import SwiftUI
import UniformTypeIdentifiers

/// The account, profiles, the app lock, backups, appearance, language and information about the app, in that order.
struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("theme") private var theme = 0
    @AppStorage("accent") private var accent = ""
    @AppStorage("language") private var language = systemLanguage()
    @AppStorage("lock") private var lockEnabled = false
    @State private var backup: URL?
    @State private var importing = false
    @State private var incoming: [Profile]?
    @State private var incomingAccount: Account?
    @State private var touring = false
    @State private var summary: MergeSummary?
    @State private var failed = false
    @State private var changed = 0

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        AccountView()
                    } label: {
                        AccountRow(account: store.account)
                    }
                }
                Section {
                    NavigationLink {
                        ProfilesView()
                    } label: {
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
                    Picker(selection: $theme) {
                        Text("Automatic").tag(0)
                        Text("Light").tag(1)
                        Text("Dark").tag(2)
                    } label: {
                        SettingsLabel(title: "Theme", systemImage: "circle.lefthalf.filled", color: accentShades[7].shade.color)
                    }
                    .pickerStyle(.menu)
                    NavigationLink {
                        AccentView()
                    } label: {
                        LabeledContent {
                            HStack(spacing: 6) {
                                Text(verbatim: swatchName(accent))
                                Circle()
                                    .fill(themeColor(accent))
                                    .frame(width: 14, height: 14)
                            }
                        } label: {
                            SettingsLabel(title: "Accent Color", systemImage: "paintpalette.fill", color: accentShades[4].shade.color)
                        }
                    }
                } header: {
                    Text("Appearance")
                }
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
                    Text("All data stays on this iPhone. No account on a server, no cloud.")
                }
            }
            .navigationTitle("Settings")
            .sensoryFeedback(.selection, trigger: theme)
            .sensoryFeedback(.success, trigger: changed)
            .sheet(isPresented: $touring) {
                TourView {
                    touring = false
                }
            }
            .task(id: [store.profiles.map(\.updatedAt.description).joined(), String(store.account.hashValue)]) {
                backup = store.profiles.isEmpty ? nil : try? writeBackup(store.profiles, account: store.account)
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
                    ? Text("It holds 1 profile. Profiles that are newer in the backup replace the ones on this iPhone. Nothing is deleted.")
                    : Text("It holds \(profiles.count) profiles. Profiles that are newer in the backup replace the ones on this iPhone. Nothing is deleted.")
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
            .alert("Import Failed", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This file is no Coinward backup.")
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
            if let backup {
                ShareLink(item: backup) {
                    SettingsLabel(title: "Export Backup", systemImage: "square.and.arrow.up", color: accentShades[2].shade.color)
                }
                .tint(Color.primary)
            }
            Button {
                importing = true
            } label: {
                SettingsLabel(title: "Import Backup", systemImage: "square.and.arrow.down", color: accentShades[2].shade.color)
            }
            .tint(Color.primary)
        } header: {
            Text("Data")
        } footer: {
            Text("One file with every profile and your account, to keep in Files or iCloud Drive. Importing adds new profiles and updates older ones. It never deletes anything.")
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
            let profiles = try decodeBackup(data)
            incomingAccount = decodeBackupAccount(data)
            if profiles.isEmpty {
                failed = true
            } else {
                incoming = profiles
            }
        } catch {
            failed = true
        }
    }
}

/// The accent colour on its own page: a preview, large swatches with names, a custom colour and the way back to the default.
struct AccentView: View {
    @AppStorage("accent") private var accent = ""

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Button("Button") {}
                        .buttonStyle(.borderedProminent)
                    Toggle("Switch", isOn: .constant(true))
                        .labelsHidden()
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.tint)
                    Spacer()
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            } header: {
                Text("Preview")
            } footer: {
                Text("The accent colours buttons, switches and selections. Money keeps its own colours.")
            }
            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 12)], spacing: 16) {
                    ForEach(accentSwatches, id: \.self) { hex in
                        let selected = accent == hex
                        Button {
                            accent = hex
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(themeColor(hex))
                                    .frame(width: 48, height: 48)
                                    .overlay {
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.headline.bold())
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .padding(3)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(selected ? themeColor(hex) : Color.clear, lineWidth: 2)
                                    }
                                Text(verbatim: swatchName(hex))
                                    .font(.caption)
                                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 76)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: swatchName(hex)))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 8)
            }
            Section {
                ColorPicker("Custom Color", selection: Binding(get: { themeColor(accent) }, set: { accent = hexString($0) }), supportsOpacity: false)
                if !accent.isEmpty {
                    Button("Restore Default Color") {
                        accent = ""
                    }
                }
            }
        }
        .navigationTitle("Accent Color")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: accent)
    }
}
