import SwiftUI
import GlassUI
import GlassCalendar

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

/// Kind, name, monthly amount, category and months of a plan item. Saving needs a name, an amount above zero and an
/// end that is not before the start. Stored items can be deleted here too.
struct ItemForm: View {
    let isNew: Bool
    let currency: String
    var members: [Member] = []
    let suggestions: [String]
    let onSave: (PlanItem) -> Void
    let onDelete: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var item: PlanItem
    @State private var amount: String
    @State private var category: String
    @State private var hasEnd: Bool
    @State private var end: String
    @State private var touched = false
    @State private var deleting = false

    init(item: PlanItem, isNew: Bool, currency: String, members: [Member] = [], suggestions: [String], onSave: @escaping (PlanItem) -> Void, onDelete: @escaping () -> Void) {
        self.isNew = isNew
        self.currency = currency
        self.members = members
        self.suggestions = suggestions
        self.onSave = onSave
        self.onDelete = onDelete
        _item = State(initialValue: item)
        _amount = State(initialValue: item.entry.amount == 0 ? "" : centsText(item.entry.amount))
        _category = State(initialValue: item.entry.category ?? "")
        _hasEnd = State(initialValue: item.endMonth != nil)
        _end = State(initialValue: item.endMonth ?? ym(year: yearMonth(item.startMonth)?.year ?? yearMonth(isoMonth(.now))?.year ?? 2026, month: 12))
    }

    private var result: PlanItem {
        var saved = item
        saved.entry.name = item.entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = category.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.entry.category = clean.isEmpty ? nil : clean
        saved.entry.amount = parseCents(amount) ?? 0
        saved.endMonth = hasEnd ? end : nil
        return saved
    }

    private var errors: [FormError] {
        itemErrors(result)
    }

    var body: some View {
        let shown = touched || !isNew ? errors : errors.filter { $0 == .endBeforeStart || $0 == .badMonth }
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $item.entry.kind) {
                        ForEach(Entry.Kind.allCases, id: \.self) { kind in
                            Text(verbatim: kindSection(kind)).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    AmountInput("Amount per month", text: $amount)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(kindColor(item.entry.kind))
                        .focused($focused)
                } footer: {
                    Text("Per month")
                }
                Section {
                    TextField("Name", text: $item.entry.name, prompt: Text(namePrompt(item.entry.kind)))
                        .textInputAutocapitalization(.sentences)
                    CategoryField(text: $category, suggestions: suggestions)
                    if members.count > 1 {
                        Picker("User", selection: $item.entry.memberId) {
                            Text("Shared").tag(UUID?.none)
                            ForEach(members) { member in
                                Text(verbatim: memberTitle(member, username: store.account.username)).tag(UUID?.some(member.id))
                            }
                        }
                    }
                } footer: {
                    ErrorText(messages(shown.filter { $0 == .noName || $0 == .noAmount }))
                }
                Section {
                    MonthField("Start", value: $item.startMonth)
                    Toggle("Ends", isOn: $hasEnd.animation())
                    if hasEnd {
                        MonthField("End", value: $end)
                    }
                } footer: {
                    let problems = shown.filter { $0 == .endBeforeStart || $0 == .badMonth }
                    if problems.isEmpty {
                        Text("Counts in every month from start to end, both included.")
                    } else {
                        ErrorText(messages(problems))
                    }
                }
                if !isNew {
                    Section {
                        Button(role: .destructive) {
                            deleting = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(isNew ? Text(verbatim: kindAddTitle(item.entry.kind)) : Text(verbatim: item.entry.name))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(touched)
            .onChange(of: item) {
                touched = true
            }
            .onChange(of: amount) {
                touched = true
            }
            .onChange(of: hasEnd) {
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
            .confirmationDialog("Delete this entry?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete \(item.entry.name)", role: .destructive) {
                    onDelete()
                    dismiss()
                }
            } message: {
                Text("It is removed from every month it runs in.")
            }
            .onAppear {
                if isNew {
                    focused = true
                }
            }
        }
    }
}

/// An example name for the name field of an item kind.
func namePrompt(_ kind: Entry.Kind) -> String {
    switch kind {
    case .income: tr("Salary")
    case .spending: tr("Rent")
    case .saving: tr("Emergency fund")
    }
}
