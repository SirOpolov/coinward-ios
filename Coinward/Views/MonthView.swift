import SwiftUI

/// One month in detail: its ring, the numbers, and a timeline of its payments grouped by day.
struct MonthView: View {
    let profileId: UUID
    let value: String
    @Environment(Store.self) private var store
    @State private var form: Payment?
    @State private var deleting: Payment?
    @State private var changed = 0
    @State private var exporting = false

    var body: some View {
        if let profile = store.profile(profileId) {
            content(profile)
        } else {
            ContentUnavailableView("Profile not found", systemImage: "person.2")
        }
    }

    private func content(_ profile: Profile) -> some View {
        let totals = month(profile, value)
        let ring = RingTotals(totals)
        let days = timeline(profile.payments, value)
        let readOnly = isReadOnly(profile)
        return List {
            if readOnly {
                Section {
                    LockedBanner(profile: profile)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                VStack(spacing: 12) {
                    RingView(totals: ring, currency: profile.currency, title: monthName(value))
                    RingLegend(geometry: ringGeometry(ring))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)
            Section {
                StatGrid(totals: ring, currency: profile.currency)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            if totals.carryIn > 0 || totals.overspendIn > 0 || totals.planned > 0 {
                Section {
                    if totals.carryIn > 0 {
                        AmountRow(title: "Carried in", systemImage: "arrow.turn.down.right", amount: totals.carryIn, currency: profile.currency, color: .carryText)
                    }
                    if totals.overspendIn > 0 {
                        AmountRow(title: "Overspend carried in", systemImage: "exclamationmark.triangle", amount: totals.overspendIn, currency: profile.currency, color: .overspendText)
                    }
                    if totals.planned > 0 {
                        PlannedRow(planned: totals.planned, spent: totals.spent, currency: profile.currency)
                    }
                }
            }
            if days.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("No Payments", systemImage: "calendar")
                    } description: {
                        Text("Payments of this month show up here, grouped by day.")
                    } actions: {
                        Button("New Payment") {
                            form = Payment(date: defaultDay())
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(readOnly)
                    }
                }
            }
            ForEach(days) { day in
                Section {
                    ForEach(day.payments) { payment in
                        Button {
                            form = payment
                        } label: {
                            PaymentRow(payment: payment, member: profile.members.first(where: { $0.id == payment.memberId }), currency: profile.currency, showsPayer: profile.members.count > 1)
                        }
                        .tint(Color.primary)
                        .disabled(readOnly)
                        .swipeActions {
                            if !readOnly {
                                Button {
                                    deleting = payment
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(Color.red)
                            }
                        }
                        .contextMenu {
                            if !readOnly {
                                Button {
                                    form = payment
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    deleting = payment
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(verbatim: dayName(day.day))
                        Spacer()
                        Text(verbatim: formatCents(day.total, currency: profile.currency))
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle(monthName(value))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Payment", systemImage: "plus") {
                    form = Payment(date: defaultDay())
                }
                .disabled(readOnly)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Export Month", systemImage: "square.and.arrow.up") {
                    exporting = true
                }
            }
        }
        .sheet(isPresented: $exporting) {
            ExportSheet(name: "\(profile.name) \(value)", report: MonthReport(profile: profile, value: value))
        }
        .sheet(item: $form) { payment in
            PaymentForm(payment: payment, profile: profile, isNew: !profile.payments.contains(where: { $0.id == payment.id })) { saved in
                if store.update(profile.id, { upsert(saved, in: &$0.payments) }) {
                    changed += 1
                }
            } onDelete: {
                remove(payment, from: profile)
            }
        }
        .confirmationDialog("Delete this payment?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { payment in
            Button("Delete Payment", role: .destructive) {
                remove(payment, from: profile)
            }
        } message: { payment in
            if payment.every != nil {
                Text("It is removed from every month it is due in.")
            }
        }
        .sensoryFeedback(.success, trigger: changed)
    }

    /// Today when this month is the current one, otherwise its first day.
    private func defaultDay() -> String {
        isoMonth(.now) == value ? isoDay(.now) : value + "-01"
    }

    private func remove(_ payment: Payment, from profile: Profile) {
        if store.update(profile.id, { $0.payments.removeAll { $0.id == payment.id } }) {
            changed += 1
        }
    }
}

/// Planned spending of a month against what was spent, as a bar that turns red when spending runs over the plan.
struct PlannedRow: View {
    let planned: Int
    let spent: Int
    let currency: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Planned spending", systemImage: "list.clipboard")
                Spacer()
                Text(verbatim: formatCents(planned, currency: currency))
                    .monospacedDigit()
            }
            .font(.subheadline)
            ProgressView(value: Double(min(spent, planned)), total: Double(max(planned, 1)))
                .tint(spent > planned ? Color.overspend : Color.spending)
            (spent > planned ? Text("\(formatCents(spent - planned, currency: currency)) over plan") : Text("\(formatCents(planned - spent, currency: currency)) of the plan left"))
                .font(.caption)
                .foregroundStyle(spent > planned ? Color.overspendText : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A payment in a list: payer avatar, name, category, repeat marker and amount.
struct PaymentRow: View {
    let payment: Payment
    let member: Member?
    let currency: String
    var showsPayer = true
    var detail: String?

    var body: some View {
        HStack(spacing: 12) {
            if showsPayer, let member {
                Avatar(member: member, size: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: payment.name)
                if let line = detail ?? payment.category {
                    Text(verbatim: line)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if payment.every != nil {
                Image(systemName: "repeat")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Recurring"))
            }
            Text(verbatim: formatCents(payment.amount, currency: currency))
                .foregroundStyle(Color.spendingText)
                .monospacedDigit()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
