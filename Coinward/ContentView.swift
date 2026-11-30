import SwiftUI

struct ContentView: View {
    @Environment(Store.self) private var store

    var body: some View {
        Group {
            if let profile = store.active {
                MainTabView(profile: profile)
                    .id(profile.id)
            } else {
                WelcomeView()
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: store.error ?? "")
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
            Tab("Expense", systemImage: "plus.circle") {
                ExpenseView(profile: profile)
            }
            Tab("Profiles", systemImage: "person.2") {
                ProfilesView()
            }
            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

struct WelcomeView: View {
    @Environment(Store.self) private var store
    @State private var name = ""
    @State private var currency = defaultCurrency()

    var body: some View {
        NavigationStack {
            Form {
                ProfileFields(name: $name, currency: $currency)
                Section {
                    Button("Create Profile") {
                        _ = store.create(name: profileName(name), currency: currency)
                    }
                    .frame(maxWidth: .infinity)
                    .bold()
                }
            }
            .navigationTitle("Coinward")
        }
    }
}

/// Name and currency of a new profile as one form section.
struct ProfileFields: View {
    @Binding var name: String
    @Binding var currency: String

    var body: some View {
        Section {
            TextField("Name", text: $name, prompt: Text("Personal"))
                .textInputAutocapitalization(.words)
            Picker("Currency", selection: $currency) {
                Text(verbatim: "EUR").tag("EUR")
                Text(verbatim: "USD").tag("USD")
            }
        } header: {
            Text("Profile")
        } footer: {
            Text("A profile is one budget: for you, a household, someone else or a trip.")
        }
    }
}

/// USD in the United States, EUR everywhere else.
func defaultCurrency() -> String {
    Locale.current.region?.identifier == "US" ? "USD" : "EUR"
}

/// The trimmed profile name, "Personal" when it is empty.
func profileName(_ name: String) -> String {
    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return clean.isEmpty ? String(localized: "Personal") : clean
}
