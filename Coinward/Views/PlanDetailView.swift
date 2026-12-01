import SwiftUI

/// One plan: its months, what it adds up to per month, and its entries by kind.
struct PlanDetailView: View {
    let profileId: UUID
    let planId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var entry: Entry?
    @State private var editing = false
    @State private var deleting = false
    @State private var changed = 0

    var body: some View {
        if let profile = store.profile(profileId), let plan = profile.plans.first(where: { $0.id == planId }) {
            content(profile, plan)
        } else {
            ContentUnavailableView("Plan not found", systemImage: "list.clipboard")
        }
    }

    private func content(_ profile: Profile, _ plan: Plan) -> some View {
        let net = planTotal(plan, .income) - planTotal(plan, .spending) - planTotal(plan, .saving)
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
                LabeledContent("Months") {
                    Text(verbatim: planRange(plan))
                }
                ForEach(Entry.Kind.allCases, id: \.self) { kind in
                    LabeledContent {
                        Text(verbatim: formatCents(planTotal(plan, kind), currency: profile.currency))
                            .foregroundStyle(kindColor(kind))
                            .monospacedDigit()
                    } label: {
                        Label {
                            Text(verbatim: kindSection(kind))
                        } icon: {
                            Image(systemName: kindIcon(kind))
                                .foregroundStyle(kindColor(kind))
                        }
                    }
                }
                if planTotal(plan, .income) > 0 {
                    LabeledContent {
                        Text(verbatim: formatCents(net, currency: profile.currency))
                            .foregroundStyle(net < 0 ? Color.overspendText : Color.primary)
                            .monospacedDigit()
                            .bold()
                    } label: {
                        Label("Left per month", systemImage: "equal.circle")
                    }
                } else {
                    LabeledContent {
                        Text(verbatim: formatCents(-net, currency: profile.currency))
                            .monospacedDigit()
                            .bold()
                    } label: {
                        Label("Out per month", systemImage: "equal.circle")
                    }
                }
            } header: {
                Text("Per month")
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
                        .disabled(readOnly)
                        .swipeActions {
                            if plan.entries.count > 1 && !readOnly {
                                Button {
                                    change(profile) { $0.entries.removeAll { $0.id == item.id } }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(Color.red)
                            }
                        }
                        .contextMenu {
                            if !readOnly {
                                Button {
                                    entry = item
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                            }
                            if plan.entries.count > 1 && !readOnly {
                                Button(role: .destructive) {
                                    change(profile) { $0.entries.removeAll { $0.id == item.id } }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    if !readOnly {
                        Button {
                            entry = Entry(kind: kind)
                        } label: {
                            Label(kindAddTitle(kind), systemImage: "plus.circle.fill")
                        }
                    }
                } header: {
                    Text(verbatim: kindSection(kind))
                }
            }
            Section {
                Button(role: .destructive) {
                    deleting = true
                } label: {
                    Label("Delete Plan", systemImage: "trash")
                }
                .disabled(readOnly)
            } footer: {
                if plan.entries.count == 1 {
                    Text("A plan keeps at least one entry. Edit the plan to replace it.")
                }
            }
        }
        .navigationTitle(plan.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Entry", systemImage: "plus") {
                    entry = Entry()
                }
                .disabled(readOnly)
            }
            ToolbarItem(placement: .secondaryAction) {
                Button("Edit Plan", systemImage: "pencil") {
                    editing = true
                }
                .disabled(readOnly)
            }
        }
        .overlay {
            if plan.entries.isEmpty {
                ContentUnavailableView {
                    Label("No Entries", systemImage: "rectangle.stack")
                } description: {
                    Text("Add income, fixed cost or saving entries")
                } actions: {
                    Button("New Entry") {
                        entry = Entry()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .sheet(item: $entry) { item in
            EntryForm(entry: item, isNew: !plan.entries.contains(where: { $0.id == item.id }), currency: profile.currency, suggestions: rankedCategories(profile)) { saved in
                change(profile) { upsert(saved, in: &$0.entries) }
            }
        }
        .sheet(isPresented: $editing) {
            PlanForm(plan: plan, isNew: false, profile: profile) { saved in
                change(profile) { $0 = saved }
            }
        }
        .confirmationDialog("Delete this plan?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete Plan", role: .destructive) {
                if store.update(profile.id, { $0.plans.removeAll { $0.id == planId } }) {
                    dismiss()
                }
            }
        } message: {
            Text("All entries of the plan are deleted too.")
        }
        .sensoryFeedback(.success, trigger: changed)
    }

    private func change(_ profile: Profile, _ edit: (inout Plan) -> Void) {
        let saved = store.update(profile.id) { copy in
            guard let index = copy.plans.firstIndex(where: { $0.id == planId }) else { return }
            edit(&copy.plans[index])
        }
        if saved {
            changed += 1
        }
    }
}

/// The text colour of an entry kind.
func kindColor(_ kind: Entry.Kind) -> Color {
    switch kind {
    case .income: .incomeText
    case .spending: .spendingText
    case .saving: .savingText
    }
}

/// The symbol of an entry kind.
func kindIcon(_ kind: Entry.Kind) -> String {
    switch kind {
    case .income: "arrow.down.circle"
    case .spending: "list.clipboard"
    case .saving: "banknote"
    }
}

/// An entry in a list: name, category and its monthly amount in the colour of its kind.
struct EntryRow: View {
    let entry: Entry
    let currency: String
    var showsKind = false
    var signed = false

    var body: some View {
        HStack(spacing: 12) {
            if showsKind {
                Image(systemName: kindIcon(entry.kind))
                    .foregroundStyle(kindColor(entry.kind))
                    .accessibilityLabel(Text(verbatim: entry.kind.title))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: entry.name)
                if let category = entry.category {
                    Text(verbatim: category)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(verbatim: signed ? signedCents(entry.kind == .income ? entry.amount : -entry.amount, currency: currency) : formatCents(entry.amount, currency: currency))
                .foregroundStyle(kindColor(entry.kind))
                .monospacedDigit()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Kind, name, monthly amount and category of a plan entry. Saving needs a name and an amount above zero.
struct EntryForm: View {
    let isNew: Bool
    let currency: String
    let suggestions: [String]
    let onSave: (Entry) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var entry: Entry
    @State private var amount: String
    @State private var category: String
    @State private var touched = false

    init(entry: Entry, isNew: Bool, currency: String, suggestions: [String], onSave: @escaping (Entry) -> Void) {
        self.isNew = isNew
        self.currency = currency
        self.suggestions = suggestions
        self.onSave = onSave
        _entry = State(initialValue: entry)
        _amount = State(initialValue: entry.amount == 0 ? "" : centsText(entry.amount))
        _category = State(initialValue: entry.category ?? "")
    }

    private var result: Entry {
        var saved = entry
        saved.name = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = category.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.category = clean.isEmpty ? nil : clean
        saved.amount = parseCents(amount) ?? 0
        return saved
    }

    private var errors: [FormError] {
        entryErrors(result)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $entry.kind) {
                        ForEach(Entry.Kind.allCases, id: \.self) { kind in
                            Text(verbatim: kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    TextField("Name", text: $entry.name)
                        .textInputAutocapitalization(.sentences)
                    HStack {
                        TextField("Amount per month", text: $amount)
                            .keyboardType(.decimalPad)
                            .focused($focused)
                        Text(verbatim: currencySymbol(currency))
                            .foregroundStyle(.secondary)
                    }
                    CategoryField(text: $category, suggestions: suggestions)
                } footer: {
                    ErrorText(errors: touched || !isNew ? errors : [])
                }
            }
            .navigationTitle(isNew ? Text("New Entry") : Text("Edit Entry"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(touched)
            .onChange(of: entry) {
                touched = true
            }
            .onChange(of: amount) {
                touched = true
            }
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(result)
                        dismiss()
                    }
                    .disabled(!errors.isEmpty)
                }
            }
        }
    }
}
