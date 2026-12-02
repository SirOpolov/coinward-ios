import SwiftUI
import GlassCore

/// True when the welcome tour opens by itself: on a fresh install, never for someone who already has profiles.
func shouldShowTour(seen: Bool, hasProfiles: Bool) -> Bool {
    !seen && !hasProfiles
}

/// One page of the welcome tour.
struct TourPage: Identifiable {
    let id: Int
    let systemImage: String
    let color: Color
    let title: LocalizedStringKey
    let text: LocalizedStringKey
}

/// Four pages that explain Coinward: what it is, plans, expenses and the overview, and sharing costs.
/// Skip leaves at any time, the last page ends with Get Started.
struct TourView: View {
    let onFinish: () -> Void
    @State private var page = 0

    private let pages = [
        TourPage(id: 0, systemImage: "chart.pie.fill", color: .income, title: "Welcome to Coinward", text: "Plan your money month by month."),
        TourPage(id: 1, systemImage: "list.clipboard.fill", color: .spending, title: "Plans", text: "Add your income, fixed costs like rent, and your savings, each with its own start and end. They count in every month they run."),
        TourPage(id: 2, systemImage: "creditcard.fill", color: .saving, title: "Expenses and Overview", text: "Add what you spend, or money that comes in, in the Expense tab. The ring shows each month: spending, saved, left or overspent."),
        TourPage(id: 3, systemImage: "person.2.fill", color: .carry, title: "Share Costs", text: "On a trip or in a household, split costs between members and settle up with PayPal, a bank transfer or cash."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip", action: onFinish)
                    .padding()
            }
            TabView(selection: $page) {
                ForEach(pages) { item in
                    ScrollView {
                        VStack(spacing: 24) {
                            if item.id == 0 {
                                AppLogo(size: 140)
                            } else {
                                Image(systemName: item.systemImage)
                                    .font(.system(size: 64))
                                    .foregroundStyle(item.color)
                                    .frame(width: 140, height: 140)
                                    .background(.white.opacity(0.1), in: .circle)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(item.color.opacity(0.6), lineWidth: 2)
                                    }
                                    .accessibilityHidden(true)
                            }
                            Text(item.title)
                                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader)
                            Text(item.text)
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 32)
                        .padding(.top, 40)
                        .frame(maxWidth: .infinity)
                    }
                    .tag(item.id)
                }
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button {
                if page < pages.count - 1 {
                    withAnimation {
                        page += 1
                    }
                } else {
                    onFinish()
                }
            } label: {
                Text(page < pages.count - 1 ? LocalizedStringKey("Next") : LocalizedStringKey("Get Started"))
                    .bold()
                    .foregroundStyle(Color.brandGround)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .padding(24)
        }
        .background(Color.brandGround.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: page)
    }
}
