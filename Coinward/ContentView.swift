import SwiftUI

struct ContentView: View {
    @Environment(Store.self) private var store
    @AppStorage("tourSeen") private var tourSeen = false

    var body: some View {
        Group {
            if let profile = store.active {
                MainTabView(profile: profile)
                    .id(profile.id)
            } else if shouldShowTour(seen: tourSeen, hasProfiles: false) {
                TourView {
                    tourSeen = true
                }
            } else {
                WelcomeView()
            }
        }
        .onAppear {
            if !store.profiles.isEmpty {
                tourSeen = true
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: store.error ?? "")
        }
    }
}

/// The tabs of the active profile. The selected tab survives a language switch, which rebuilds every view.
struct MainTabView: View {
    let profile: Profile
    @SceneStorage("tab") private var tab = "overview"

    var body: some View {
        TabView(selection: $tab) {
            Tab("Overview", systemImage: "chart.pie", value: "overview") {
                OverviewView(profile: profile)
            }
            Tab("Plans", systemImage: "list.clipboard", value: "plans") {
                PlansView(profile: profile)
            }
            Tab("Expense", systemImage: "creditcard", value: "expense") {
                ExpenseView(profile: profile)
            }
            Tab("Costs", systemImage: "person.2", value: "costs") {
                CostsView(profile: profile)
            }
            Tab("Settings", systemImage: "gearshape", value: "settings") {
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
        ScrollView {
            VStack(spacing: 32) {
                RingArcs(geometry: ringGeometry(RingTotals(income: 2600, carryIn: 900, spent: 1500, saved: 400)), lineWidth: 26)
                    .frame(width: 190, height: 190)
                    .overlay {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(Color.income)
                            .accessibilityHidden(true)
                    }
                VStack(spacing: 10) {
                    Text(verbatim: "Coinward")
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .accessibilityAddTraits(.isHeader)
                    Text("Plan the month, track what you spend, keep what is left.")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Name", text: $name, prompt: Text("Personal"))
                        .textInputAutocapitalization(.words)
                        .padding(14)
                        .background(.white.opacity(0.12), in: .rect(cornerRadius: 14))
                    Picker("Currency", selection: $currency) {
                        Text(verbatim: "EUR").tag("EUR")
                        Text(verbatim: "USD").tag("USD")
                    }
                    .pickerStyle(.segmented)
                    Text("A profile is one budget: for you, a household, someone else or a trip.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Button {
                    _ = store.create(name: profileName(name), currency: currency)
                } label: {
                    Text("Create Profile")
                        .bold()
                        .foregroundStyle(Shade(light: brandStops[1], dark: brandStops[1]).color)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
            }
            .padding(24)
            .padding(.top, 32)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(BrandBackground().ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .keyboardDismiss()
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
    return clean.isEmpty ? tr("Personal") : clean
}
