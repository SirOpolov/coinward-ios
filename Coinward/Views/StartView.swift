import SwiftUI
import GlassUI

/// The screens the start menu opens, in the order of its buttons.
enum StartRoute: String, CaseIterable, Hashable {
    case overview, plans, expenses, split, spaces, users, settings

    var title: LocalizedStringKey {
        switch self {
        case .overview: "Overview"
        case .plans: "Plans"
        case .expenses: "Expenses"
        case .split: "Split"
        case .spaces: "Spaces"
        case .users: "Users"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "chart.pie.fill"
        case .plans: "list.clipboard.fill"
        case .expenses: "creditcard.fill"
        case .split: "divide.circle.fill"
        case .spaces: "square.stack.3d.up.fill"
        case .users: "person.2.fill"
        case .settings: "gearshape.fill"
        }
    }
}

/// The start menu of the active space: the ring of the current month and a button for every screen. Every screen is
/// pushed onto this one navigation stack, which also resolves the pushes inside the screens, so each has a Back button.
/// The open screen survives a language switch, which rebuilds every view.
struct StartView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @SceneStorage("screen") private var screen = ""
    @State private var path = NavigationPath()

    var body: some View {
        let now = isoMonth(.now)
        let totals = RingTotals(month(overviewProfile(profile, store.profiles), now))
        NavigationStack(path: $path) {
            List {
                Section {
                    VStack(spacing: 14) {
                        RingView(totals: totals, currency: profile.currency, title: monthName(now))
                        RingLegend(geometry: ringGeometry(totals))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } header: {
                    Text(verbatim: monthName(now))
                }
                .listRowBackground(Color.surface)
                Section {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(StartRoute.allCases, id: \.self) { route in
                            Button {
                                open(route)
                            } label: {
                                MenuTile(route.title, systemImage: route.systemImage)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("start-\(route.rawValue)")
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            .listSectionSpacing(16)
            .glassBackground()
            .navigationTitle(profile.name)
            .navigationDestination(for: StartRoute.self) { route in
                switch route {
                case .overview: OverviewView(profileId: profile.id)
                case .plans: PlansView(profile: profile)
                case .expenses: ExpenseView(profile: profile)
                case .split: CostsView(profile: profile)
                case .spaces: ProfilesView()
                case .users: UsersView(profile: profile)
                case .settings: SettingsView()
                }
            }
            .navigationDestination(for: String.self) { value in
                MonthView(profileId: profile.id, value: value)
            }
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .account: AccountView()
                case .profile(let id): ProfileDetailView(profileId: id)
                }
            }
        }
        .onAppear {
            if path.isEmpty, let route = StartRoute(rawValue: screen) {
                path.append(route)
            }
        }
        .onChange(of: path.count) { _, count in
            if count == 0 {
                screen = ""
            }
        }
    }

    private func open(_ route: StartRoute) {
        screen = route.rawValue
        path.append(route)
    }
}
