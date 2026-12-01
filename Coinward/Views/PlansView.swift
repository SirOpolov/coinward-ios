import SwiftUI

/// What comes in, goes out and is saved every month, each item with its own months, grouped by kind, and the
/// recurring payments. One tap on an add button and one Save adds an item.
struct PlansView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var form: PlanItem?
    @State private var deleting: PlanItem?
    @State private var payment: Payment?
    @State private var deletingPayment: Payment?
    @State private var changed = 0

    private var recurring: [Payment] {
        profile.payments.filter { $0.every != nil }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        let now = isoMonth(.now)
        let readOnly = isReadOnly(profile)
        let items = planItems(profile)
        NavigationStack {
            List {
                if readOnly {
                    Section {
                        LockedBanner(profile: profile)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                ForEach(Entry.Kind.allCases, id: \.self) { kind in
                    let list = items.filter { $0.entry.kind == kind }.sorted { $0.entry.amount > $1.entry.amount }
                    let total = list.filter { isActive($0.plan, now) }.reduce(0) { $0 + $1.entry.amount }
                    Section {
                        ForEach(list) { item in
                            Button {
                                form = item
                            } label: {
                                ItemRow(item: item, currency: profile.currency, isActive: isActive(item.plan, now))
                            }
                            .tint(Color.primary)
                            .disabled(readOnly)
                            .confirmationDialog("Delete this entry?", isPresented: isShowing($deleting, item.id), titleVisibility: .visible) {
                                Button("Delete \(item.entry.name)", role: .destructive) {
                                    if store.update(profile.id, { removeItem(item.id, from: &$0) }) {
                                        changed += 1
                                    }
                                }
                            } message: {
                                Text("It is removed from every month it runs in.")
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
                            .contextMenu {
                                if !readOnly {
                                    Button {
                                        form = item
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        deleting = item
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        if !readOnly {
                            Button {
                                form = PlanItem(entry: Entry(kind: kind), startMonth: now)
                            } label: {
                                Label(kindAddTitle(kind), systemImage: "plus.circle.fill")
                            }
                        }
                    } header: {
                        HStack {
                            Label(kindSection(kind), systemImage: kindIcon(kind))
                                .foregroundStyle(kindColor(kind))
                            Spacer()
                            if total > 0 {
                                Text(verbatim: tr("\(formatCents(total, currency: profile.currency)) per month"))
                                    .monospacedDigit()
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section {
                    ForEach(recurring) { item in
                        Button {
                            payment = item
                        } label: {
                            PaymentRow(payment: item, member: profile.members.first(where: { $0.id == item.memberId }), currency: profile.currency, showsPayer: profile.members.count > 1, detail: recurringText(item))
                        }
                        .tint(Color.primary)
                        .disabled(readOnly)
                        .confirmationDialog("Delete this payment?", isPresented: isShowing($deletingPayment, item.id), titleVisibility: .visible) {
                            Button("Delete Payment", role: .destructive) {
                                store.update(profile.id) { $0.payments.removeAll { $0.id == item.id } }
                            }
                        } message: {
                            Text("It is removed from every month it is due in.")
                        }
                        .swipeActions {
                            if !readOnly {
                                Button {
                                    deletingPayment = item
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(Color.red)
                            }
                        }
                    }
                    if !readOnly {
                        Button {
                            payment = Payment(date: isoDay(.now), every: 1)
                        } label: {
                            Label("Add Recurring Payment", systemImage: "plus.circle.fill")
                        }
                    }
                } header: {
                    Label("Recurring Payments", systemImage: "repeat")
                } footer: {
                    Text("Income, fixed costs and savings count in every month from their start to their end. Recurring payments count on their day, every month or every few months.")
                }
            }
            .brandBackground()
            .navigationTitle("Plans")
            .sheet(item: $form) { item in
                ItemForm(item: item, isNew: !items.contains(where: { $0.id == item.id }), currency: profile.currency, suggestions: rankedCategories(profile)) { saved in
                    if saved != item, store.update(profile.id, { saveItem(saved, in: &$0) }) {
                        changed += 1
                    }
                } onDelete: {
                    if store.update(profile.id, { removeItem(item.id, from: &$0) }) {
                        changed += 1
                    }
                }
            }
            .sheet(item: $payment) { item in
                PaymentForm(payment: item, profile: profile, isNew: !profile.payments.contains(where: { $0.id == item.id })) { saved in
                    if store.update(profile.id, { upsert(saved, in: &$0.payments) }) {
                        changed += 1
                    }
                } onDelete: {
                    store.update(profile.id) { $0.payments.removeAll { $0.id == item.id } }
                }
            }
            .sensoryFeedback(.success, trigger: changed)
        }
    }
}

/// "March 2026 to December 2026" or "From March 2026".
func planRange(_ plan: Plan) -> String {
    if let end = plan.endMonth {
        return tr("\(monthName(plan.startMonth)) to \(monthName(end))")
    }
    return tr("From \(monthName(plan.startMonth))")
}

/// "Every 3 months from March 2026" or "Every month from March 2026 to December 2026".
func recurringText(_ payment: Payment) -> String {
    let start = monthName(String(payment.date.prefix(7)))
    let every = intervalText(max(payment.every ?? 1, 1))
    if let end = payment.end {
        return tr("\(every) from \(start) to \(monthName(end))")
    }
    return tr("\(every) from \(start)")
}

/// The monthly sum of the entries of one kind.
func planTotal(_ plan: Plan, _ kind: Entry.Kind) -> Int {
    plan.entries.filter { $0.kind == kind }.reduce(0) { $0 + $1.amount }
}

/// An item in the Plans tab: name, months and category, the amount per month in the colour of its kind. Items that
/// do not run this month are dimmed.
struct ItemRow: View {
    let item: PlanItem
    let currency: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.entry.name)
                Text(verbatim: [planRange(item.plan), item.entry.category].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: formatCents(item.entry.amount, currency: currency))
                .foregroundStyle(kindColor(item.entry.kind))
                .monospacedDigit()
        }
        .opacity(isActive ? 1 : 0.55)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// The section title of an entry kind in plan forms and plan details.
func kindSection(_ kind: Entry.Kind) -> String {
    switch kind {
    case .income: tr("Income")
    case .spending: tr("Fixed costs")
    case .saving: tr("Savings")
    }
}

/// The button title that adds an entry of a kind.
func kindAddTitle(_ kind: Entry.Kind) -> String {
    switch kind {
    case .income: tr("Add Income")
    case .spending: tr("Add Fixed Cost")
    case .saving: tr("Add Saving")
    }
}
