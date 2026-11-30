import SwiftUI

/// The year at a glance: the year ring, stat tiles and a grid of the twelve months, each opening its month detail.
struct OverviewView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var selectedYear: Int
    @State private var exporting = false

    init(profile: Profile) {
        self.profile = profile
        _selectedYear = State(initialValue: yearMonth(isoMonth(.now))?.year ?? 2026)
    }

    private var currentYear: Int {
        yearMonth(isoMonth(.now))?.year ?? selectedYear
    }

    var body: some View {
        let totals = year(profile, selectedYear)
        let ring = RingTotals(totals)
        let geometry = ringGeometry(ring)
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if isReadOnly(profile) {
                        LockedBanner(profile: profile)
                    }
                    yearPicker
                    if geometry.isEmpty {
                        ContentUnavailableView("No data yet", systemImage: "chart.pie", description: Text("Add an income, a plan or an expense to see your year."))
                    } else {
                        VStack(spacing: 12) {
                            RingView(totals: ring, currency: profile.currency, title: String(selectedYear))
                            RingLegend(geometry: geometry)
                        }
                    }
                    StatGrid(totals: ring, currency: profile.currency, savedAllTime: savedTotal(profile, upTo: savedUntil))
                    if totals.carryIn > 0 {
                        AmountRow(title: "Carried in from last December", systemImage: "arrow.turn.down.right", amount: totals.carryIn, currency: profile.currency, color: .carryText)
                            .padding(.horizontal, 4)
                    }
                    if totals.overspendIn > 0 {
                        AmountRow(title: "Overspend carried in from last December", systemImage: "exclamationmark.triangle", amount: totals.overspendIn, currency: profile.currency, color: .overspendText)
                            .padding(.horizontal, 4)
                    }
                    MonthGrid(totals: totals, currency: profile.currency)
                }
                .padding()
            }
            .navigationTitle(profile.name)
            .navigationDestination(for: String.self) { value in
                MonthView(profileId: profile.id, value: value)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Export Year", systemImage: "square.and.arrow.up") {
                        exporting = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    profileMenu
                }
            }
            .sheet(isPresented: $exporting) {
                ExportSheet(name: "\(profile.name) \(selectedYear)", report: YearReport(profile: profile, value: selectedYear))
            }
            .sensoryFeedback(.selection, trigger: selectedYear)
        }
    }

    /// All time savings run to December of the shown year when it is this year or later, otherwise to this month.
    private var savedUntil: String {
        selectedYear >= currentYear ? ym(year: selectedYear, month: 12) : isoMonth(.now)
    }

    private var profileMenu: some View {
        Menu {
            Picker("Profile", selection: Binding(get: { profile.id }, set: { store.activeId = $0 })) {
                ForEach(store.profiles) { item in
                    Text(verbatim: item.name).tag(item.id)
                }
            }
        } label: {
            Label("Switch Profile", systemImage: "person.crop.circle")
        }
    }

    private var yearPicker: some View {
        HStack(spacing: 16) {
            Button("Previous Year", systemImage: "chevron.left") {
                selectedYear -= 1
            }
            .labelStyle(.iconOnly)
            Text(verbatim: String(selectedYear))
                .font(.title2.bold())
                .monospacedDigit()
                .accessibilityAddTraits(.isHeader)
            Button("Next Year", systemImage: "chevron.right") {
                selectedYear += 1
            }
            .labelStyle(.iconOnly)
            if selectedYear != currentYear {
                Button("This Year") {
                    selectedYear = currentYear
                }
                .font(.subheadline)
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }
}

/// Income, spent, saved and left as tiles, with all time savings when they are given and fixed costs when there are any.
struct StatGrid: View {
    let totals: RingTotals
    let currency: String
    var savedAllTime: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
        let over = totals.left < 0
        VStack(spacing: 12) {
            LazyVGrid(columns: columns, spacing: 12) {
                StatTile(title: "Income", systemImage: "arrow.down.circle", amount: totals.income, currency: currency, color: .income, textColor: .incomeText)
                StatTile(title: "Spent", systemImage: "cart", amount: totals.spent, currency: currency, color: .spending, textColor: .spendingText)
                StatTile(title: "Saved", systemImage: "banknote", amount: totals.saved, currency: currency, color: .saving, textColor: .savingText)
                if let savedAllTime {
                    StatTile(title: "Saved all time", systemImage: "building.columns", amount: savedAllTime, currency: currency, color: .saving, textColor: .savingText)
                }
            }
            if over {
                StatTile(title: "Overspent", systemImage: "exclamationmark.triangle", amount: totals.overspent, currency: currency, color: .overspend, textColor: .overspendText)
            } else {
                StatTile(title: "Left", systemImage: "equal.circle", amount: totals.left, currency: currency, color: .leftOver, textColor: .primary)
            }
            if totals.fixed > 0 {
                AmountRow(title: "Fixed costs", systemImage: kindIcon(.spending), amount: totals.fixed, currency: currency, color: kindColor(.spending))
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// One number in a card with a tinted background.
struct StatTile: View {
    let title: LocalizedStringKey
    let systemImage: String
    let amount: Int
    let currency: String
    let color: Color
    let textColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(verbatim: formatCents(amount, currency: currency))
                .font(.title3.bold())
                .foregroundStyle(textColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(color.opacity(0.12), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

/// A label and an amount in one line.
struct AmountRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let amount: Int
    let currency: String
    let color: Color

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(color)
            Spacer()
            Text(verbatim: formatCents(amount, currency: currency))
                .monospacedDigit()
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// The twelve months of a year as small rings. Overspent months get a red marker, months with money carried in a blue one.
struct MonthGrid: View {
    let totals: YearTotals
    let currency: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 2 : 3)
        let current = isoMonth(.now)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(totals.months, id: \.month) { item in
                NavigationLink(value: item.month) {
                    MonthCell(totals: item, currency: currency, isCurrent: item.month == current)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One month of the grid: name, state marker, small ring and what is left.
struct MonthCell: View {
    let totals: MonthTotals
    let currency: String
    let isCurrent: Bool
    @ScaledMetric(relativeTo: .caption) private var ringSize: CGFloat = 44

    var body: some View {
        let state = monthState(totals)
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(verbatim: shortMonthName(yearMonth(totals.month)?.month ?? 1))
                    .font(.subheadline.bold())
                if let marker = markerColor(state) {
                    Circle()
                        .fill(marker)
                        .frame(width: 7, height: 7)
                }
            }
            RingArcs(geometry: ringGeometry(RingTotals(totals)), lineWidth: ringSize * 0.16)
                .frame(width: ringSize, height: ringSize)
            Text(verbatim: state == .empty ? " " : formatCents(totals.left, currency: currency))
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(totals.left < 0 ? Color.overspendText : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 16))
        .overlay {
            if isCurrent {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(.tint, lineWidth: 2)
            }
        }
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: monthName(totals.month)))
        .accessibilityValue(Text(verbatim: accessibilityText(state)))
        .accessibilityHint(Text("Opens the month"))
    }

    private func markerColor(_ state: MonthState) -> Color? {
        switch state {
        case .overspent: Color.overspend
        case .carried: Color.carry
        case .covered, .empty: nil
        }
    }

    private func accessibilityText(_ state: MonthState) -> String {
        let amount = formatCents(totals.left, currency: currency)
        switch state {
        case .empty: return tr("No data")
        case .overspent: return tr("Overspent, left \(amount)")
        case .carried: return tr("Money carried in, left \(amount)")
        case .covered: return tr("left \(amount)")
        }
    }
}
