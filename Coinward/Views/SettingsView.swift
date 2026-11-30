import SwiftUI
import UniformTypeIdentifiers

/// Profiles, appearance, language, the app lock, backups and information about the app.
struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("theme") private var theme = 0
    @AppStorage("accent") private var accent = ""
    @AppStorage("language") private var language = systemLanguage()
    @AppStorage("lock") private var lockEnabled = false
    @State private var backup: URL?
    @State private var importing = false
    @State private var incoming: [Profile]?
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
                        ProfilesView()
                    } label: {
                        LabeledContent {
                            Text(verbatim: store.active?.name ?? "")
                        } label: {
                            Label("Profiles", systemImage: "person.crop.rectangle.stack")
                        }
                    }
                } footer: {
                    Text("Create, switch and delete profiles.")
                }
                appearance
                Section {
                    Picker(selection: $language) {
                        Text(verbatim: "English").tag("en")
                        Text(verbatim: "Deutsch").tag("de")
                    } label: {
                        Label("Language", systemImage: "globe")
                    }
                } footer: {
                    Text("System dialogs switch after the next launch.")
                }
                security
                backupSection
                Section {
                    LabeledContent("Version") {
                        Text(verbatim: version)
                    }
                    if let url = URL(string: "https://github.com/SirOpolov/coinward-ios") {
                        Link(destination: url) {
                            Label("Source Code", systemImage: "chevron.left.forwardslash.chevron.right")
                        }
                    }
                } footer: {
                    Text("All data stays on this iPhone. No account, no cloud.")
                }
            }
            .navigationTitle("Settings")
            .sensoryFeedback(.selection, trigger: theme)
            .sensoryFeedback(.selection, trigger: accent)
            .sensoryFeedback(.success, trigger: changed)
            .task(id: store.profiles) {
                backup = store.profiles.isEmpty ? nil : try? writeBackup(store.profiles)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                read(result)
            }
            .confirmationDialog("Import this backup?", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }), titleVisibility: .visible, presenting: incoming) { profiles in
                Button("Import") {
                    summary = store.restore(profiles)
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

    private var appearance: some View {
        Section {
            Picker("Theme", selection: $theme) {
                Text("Auto").tag(0)
                Text("Light").tag(1)
                Text("Dark").tag(2)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 6) {
                ForEach(accentSwatches, id: \.self) { hex in
                    Button {
                        accent = hex
                    } label: {
                        Circle()
                            .fill(hex.isEmpty ? defaultAccent : themeColor(hex))
                            .frame(width: 28, height: 28)
                            .overlay {
                                if accent == hex {
                                    Image(systemName: "checkmark")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text(verbatim: swatchName(hex)))
                    .accessibilityAddTraits(accent == hex ? .isSelected : [])
                }
            }
            ColorPicker("Custom Color", selection: Binding(get: { themeColor(accent) }, set: { accent = hexString($0) }), supportsOpacity: false)
            if !accent.isEmpty {
                Button("Restore Default Color") {
                    accent = ""
                }
            }
        } header: {
            Text("Appearance")
        }
    }

    private var security: some View {
        let available = canLock()
        let name = lockName()
        return Section {
            Toggle(isOn: Binding(get: { lockEnabled }, set: { setLock($0) })) {
                Label("Lock with \(name)", systemImage: "lock")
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
                    Label("Export Backup", systemImage: "square.and.arrow.up")
                }
            }
            Button {
                importing = true
            } label: {
                Label("Import Backup", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("Backup")
        } footer: {
            Text("One file with every profile, to keep in Files or iCloud Drive. Importing adds new profiles and updates older ones. It never deletes anything.")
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
            let profiles = try decodeBackup(Data(contentsOf: url))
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
