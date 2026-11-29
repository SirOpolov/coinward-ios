import SwiftUI

struct PlanDetailView: View {
    let plan: Plan
    let currency: String
    @Environment(\.modelContext) private var context
    @State private var showingAddEntry = false
    @State private var editingEntry: Entry?

    var groupedEntries: [(String, [Entry])] {
        let kinds = ["income", "spending", "saving"]
        return kinds.compactMap { kind in
            let entries = plan.entries.filter { $0.kind == kind }
            return entries.isEmpty ? nil : (kind, entries)
        }
    }

    var body: some View {
        List {
            ForEach(groupedEntries, id: \.0) { kind, entries in
                Section(kind.capitalized) {
                    ForEach(entries, id: \.id) { entry in
                        Button {
                            editingEntry = entry
                        } label: {
                            HStack {
                                Text(entry.name)
                                if let cat = entry.category {
                                    Text(cat)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(Format.cents(entry.amount, currency: currency))
                                    .foregroundStyle(colorForKind(kind))
                            }
                        }
                        .tint(.primary)
                    }
                    .onDelete { offsets in
                        let filtered = plan.entries.filter { $0.kind == kind }
                        for index in offsets {
                            context.delete(filtered[index])
                        }
                    }
                }
            }

            Section {
                HStack {
                    Text("Total Income")
                    Spacer()
                    Text(Format.cents(totalForKind("income"), currency: currency))
                        .foregroundStyle(Theme.incomeText)
                }
                HStack {
                    Text("Total Spending")
                    Spacer()
                    Text(Format.cents(totalForKind("spending"), currency: currency))
                        .foregroundStyle(Theme.spendingText)
                }
                HStack {
                    Text("Total Saving")
                    Spacer()
                    Text(Format.cents(totalForKind("saving"), currency: currency))
                        .foregroundStyle(.purple)
                }
            }
        }
        .navigationTitle(plan.name)
        .toolbar {
            Button { showingAddEntry = true } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $showingAddEntry) {
            EntryFormView(plan: plan, currency: currency)
        }
        .sheet(item: $editingEntry) { entry in
            EntryFormView(plan: plan, currency: currency, editing: entry)
        }
        .overlay {
            if plan.entries.isEmpty {
                ContentUnavailableView("No Entries", systemImage: "rectangle.stack",
                                       description: Text("Add income, spending or saving entries"))
            }
        }
    }

    private func totalForKind(_ kind: String) -> Int {
        plan.entries.filter { $0.kind == kind }.reduce(0) { $0 + $1.amount }
    }

    private func colorForKind(_ kind: String) -> Color {
        switch kind {
        case "income": return Theme.incomeText
        case "spending": return Theme.spendingText
        case "saving": return .purple
        default: return .primary
        }
    }
}

struct EntryFormView: View {
    let plan: Plan
    let currency: String
    var editing: Entry?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var kind: String
    @State private var amountText: String
    @State private var category: String

    init(plan: Plan, currency: String, editing: Entry? = nil) {
        self.plan = plan
        self.currency = currency
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _kind = State(initialValue: editing?.kind ?? "spending")
        _amountText = State(initialValue: editing.map { Format.centsToText($0.amount) } ?? "")
        _category = State(initialValue: editing?.category ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)

                Picker("Type", selection: $kind) {
                    Text("Income").tag("income")
                    Text("Spending").tag("spending")
                    Text("Saving").tag("saving")
                }

                TextField("Amount", text: $amountText)
                    .keyboardType(.decimalPad)

                TextField("Category (optional)", text: $category)
            }
            .navigationTitle(editing == nil ? "New Entry" : "Edit Entry")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let cents = Format.parseCents(amountText) else { return }

                        if let entry = editing {
                            entry.name = name
                            entry.kind = kind
                            entry.amount = cents
                            entry.category = category.isEmpty ? nil : category
                        } else {
                            let entry = Entry(name: name, kind: kind, amount: cents,
                                              category: category.isEmpty ? nil : category)
                            entry.plan = plan
                            context.insert(entry)
                        }
                        dismiss()
                    }
                    .disabled(name.isEmpty || Format.parseCents(amountText) == nil)
                }
            }
        }
    }
}
