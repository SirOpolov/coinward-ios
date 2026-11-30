import SwiftUI

struct SettingsView: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            Form {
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
        }
    }
}
