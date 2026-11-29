import SwiftUI
import SwiftData

struct ContentView: View {
    @AppStorage("activeProfileId") private var activeProfileId: String = ""
    @Query private var profiles: [Profile]

    var activeProfile: Profile? {
        profiles.first { $0.id.uuidString == activeProfileId } ?? profiles.first
    }

    var body: some View {
        if let profile = activeProfile {
            MainTabView(profile: profile)
                .id(profile.id)
                .onAppear { activeProfileId = profile.id.uuidString }
        } else {
            WelcomeView()
        }
    }
}

struct MainTabView: View {
    let profile: Profile

    var body: some View {
        TabView {
            Tab("Overview", systemImage: "chart.pie") {
                OverviewView(profile: profile)
            }
            Tab("Plans", systemImage: "list.clipboard") {
                PlansView(profile: profile)
            }
            Tab("Expense", systemImage: "plus.circle.fill") {
                ExpenseView(profile: profile)
            }
            Tab("Profiles", systemImage: "person.2") {
                ProfilesView()
            }
            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}

struct WelcomeView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("activeProfileId") private var activeProfileId: String = ""
    @State private var name = ""
    @State private var currency = "EUR"

    var body: some View {
        NavigationStack {
            Form {
                Section("Your Profile") {
                    TextField("Profile name", text: $name)
                    Picker("Currency", selection: $currency) {
                        Text("EUR").tag("EUR")
                        Text("USD").tag("USD")
                    }
                }
                Section {
                    Button("Create Profile") {
                        let profile = Profile(name: name.isEmpty ? "Personal" : name, currency: currency)
                        let member = Member(name: "You", color: "blue")
                        profile.members.append(member)
                        context.insert(profile)
                        activeProfileId = profile.id.uuidString
                    }
                }
            }
            .navigationTitle("Coinward")
        }
    }
}
