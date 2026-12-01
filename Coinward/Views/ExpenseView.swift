import SwiftUI

/// The quickest way to log money out or in: the date is today and the payer is you, so tapping the amount, typing it
/// and tapping Add is enough. The keyboard only opens when the amount field is tapped. Below the input, the one-time entries of a
/// month, this month by default, sorted by date, amount or category, and the recurring payments.
struct ExpenseView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("expenseSort") private var sort = ExpenseSort.newest.rawValue
    @FocusState private var focused: Bool
    @State private var draft = PaymentDraft()
    @State private var last: Payment?
    @State private var added = 0
    @State private var form: Payment?
    @State private var deleting: Payment?
    @State private var month = isoMonth(.now)
    @State private var wasAway = false

    private var errors: [FormError] {
        paymentErrors(draft.payment)
    }

    private var recurring: [Payment] {
        profile.payments.filter { $0.every != nil }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var order: ExpenseSort {
        ExpenseSort(rawValue: sort) ?? .newest
    }

    var body: some View {
        let readOnly = isReadOnly(profile)
        let items = monthExpenses(profile, month, sort: order)
        NavigationStack {
            Form {
                if readOnly {
                    Section {
                        LockedBanner(profile: profile)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if !readOnly {
                    PaymentFields(draft: $draft, profile: profile, amountFocus: $focused, errors: draft.amount.isEmpty ? errors.filter { $0 != .noAmount } : errors, allowsRepeat: false)
                    Section {
                        Button(action: add) {
                            Text(draft.incoming ? LocalizedStringKey("Add Money In") : LocalizedStringKey("Add Expense"))
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .bold()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!errors.isEmpty)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                    if let last {
                        Section {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.incomeText)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Added \(last.name)")
                                    Text(verbatim: signedCents(last.signedAmount, currency: profile.currency))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                Spacer()
                                Button("Undo") {
                                    undo(last)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
                if items.isEmpty {
                    Section {
                        month == isoMonth(.now) ? Text("Nothing added this month yet.") : Text("Nothing added in \(monthName(month)).")
                            .foregroundStyle(.secondary)
                    } header: {
                        listHeader
                    }
                } else if order == .newest || order == .oldest {
                    ForEach(Array(groupedByDay(items).enumerated()), id: \.element.id) { index, day in
                        Section {
                            rows(day.payments, readOnly: readOnly)
                        } header: {
                            VStack(alignment: .leading, spacing: 8) {
                                if index == 0 {
                                    listHeader
                                }
                                HStack {
                                    Text(verbatim: dayName(day.day))
                                    Spacer()
                                    Text(verbatim: signedCents(day.total, currency: profile.currency))
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                } else {
                    Section {
                        rows(items, readOnly: readOnly)
                    } header: {
                        listHeader
                    }
                }
                Section {
                    ForEach(recurring) { item in
                        Button {
                            form = item
                        } label: {
                            PaymentRow(payment: item, member: profile.members.first(where: { $0.id == item.memberId }), currency: profile.currency, showsPayer: profile.members.count > 1, detail: recurringText(item))
                        }
                        .tint(Color.primary)
                        .disabled(readOnly)
                        .confirmationDialog("Delete this payment?", isPresented: isShowing($deleting, item.id), titleVisibility: .visible) {
                            Button("Delete Payment", role: .destructive) {
                                remove(item)
                            }
                        } message: {
                            Text("It is removed from every month it is due in.")
                        }
                        .swipeActions {
                            if !readOnly {
                                Button {
                                    deleting = item
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(Color.red)
                            }
                        }
                    }
                    if !readOnly {
                        Button {
                            form = Payment(date: isoDay(.now), every: 1)
                        } label: {
                            Label("Add Recurring Payment", systemImage: "plus.circle.fill")
                        }
                    }
                } header: {
                    Label("Recurring Payments", systemImage: "repeat")
                } footer: {
                    Text("Recurring payments count on their day, every month or every few months.")
                }
            }
            .brandBackground()
            .navigationTitle("Expense")
            .scrollDismissesKeyboard(.interactively)
            .keyboardDismiss()
            .sensoryFeedback(.success, trigger: added)
            .sheet(item: $form) { payment in
                PaymentForm(payment: payment, profile: profile, isNew: !profile.payments.contains(where: { $0.id == payment.id })) { saved in
                    _ = store.update(profile.id) { upsert(saved, in: &$0.payments) }
                } onDelete: {
                    remove(payment)
                }
            }
            .onAppear {
                refresh()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    wasAway = true
                }
                if phase == .active {
                    if wasAway {
                        month = isoMonth(.now)
                        wasAway = false
                    }
                    refresh()
                }
            }
        }
    }

    /// The month of the list with buttons to the previous and next month, a tap on its name goes back to this month,
    /// and the sort menu.
    private var listHeader: some View {
        HStack(spacing: 4) {
            Button("Previous Month", systemImage: "chevron.left") {
                month = addMonths(month, -1)
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 32, minHeight: 44)
            Button {
                month = isoMonth(.now)
            } label: {
                Group {
                    if month == isoMonth(.now) {
                        Text("This month")
                    } else {
                        Text(verbatim: monthName(month))
                    }
                }
                .font(.headline)
                .foregroundStyle(.primary)
                .textCase(nil)
            }
            .accessibilityHint(Text("Shows this month"))
            Button("Next Month", systemImage: "chevron.right") {
                month = addMonths(month, 1)
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 32, minHeight: 44)
            Spacer()
            Menu {
                Picker("Sort", selection: $sort) {
                    Text("Newest first").tag(ExpenseSort.newest.rawValue)
                    Text("Oldest first").tag(ExpenseSort.oldest.rawValue)
                    Text("Largest amount").tag(ExpenseSort.amount.rawValue)
                    Text("Category").tag(ExpenseSort.category.rawValue)
                }
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
                    .font(.subheadline)
                    .textCase(nil)
            }
        }
    }

    private func rows(_ payments: [Payment], readOnly: Bool) -> some View {
        ForEach(payments) { payment in
            Button {
                form = payment
            } label: {
                PaymentRow(payment: payment, member: profile.members.first(where: { $0.id == payment.memberId }), currency: profile.currency, showsPayer: profile.members.count > 1, detail: order == .newest || order == .oldest ? nil : [payment.category, dayName(payment.date)].compactMap { $0 }.joined(separator: " · "))
            }
            .tint(Color.primary)
            .disabled(readOnly)
            .confirmationDialog("Delete this payment?", isPresented: isShowing($deleting, payment.id), titleVisibility: .visible) {
                Button("Delete Payment", role: .destructive) {
                    remove(payment)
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
        }
    }

    /// Points the payer at a current member and, while nothing was typed, the date at today.
    private func refresh() {
        draft.memberId = memberOrDefault(draft.memberId, profile)
        if draft.isUntouched {
            draft.date = .now
        }
    }

    private func add() {
        draft.memberId = memberOrDefault(draft.memberId, profile)
        guard errors.isEmpty, !isReadOnly(profile) else { return }
        let payment = draft.payment
        guard store.update(profile.id, { $0.payments.append(payment) }) else { return }
        last = payment
        draft = PaymentDraft(memberId: draft.memberId, incoming: draft.incoming)
        added += 1
    }

    private func undo(_ payment: Payment) {
        if store.update(profile.id, { $0.payments.removeAll { $0.id == payment.id } }) {
            last = nil
        }
    }

    private func remove(_ payment: Payment) {
        if store.update(profile.id, { $0.payments.removeAll { $0.id == payment.id } }), last?.id == payment.id {
            last = nil
        }
    }
}
