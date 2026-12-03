import SwiftUI
import GlassUI
import GlassExport

/// The payments of one month: the fixed costs of the plans and every expense and money in, grouped by day.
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
            ContentUnavailableView("Space not found", systemImage: "person.2")
        }
    }

    private func content(_ profile: Profile) -> some View {
        let shown = withoutHiddenMembers(profile)
        let days = timeline(shown.payments, value)
        let fixed = fixedEntries(shown, value)
        let readOnly = isReadOnly(profile)
        return List {
            if readOnly {
                Section {
                    LockedBanner(profile: profile)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if !fixed.isEmpty {
                Section {
                    ForEach(fixed) { entry in
                        EntryRow(entry: entry, currency: profile.currency, signed: true)
                    }
                } header: {
                    HStack {
                        Text("Fixed costs")
                        Spacer()
                        Text(verbatim: formatCents(-fixed.reduce(0) { $0 + $1.amount }, currency: profile.currency))
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                } footer: {
                    Text("From your plans, they count every month. Change them in Plans.")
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
                        .prominentTint()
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
                        .confirmationDialog("Delete this payment?", isPresented: isShowing($deleting, payment.id), titleVisibility: .visible) {
                            if payment.every != nil {
                                Button("Only in \(monthName(value))", role: .destructive) {
                                    skip(payment, from: profile)
                                }
                                Button("Every Month", role: .destructive) {
                                    remove(payment, from: profile)
                                }
                            } else {
                                Button("Delete Payment", role: .destructive) {
                                    remove(payment, from: profile)
                                }
                            }
                        } message: {
                            if payment.every != nil {
                                Text("Remove it only from \(monthName(value)) or from every month it is due in.")
                            }
                        }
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
                        Text(verbatim: signedCents(day.total, currency: profile.currency))
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .glassBackground()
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
            ExportSheet(name: "\(profile.name) \(value)", report: MonthReport(profile: withoutHiddenMembers(profile), value: value))
        }
        .sheet(item: $form) { payment in
            PaymentForm(payment: payment, profile: profile, isNew: !profile.payments.contains(where: { $0.id == payment.id }), skipMonth: value) { saved in
                if store.update(profile.id, { upsert(saved, in: &$0.payments) }) {
                    changed += 1
                }
            } onDelete: {
                remove(payment, from: profile)
            } onSkip: {
                skip(payment, from: profile)
            }
        }
        .sensoryFeedback(.success, trigger: changed)
    }

    /// Today when this month is the current one, otherwise its first day.
    private func defaultDay() -> String {
        isoMonth(.now) == value ? isoDay(.now) : value + "-01"
    }

    private func skip(_ payment: Payment, from profile: Profile) {
        let done = store.update(profile.id) { copy in
            if let index = copy.payments.firstIndex(where: { $0.id == payment.id }) {
                copy.payments[index] = skipping(copy.payments[index], value)
            }
        }
        if done {
            changed += 1
        }
    }

    private func remove(_ payment: Payment, from profile: Profile) {
        if store.update(profile.id, { $0.payments.removeAll { $0.id == payment.id } }) {
            changed += 1
        }
    }
}

/// A payment in a list: payer avatar, name, category, repeat marker and the amount with its sign, money in in green.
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
            Text(verbatim: signedCents(payment.signedAmount, currency: currency))
                .foregroundStyle(payment.isIncoming == true ? Color.incomeText : Color.spendingText)
                .monospacedDigit()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
