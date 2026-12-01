import SwiftUI

/// The plans of the profile and its recurring payments.
struct PlansView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var form: Plan?
    @State private var deleting: Plan?
    @State private var payment: Payment?
    @State private var deletingPayment: Payment?
    @State private var changed = 0

    private var plans: [Plan] {
        profile.plans.sorted { monthIndex($0.startMonth) > monthIndex($1.startMonth) }
    }

    private var recurring: [Payment] {
        profile.payments.filter { $0.every != nil }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        let now = isoMonth(.now)
        let readOnly = isReadOnly(profile)
        NavigationStack {
            List {
                if readOnly {
                    Section {
                        LockedBanner(profile: profile)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if !plans.isEmpty {
                    Section("Plans") {
                        ForEach(plans) { plan in
                            NavigationLink(value: plan.id) {
                                PlanRow(plan: plan, currency: profile.currency, isActive: isActive(plan, now))
                            }
                            .swipeActions {
                                if !readOnly {
                                    Button {
                                        deleting = plan
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(Color.red)
                                }
                            }
                            .contextMenu {
                                if !readOnly {
                                    Button {
                                        form = plan
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    Button {
                                        duplicate(plan)
                                    } label: {
                                        Label("Duplicate", systemImage: "plus.square.on.square")
                                    }
                                    Button(role: .destructive) {
                                        deleting = plan
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                if !recurring.isEmpty {
                    Section("Recurring Payments") {
                        ForEach(recurring) { item in
                            Button {
                                payment = item
                            } label: {
                                PaymentRow(payment: item, member: profile.members.first(where: { $0.id == item.memberId }), currency: profile.currency, showsPayer: profile.members.count > 1, detail: recurringText(item))
                            }
                            .tint(Color.primary)
                            .disabled(readOnly)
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
                    }
                }
            }
            .navigationTitle("Plans")
            .navigationDestination(for: UUID.self) { id in
                PlanDetailView(profileId: profile.id, planId: id)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            form = Plan(startMonth: now)
                        } label: {
                            Label("New Plan", systemImage: "list.clipboard")
                        }
                        Button {
                            payment = Payment(date: isoDay(.now), every: 1)
                        } label: {
                            Label("New Recurring Payment", systemImage: "repeat")
                        }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .disabled(readOnly)
                }
            }
            .overlay {
                if plans.isEmpty && recurring.isEmpty {
                    ContentUnavailableView {
                        Label("No Plans", systemImage: "list.clipboard")
                    } description: {
                        Text("Plan what comes in, what goes out and what you save each month.")
                    } actions: {
                        Button("New Plan") {
                            form = Plan(startMonth: now)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(readOnly)
                    }
                }
            }
            .sheet(item: $form) { plan in
                PlanForm(plan: plan, isNew: !profile.plans.contains(where: { $0.id == plan.id }), profile: profile) { saved in
                    if store.update(profile.id, { upsert(saved, in: &$0.plans) }) {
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
            .confirmationDialog("Delete this plan?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { plan in
                Button("Delete Plan", role: .destructive) {
                    store.update(profile.id) { $0.plans.removeAll { $0.id == plan.id } }
                }
            } message: { _ in
                Text("All entries of the plan are deleted too.")
            }
            .confirmationDialog("Delete this payment?", isPresented: Binding(get: { deletingPayment != nil }, set: { if !$0 { deletingPayment = nil } }), titleVisibility: .visible, presenting: deletingPayment) { item in
                Button("Delete Payment", role: .destructive) {
                    store.update(profile.id) { $0.payments.removeAll { $0.id == item.id } }
                }
            } message: { _ in
                Text("It is removed from every month it is due in.")
            }
            .sensoryFeedback(.success, trigger: changed)
        }
    }

    private func duplicate(_ plan: Plan) {
        var copy = plan
        copy.id = UUID()
        copy.name = tr("\(plan.name) copy")
        copy.entries = plan.entries.map { entry in
            var fresh = entry
            fresh.id = UUID()
            return fresh
        }
        if store.update(profile.id, { $0.plans.append(copy) }) {
            changed += 1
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

/// A plan in the list: name, months, whether it runs this month, and what it leaves per month.
struct PlanRow: View {
    let plan: Plan
    let currency: String
    let isActive: Bool

    var body: some View {
        let net = planTotal(plan, .income) - planTotal(plan, .spending) - planTotal(plan, .saving)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(verbatim: plan.name)
                    .font(.headline)
                if isActive {
                    Text("Active")
                        .font(.caption.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .foregroundStyle(Color.incomeText)
                        .background(Color.income.opacity(0.15), in: .capsule)
                }
            }
            Text(verbatim: planRange(plan))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                plan.entries.count == 1 ? Text("1 entry") : Text("\(plan.entries.count) entries")
                Text("\(formatCents(planTotal(plan, .income) > 0 ? net : -net, currency: currency)) per month")
                    .foregroundStyle(net < 0 && planTotal(plan, .income) > 0 ? Color.overspendText : Color.secondary)
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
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

/// A plan with its name, months and entries grouped by income, fixed costs and savings, each with its own add button.
/// Saving needs a name, at least one entry and an end that is not before the start. Cancel always leaves, and asks first
/// when something was changed.
struct PlanForm: View {
    let isNew: Bool
    let profile: Profile
    let onSave: (Plan) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var plan: Plan
    @State private var hasEnd: Bool
    @State private var end: String
    @State private var entry: Entry?
    @State private var touched = false
    @State private var discarding = false

    init(plan: Plan, isNew: Bool, profile: Profile, onSave: @escaping (Plan) -> Void) {
        self.isNew = isNew
        self.profile = profile
        self.onSave = onSave
        _plan = State(initialValue: plan)
        _hasEnd = State(initialValue: plan.endMonth != nil)
        _end = State(initialValue: plan.endMonth ?? ym(year: yearMonth(plan.startMonth)?.year ?? yearMonth(isoMonth(.now))?.year ?? 2026, month: 12))
    }

    private var result: Plan {
        var saved = plan
        saved.name = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.endMonth = hasEnd ? end : nil
        return saved
    }

    private var errors: [FormError] {
        planErrors(result)
    }

    private var shown: [FormError] {
        touched || !isNew ? errors : errors.filter { $0 == .endBeforeStart || $0 == .badMonth }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $plan.name, prompt: Text("Living costs"))
                        .textInputAutocapitalization(.words)
                } footer: {
                    if shown.contains(.noName) {
                        ErrorText(errors: [.noName])
                    } else {
                        Text("Income, fixed costs and savings here count in every month the plan runs.")
                    }
                }
                Section {
                    MonthField(title: "Start", value: $plan.startMonth)
                    Toggle("Ends", isOn: $hasEnd.animation())
                    if hasEnd {
                        MonthField(title: "End", value: $end)
                    }
                } footer: {
                    let problems = shown.filter { $0 == .endBeforeStart || $0 == .badMonth }
                    if problems.isEmpty {
                        Text("Start and end month are included.")
                    } else {
                        ErrorText(errors: problems)
                    }
                }
                ForEach(Entry.Kind.allCases, id: \.self) { kind in
                    let entries = plan.entries.filter { $0.kind == kind }
                    Section {
                        ForEach(entries) { item in
                            Button {
                                entry = item
                            } label: {
                                EntryRow(entry: item, currency: profile.currency)
                            }
                            .tint(Color.primary)
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { entries[$0].id }
                            plan.entries.removeAll { ids.contains($0.id) }
                        }
                        Button {
                            entry = Entry(kind: kind)
                        } label: {
                            Label(kindAddTitle(kind), systemImage: "plus.circle.fill")
                        }
                    } header: {
                        HStack {
                            Text(verbatim: kindSection(kind))
                            Spacer()
                            if !entries.isEmpty {
                                Text(verbatim: tr("\(formatCents(planTotal(plan, kind), currency: profile.currency)) per month"))
                                    .monospacedDigit()
                            }
                        }
                    } footer: {
                        if kind == .saving && shown.contains(.noEntries) {
                            ErrorText(errors: [.noEntries])
                        }
                    }
                }
            }
            .navigationTitle(isNew ? Text("New Plan") : Text("Edit Plan"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(touched)
            .onChange(of: plan) {
                touched = true
            }
            .onChange(of: hasEnd) {
                touched = true
            }
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if touched {
                            discarding = true
                        } else {
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onSave(result)
                        dismiss()
                    } label: {
                        isNew ? Text("Create") : Text("Save")
                    }
                    .disabled(!errors.isEmpty)
                }
            }
            .confirmationDialog("Discard this plan?", isPresented: $discarding, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) {
                    dismiss()
                }
                Button("Keep Editing", role: .cancel) {}
            }
            .sheet(item: $entry) { item in
                EntryForm(entry: item, isNew: !plan.entries.contains(where: { $0.id == item.id }), currency: profile.currency, suggestions: rankedCategories(profile)) { saved in
                    upsert(saved, in: &plan.entries)
                }
            }
        }
    }
}
