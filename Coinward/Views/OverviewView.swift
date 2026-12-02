import SwiftUI
import GlassUI
import GlassExport

/// The money of one month or one year: a single ring, four tiles, the details that apply and the twelve months.
/// Opens on the current month. Tapping a month selects it in place. Scope and month survive leaving the screen.
struct OverviewView: View {
    let profileId: UUID
    @Environment(Store.self) private var store

    private var profile: Profile {
        store.profile(profileId) ?? Profile()
    }
    @SceneStorage("overviewScope") private var scope = "month"
    @SceneStorage("overviewMonth") private var storedMonth = ""
    @State private var exporting = false
    @State private var editingCarry: String?

    private var selected: String {
        overviewMonth(storedMonth, today: isoMonth(.now))
    }

    private var selectedYear: Int {
        yearMonth(selected)?.year ?? 2026
    }

    private var isYear: Bool {
        scope == "year"
    }

    var body: some View {
        let shown = overviewProfile(profile, store.profiles)
        let yearTotals = year(shown, selectedYear)
        let monthTotals = yearTotals.months.first { $0.month == selected } ?? month(shown, selected)
        let months = isYear ? (1...12).map { ym(year: selectedYear, month: $0) } : [selected]
        let others = profile.isPersonal == true ? countedSpaces(profile, store.profiles).filter { shareTotal($0, months: months) != 0 } : []
        let ring = isYear ? RingTotals(yearTotals) : RingTotals(monthTotals)
        let breakdown = shown.members.count > 1 ? memberBreakdown(shown, months: months) : []
        let geometry = ringGeometry(ring)
        List {
            if isReadOnly(profile) {
                Section {
                    LockedBanner(profile: profile)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if let limit = profile.limit, profile.expires != nil {
                Section {
                    LimitView(spent: periodSpent(profile), limit: limit, currency: profile.currency)
                }
            }
            Section {
                VStack(spacing: 14) {
                    Picker("Scope", selection: $scope.animation()) {
                        Text("Month").tag("month")
                        Text("Year").tag("year")
                    }
                    .pickerStyle(.segmented)
                    periodStepper
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            Section {
                VStack(spacing: 14) {
                    RingView(totals: ring, currency: profile.currency, title: isYear ? String(selectedYear) : monthName(selected))
                    RingLegend(geometry: geometry)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } footer: {
                if geometry.isEmpty {
                    Text("Add an income, a plan or an expense to fill the ring.")
                }
            }
            .listRowBackground(Color.surface)
            Section {
                StatGrid(totals: ring, currency: profile.currency)
                    .padding(8)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            if !breakdown.isEmpty {
                Section {
                    ForEach(breakdown, id: \.memberId) { line in
                        MemberTotalsRow(line: line, member: shown.members.first { $0.id == line.memberId }, currency: profile.currency)
                    }
                } header: {
                    Text("By user")
                } footer: {
                    Text("Where the money in the ring comes from and goes to. Users switched off in Users are left out.")
                }
            }
            Section {
                if isYear {
                    AmountRow(title: "Saved all time", systemImage: "building.columns", amount: savedTotal(shown, upTo: savedUntil), currency: profile.currency, color: .savingText)
                    if yearTotals.carryIn > 0 {
                        AmountRow(title: "Carried in from last December", systemImage: "arrow.turn.down.right", amount: yearTotals.carryIn, currency: profile.currency, color: .carryText)
                    }
                    if yearTotals.overspendIn > 0 {
                        AmountRow(title: "Overspend carried in from last December", systemImage: "exclamationmark.triangle", amount: yearTotals.overspendIn, currency: profile.currency, color: .overspendText)
                    }
                } else {
                    NavigationLink(value: selected) {
                        Label(tr("Payments of \(monthName(selected))"), systemImage: "list.bullet.rectangle")
                    }
                    .accessibilityIdentifier("Payments of the month")
                }
            }
            if !isYear && !isFuture(selected, now: isoMonth(.now)) {
                let hasOverride = profile.carryOverrides?[selected] != nil
                Section {
                    Button {
                        editingCarry = selected
                    } label: {
                        if monthTotals.carryIn > 0 {
                            AmountRow(title: "Left over from last month", systemImage: "arrow.turn.down.right", amount: monthTotals.carryIn, currency: profile.currency, color: .carryText)
                        } else if monthTotals.overspendIn > 0 {
                            AmountRow(title: "Overspent last month", systemImage: "exclamationmark.triangle", amount: monthTotals.overspendIn, currency: profile.currency, color: .overspendText)
                        } else {
                            AmountRow(title: "Carry", systemImage: "arrow.turn.down.right", amount: 0, currency: profile.currency, color: .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isReadOnly(profile))
                } footer: {
                    if hasOverride {
                        Text("Set by you. Tap to change.")
                    } else if monthTotals.carryIn > 0 {
                        Text("Money not spent until the end of last month, all months before added up. It moves into this month and is part of Left.")
                    } else if monthTotals.overspendIn > 0 {
                        Text("Last month spent more than there was. It is taken from this month and lowers Left.")
                    } else {
                        Text("What is left from earlier months. Tap to set it.")
                    }
                }
            }
            if !others.isEmpty {
                Section {
                    ForEach(others) { space in
                        let total = shareTotal(space, months: months)
                        LabeledContent {
                            Text(verbatim: signedCents(total, currency: profile.currency))
                                .foregroundStyle(total < 0 ? Color.spendingText : Color.incomeText)
                                .monospacedDigit()
                        } label: {
                            Label {
                                Text(verbatim: space.name)
                            } icon: {
                                Image(systemName: "person.2")
                            }
                        }
                    }
                } header: {
                    Text("Other spaces")
                } footer: {
                    Text("Your share of costs and what you paid there. It counts in the ring and the tiles.")
                }
            }
            Section {
                Button {
                    exporting = true
                } label: {
                    Text("Export Statistics")
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .bold()
                }
                .buttonStyle(.borderedProminent)
                .tint(.brandGround)
            } footer: {
                Text(isYear ? LocalizedStringKey("The whole year as PDF or PNG.") : LocalizedStringKey("This month as PDF or PNG."))
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            Section {
                MonthGrid(totals: yearTotals, currency: profile.currency, selected: isYear ? nil : selected) { value in
                    withAnimation {
                        storedMonth = value
                        scope = "month"
                    }
                }
                .padding(8)
            } header: {
                Text(verbatim: String(selectedYear))
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .listSectionSpacing(16)
        .glassBackground()
        .navigationTitle("Overview")
        .sheet(isPresented: Binding(get: { editingCarry != nil }, set: { if !$0 { editingCarry = nil } })) {
            if let month = editingCarry {
                CarrySheet(override: profile.carryOverrides?[month], currency: profile.currency) { value in
                    store.update(profile.id) { copy in
                        if let value {
                            var overrides = copy.carryOverrides ?? [:]
                            overrides[month] = value
                            copy.carryOverrides = overrides
                        } else {
                            copy.carryOverrides?.removeValue(forKey: month)
                            if copy.carryOverrides?.isEmpty == true {
                                copy.carryOverrides = nil
                            }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $exporting) {
            if isYear {
                ExportSheet(name: "\(profile.name) \(selectedYear)", report: YearReport(profile: profile, value: selectedYear))
            } else {
                ExportSheet(name: "\(profile.name) \(selected)", report: MonthReport(profile: profile, value: selected))
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
        .sensoryFeedback(.selection, trigger: scope)
    }

    /// All time savings run to December of the shown year when it is this year or later, otherwise to this month.
    private var savedUntil: String {
        let now = isoMonth(.now)
        return selectedYear >= (yearMonth(now)?.year ?? selectedYear) ? ym(year: selectedYear, month: 12) : now
    }

    private var periodStepper: some View {
        let current = isYear ? selectedYear == yearMonth(isoMonth(.now))?.year : selected == isoMonth(.now)
        return HStack {
            Button(isYear ? LocalizedStringKey("Previous Year") : LocalizedStringKey("Previous Month"), systemImage: "chevron.left") {
                move(-1)
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
            Spacer()
            VStack(spacing: 2) {
                Text(verbatim: isYear ? String(selectedYear) : monthName(selected))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
                if !current {
                    Button(tr("Go to \(isYear ? String(yearMonth(isoMonth(.now))?.year ?? selectedYear) : monthName(isoMonth(.now)))")) {
                        withAnimation {
                            storedMonth = isoMonth(.now)
                        }
                    }
                    .font(.footnote)
                }
            }
            Spacer()
            Button(isYear ? LocalizedStringKey("Next Year") : LocalizedStringKey("Next Month"), systemImage: "chevron.right") {
                move(1)
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
        }
        .font(.title3)
        .buttonStyle(.borderless)
    }

    private func move(_ step: Int) {
        withAnimation {
            storedMonth = addMonths(selected, isYear ? step * 12 : step)
        }
    }
}

/// Always six tiles in two columns, the parts of the ring above: income, carried in (or overspend carried in), fixed
/// costs, expenses, saved, and left or overspent. One column at accessibility sizes.
struct StatGrid: View {
    let totals: RingTotals
    let currency: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(title: "Income", systemImage: "arrow.down.circle.fill", amount: totals.income, currency: currency, color: .income, textColor: .incomeText)
            if totals.overspendIn > 0 {
                StatTile(title: "Overspend carried in", systemImage: "exclamationmark.triangle", amount: totals.overspendIn, currency: currency, color: .carriedOverspend, textColor: .overspendText)
            } else {
                StatTile(title: "Carried in", systemImage: "arrow.turn.down.right", amount: totals.carryIn, currency: currency, color: .leftOver, textColor: .carryText)
            }
            StatTile(title: "Fixed costs", systemImage: "house.fill", amount: totals.fixed, currency: currency, color: .fixedCost, textColor: .fixedCostText)
            StatTile(title: "Expenses", systemImage: "cart.fill", amount: totals.spent, currency: currency, color: .spending, textColor: .spendingText)
            StatTile(title: "Saved", systemImage: "banknote.fill", amount: totals.saved, currency: currency, color: .saving, textColor: .savingText)
            if totals.left < 0 {
                StatTile(title: "Overspent", systemImage: "exclamationmark.triangle.fill", amount: totals.overspent, currency: currency, color: .overspend, textColor: .overspendText)
            } else {
                StatTile(title: "Left", systemImage: "equal.circle.fill", amount: totals.left, currency: currency, color: .income, textColor: .primary)
            }
        }
    }
}

/// One number on a flat card with its symbol in a coloured bubble and a thin border in its colour.
struct StatTile: View {
    let title: LocalizedStringKey
    let systemImage: String
    let amount: Int
    let currency: String
    let color: Color
    let textColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.subheadline.bold())
                    .foregroundStyle(color)
                    .frame(width: 30, height: 30)
                    .background(color.opacity(0.18), in: .circle)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: formatCents(amount, currency: currency))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(textColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(color.opacity(0.25), lineWidth: 1)
                }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A label and an amount in one list row. `signed` shows a plus for positive amounts.
struct AmountRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let amount: Int
    let currency: String
    let color: Color
    var signed = false

    var body: some View {
        LabeledContent {
            Text(verbatim: signed ? signedCents(amount, currency: currency) : formatCents(amount, currency: currency))
                .foregroundStyle(color)
                .monospacedDigit()
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(color)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The twelve months of a year as small rings, each month on its own without carry. Tapping one selects it.
/// The selected month gets the accent and a bold name, the current month a dot under its name, overspent months a red warning symbol.
/// Months after the current one are dimmed with an empty ring.
struct MonthGrid: View {
    let totals: YearTotals
    let currency: String
    let selected: String?
    let onSelect: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
        let current = isoMonth(.now)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(totals.months, id: \.month) { item in
                Button {
                    onSelect(item.month)
                } label: {
                    MonthCell(totals: item, currency: currency, isCurrent: item.month == current, isSelected: item.month == selected, isFuture: isFuture(item.month, now: current))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One month of the grid on its own: name, small ring and what the month left.
struct MonthCell: View {
    let totals: MonthTotals
    let currency: String
    let isCurrent: Bool
    let isSelected: Bool
    var isFuture = false
    @ScaledMetric(relativeTo: .caption) private var ringSize: CGFloat = 34

    var body: some View {
        let own = totals.withoutCarry
        let state = monthState(own)
        VStack(spacing: 5) {
            HStack(spacing: 3) {
                Text(verbatim: shortMonthName(yearMonth(totals.month)?.month ?? 1))
                    .font(.footnote.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(HierarchicalShapeStyle.primary))
                if state == .overspent && !isFuture {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(Color.overspendText)
                }
            }
            RingArcs(geometry: isFuture ? RingGeometry() : ringGeometry(RingTotals(own)), lineWidth: ringSize * 0.18)
                .frame(width: ringSize, height: ringSize)
            Text(verbatim: state == .empty ? " " : formatCents(own.left, currency: currency))
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(own.left < 0 && !isFuture ? Color.overspendText : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .opacity(isFuture ? 0.35 : 1)
            Circle()
                .fill(isCurrent ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(Color.clear))
                .frame(width: 5, height: 5)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(isSelected ? AnyShapeStyle(TintShapeStyle.tint.opacity(0.14)) : AnyShapeStyle(Color.surface), in: .rect(cornerRadius: 14))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(.tint, lineWidth: 2)
            }
        }
        .contentShape(.rect(cornerRadius: 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: monthName(totals.month)))
        .accessibilityValue(Text(verbatim: isFuture ? tr("Planned") + ", " + accessibilityText(state, own.left) : accessibilityText(state, own.left)))
        .accessibilityHint(Text("Shows this month above"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func accessibilityText(_ state: MonthState, _ left: Int) -> String {
        let amount = formatCents(left, currency: currency)
        switch state {
        case .empty: return tr("No data")
        case .overspent: return tr("Overspent, left \(amount)")
        case .covered: return tr("left \(amount)")
        }
    }
}

/// What a temporary space spent of its limit from its first to its last day, with what is left or how far it is over.
struct LimitView: View {
    let spent: Int
    let limit: Int
    let currency: String

    var body: some View {
        let over = spent > limit
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Spending limit")
                    .font(.headline)
                Spacer()
                Text(verbatim: tr("\(formatCents(spent, currency: currency)) of \(formatCents(limit, currency: currency))"))
                    .monospacedDigit()
            }
            ProgressView(value: Double(min(max(spent, 0), limit)), total: Double(max(limit, 1)))
                .tint(over ? Color.overspend : Color.spending)
            (over ? Text("\(formatCents(spent - limit, currency: currency)) over the limit") : Text("\(formatCents(limit - spent, currency: currency)) left of the limit"))
                .font(.subheadline)
                .foregroundStyle(over ? Color.overspendText : .secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// A sheet to set or clear the carry override for one month.
struct CarrySheet: View {
    let override: Int?
    let currency: String
    let onSave: (Int?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var negative: Bool

    init(override: Int?, currency: String, onSave: @escaping (Int?) -> Void) {
        self.override = override
        self.currency = currency
        self.onSave = onSave
        _text = State(initialValue: override.map { centsText(abs($0)) } ?? "")
        _negative = State(initialValue: (override ?? 0) < 0)
    }

    private var cents: Int {
        let raw = isBlank(text) ? 0 : (parseCents(text) ?? 0)
        return negative ? -raw : raw
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        AmountField("Amount", text: $text, currency: currency)
                        Button {
                            negative.toggle()
                        } label: {
                            Text(verbatim: negative ? "\u{2212}" : "+")
                                .font(.title2.monospaced().bold())
                                .foregroundStyle(negative ? Color.overspendText : Color.incomeText)
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                } footer: {
                    negative
                        ? Text("You owe more than you have. This counts as overspend.")
                        : Text("What you actually have at the start of this month.")
                }
                if override != nil {
                    Section {
                        Button("Remove Override") {
                            onSave(nil)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Carry")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(cents)
                        dismiss()
                    }
                }
            }
        }
    }
}

/// One user's part of the ring: avatar and name, then the amounts that are not zero. Without a member it is the line
/// of the plan entries the whole space shares.
struct MemberTotalsRow: View {
    let line: MemberTotals
    let member: Member?
    let currency: String

    var body: some View {
        let parts = [(tr("Income"), line.income), (tr("Fixed costs"), line.fixed), (tr("Expenses"), line.spent), (tr("Saved"), line.saving)]
            .filter { $0.1 != 0 }
            .map { "\($0.0) \(formatCents($0.1, currency: currency))" }
        HStack(spacing: 12) {
            if let member {
                Avatar(member: member)
            } else {
                Image(systemName: "person.2.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
            }
            VStack(alignment: .leading, spacing: 2) {
                if let member {
                    MemberName(member: member)
                } else {
                    Text("Shared")
                }
                Text(verbatim: parts.isEmpty ? tr("Nothing yet") : parts.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
