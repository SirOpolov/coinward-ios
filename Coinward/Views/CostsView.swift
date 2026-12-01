import SwiftUI

/// Costs one member paid for others, like on a trip or in a household: who gets money back, who owes,
/// every cost and every settlement, and settling up.
struct CostsView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var form: Cost?
    @State private var deleting: Cost?
    @State private var member: Member?
    @State private var removing: Member?
    @State private var settling = false
    @State private var changed = 0

    private var costs: [Cost] {
        profile.costs.sorted { $0.date != $1.date ? $0.date > $1.date : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var settlements: [Settlement] {
        profile.settlements.sorted { $0.date > $1.date }
    }

    var body: some View {
        let readOnly = isReadOnly(profile)
        let owed = balances(profile.costs, profile.settlements)
        let open = transfers(owed)
        let total = profile.costs.reduce(0) { $0 + $1.amount }
        NavigationStack {
            List {
                if readOnly {
                    Section {
                        LockedBanner(profile: profile)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if hasSplits(profile) {
                    Section {
                        ForEach(profile.members) { item in
                            BalanceRow(member: item, balance: owed[item.id] ?? 0, currency: profile.currency)
                        }
                        if !open.isEmpty {
                            Button {
                                settling = true
                            } label: {
                                Label("Settle Up", systemImage: "arrow.left.arrow.right.circle.fill")
                                    .frame(maxWidth: .infinity)
                                    .bold()
                            }
                        }
                    } header: {
                        Text("Balances")
                    } footer: {
                        if open.isEmpty {
                            Text("Everyone is settled.")
                        } else if open.count == 1 {
                            Text("One transfer settles everything.")
                        } else {
                            Text("\(open.count) transfers settle everything.")
                        }
                    }
                }
                if profile.costs.isEmpty && settlements.isEmpty && profile.members.count > 1 {
                    Section {
                        ContentUnavailableView {
                            Label("No Costs", systemImage: "person.2")
                        } description: {
                            Text("Add what someone paid for the group. Coinward works out who owes whom.")
                        } actions: {
                            Button("New Cost") {
                                form = newCost()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(readOnly)
                        }
                    }
                }
                if !profile.costs.isEmpty {
                    Section {
                        ForEach(costs) { cost in
                            Button {
                                form = cost
                            } label: {
                                CostRow(cost: cost, profile: profile)
                            }
                            .tint(Color.primary)
                            .disabled(readOnly)
                            .swipeActions {
                                if !readOnly {
                                    Button {
                                        deleting = cost
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(Color.red)
                                }
                            }
                            .contextMenu {
                                if !readOnly {
                                    Button {
                                        form = cost
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        deleting = cost
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text("Costs")
                            Spacer()
                            Text(verbatim: formatCents(total, currency: profile.currency))
                                .monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if !settlements.isEmpty {
                    Section {
                        ForEach(settlements) { item in
                            SettlementRow(settlement: item, profile: profile)
                                .swipeActions {
                                    if !readOnly {
                                        Button {
                                            if store.update(profile.id, { $0.settlements.removeAll { $0.id == item.id } }) {
                                                changed += 1
                                            }
                                        } label: {
                                            Label("Undo", systemImage: "arrow.uturn.backward")
                                        }
                                        .tint(Color.warning)
                                    }
                                }
                        }
                    } header: {
                        Text("Paid Back")
                    } footer: {
                        Text("Swipe to undo a transfer that was marked as paid by mistake.")
                    }
                }
                if profile.members.count > 1 {
                    membersSection(readOnly: readOnly)
                }
            }
            .brandBackground()
            .navigationTitle("Costs")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Cost", systemImage: "plus") {
                        form = newCost()
                    }
                    .disabled(readOnly || profile.members.count < 2)
                }
            }
            .overlay {
                if profile.costs.isEmpty && settlements.isEmpty && profile.members.count < 2 {
                    ContentUnavailableView {
                        Label("Split Costs", systemImage: "person.2")
                    } description: {
                        Text("Add the people you share costs with, like friends on a trip or your flatmates.")
                    } actions: {
                        Button("Add Member") {
                            member = Member(color: nextColor(profile.members.map(\.color)))
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(readOnly)
                    }
                }
            }
            .sheet(item: $form) { cost in
                CostForm(cost: cost, profile: profile, isNew: !profile.costs.contains(where: { $0.id == cost.id })) { saved in
                    if store.update(profile.id, { upsert(saved, in: &$0.costs) }) {
                        changed += 1
                    }
                } onDelete: {
                    remove(cost)
                }
            }
            .sheet(item: $member) { item in
                MemberForm(member: item, isNew: !profile.members.contains(where: { $0.id == item.id }), currency: profile.currency) { saved in
                    if store.update(profile.id, { saveMember(saved, in: &$0) }) {
                        changed += 1
                    }
                }
            }
            .sheet(isPresented: $settling) {
                SettleView(profileId: profile.id)
            }
            .confirmationDialog("Delete this cost?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { cost in
                Button("Delete Cost", role: .destructive) {
                    remove(cost)
                }
            } message: { _ in
                Text("The balances are worked out again without it.")
            }
            .confirmationDialog("Remove this member?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible, presenting: removing) { item in
                Button("Remove \(item.name)", role: .destructive) {
                    if store.update(profile.id, { removeMember(item.id, from: &$0) }) {
                        changed += 1
                    }
                }
            } message: { item in
                Text(verbatim: removeWarning(item, profile))
            }
            .sensoryFeedback(.success, trigger: changed)
        }
    }

    /// Every member: tap to edit, swipe to remove anyone but you, and a row to add one.
    private func membersSection(readOnly: Bool) -> some View {
        Section {
            ForEach(profile.members) { item in
                let removable = !readOnly && item.id != defaultMember(profile)?.id
                Button {
                    member = item
                } label: {
                    MemberRow(member: item, currency: profile.currency)
                }
                .tint(Color.primary)
                .disabled(readOnly)
                .swipeActions {
                    if removable {
                        Button {
                            removing = item
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(Color.red)
                    }
                }
                .contextMenu {
                    if !readOnly {
                        Button {
                            member = item
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                    }
                    if removable {
                        Button(role: .destructive) {
                            removing = item
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            Button {
                member = Member(color: nextColor(profile.members.map(\.color)))
            } label: {
                Label("Add Member", systemImage: "person.badge.plus")
            }
            .disabled(readOnly)
        } header: {
            Text("Members")
        } footer: {
            Text("You stay in the profile. To remove yourself, delete the profile.")
        }
    }

    /// A cost paid by you and shared by every member, dated today.
    private func newCost() -> Cost {
        Cost(date: isoDay(.now), paidBy: defaultMember(profile)?.id ?? UUID(), between: profile.members.map(\.id))
    }

    private func remove(_ cost: Cost) {
        if store.update(profile.id, { $0.costs.removeAll { $0.id == cost.id } }) {
            changed += 1
        }
    }
}

/// The message before a member is removed: what happens to their payments, or to their costs and transfers.
func removeWarning(_ member: Member, _ profile: Profile) -> String {
    let usage = memberUsage(member.id, profile)
    let count = usage.costs + usage.settlements
    guard count > 0 else { return tr("Payments of this member stay in the profile without a payer.") }
    return tr("Costs and transfers with \(member.name): \(count).") + " " + tr("Costs they paid and transfers with them are deleted, their share is taken out of the other costs. Balances change. This cannot be undone.")
}

/// The name of a member in a profile, "Unknown" for an id without a member.
func memberName(_ id: UUID, _ profile: Profile) -> String {
    profile.members.first { $0.id == id }?.name ?? tr("Unknown")
}

/// A member with what they get back or owe.
struct BalanceRow: View {
    let member: Member
    let balance: Int
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            Avatar(member: member)
            Text(verbatim: member.name)
            if member.isYou == true {
                YouBadge()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: formatCents(abs(balance), currency: currency))
                    .monospacedDigit()
                    .foregroundStyle(balance > 0 ? Color.incomeText : balance < 0 ? Color.overspendText : Color.secondary)
                Group {
                    if balance > 0 {
                        Text("gets back")
                    } else if balance < 0 {
                        Text("owes")
                    } else {
                        Text("settled")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A cost in a list: payer avatar, name, who paid and when, and the amount.
struct CostRow: View {
    let cost: Cost
    let profile: Profile

    var body: some View {
        HStack(spacing: 12) {
            if let payer = profile.members.first(where: { $0.id == cost.paidBy }) {
                Avatar(member: payer, size: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: cost.name)
                Text("Paid by \(memberName(cost.paidBy, profile)), \(dayName(cost.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                (cost.split == nil ? Text("Shared equally by \(sharers(cost).count)") : Text("Custom split for \(sharers(cost).count)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: formatCents(cost.amount, currency: profile.currency))
                .monospacedDigit()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A transfer that was marked as paid: who paid whom, when, and how much.
struct SettlementRow: View {
    let settlement: Settlement
    let profile: Profile

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.incomeText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(memberName(settlement.from, profile)) paid \(memberName(settlement.to, profile))")
                Text(verbatim: dayName(settlement.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: formatCents(settlement.amount, currency: profile.currency))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// A sheet to add or edit a split cost: amount, what for, who paid, when, and who shares it equally or with custom shares.
struct CostForm: View {
    let profile: Profile
    let isNew: Bool
    let onSave: (Cost) -> Void
    let onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var draft: CostDraft
    @State private var original: CostDraft
    @State private var deleting = false

    init(cost: Cost, profile: Profile, isNew: Bool, onSave: @escaping (Cost) -> Void, onDelete: (() -> Void)? = nil) {
        self.profile = profile
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
        _draft = State(initialValue: CostDraft(cost))
        _original = State(initialValue: CostDraft(cost))
    }

    var body: some View {
        let cost = draft.cost
        let errors = costErrors(cost)
        let shown = draft == original && isNew ? [] : errors
        let equal = shares(Cost(amount: cost.amount, between: cost.between))
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        AmountInput(title: "Amount", text: $draft.amount)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .focused($focused)
                        Text(verbatim: currencySymbol(profile.currency))
                            .font(.system(.title, design: .rounded, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, 4)
                } footer: {
                    ErrorText(errors: shown.filter { $0 == .noAmount || $0 == .badDate })
                }
                Section {
                    TextField("What for?", text: $draft.name)
                        .textInputAutocapitalization(.sentences)
                    Picker("Paid by", selection: $draft.paidBy) {
                        ForEach(profile.members) { member in
                            Label {
                                Text(verbatim: member.name)
                            } icon: {
                                Image(systemName: "circle.fill")
                                    .foregroundStyle(memberColor(member.color))
                            }
                            .tag(member.id)
                        }
                    }
                    DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                }
                Section {
                    Picker("Split", selection: $draft.custom) {
                        Text("Equally").tag(false)
                        Text("Custom").tag(true)
                    }
                    .pickerStyle(.segmented)
                    ForEach(profile.members) { member in
                        shareRow(member, equal: equal[member.id] ?? 0)
                    }
                } header: {
                    Text("Shared Between")
                } footer: {
                    splitFooter(shown)
                }
                if !isNew, onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            deleting = true
                        } label: {
                            Label("Delete Cost", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(isNew ? Text("New Cost") : Text("Edit Cost"))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled(draft != original)
            .onChange(of: draft.custom) { _, custom in
                if custom {
                    fillShares()
                }
            }
            .sensoryFeedback(.selection, trigger: draft.between)
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(cost)
                        dismiss()
                    }
                    .disabled(!errors.isEmpty)
                }
            }
            .confirmationDialog("Delete this cost?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete Cost", role: .destructive) {
                    onDelete?()
                    dismiss()
                }
            } message: {
                Text("The balances are worked out again without it.")
            }
            .onAppear {
                if isNew {
                    focused = true
                }
            }
        }
    }

    private func shareRow(_ member: Member, equal: Int) -> some View {
        let selected = draft.between.contains(member.id)
        return HStack(spacing: 12) {
            Button {
                toggle(member.id)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    Avatar(member: member, size: 28)
                    Text(verbatim: member.name)
                        .foregroundStyle(Color.primary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: member.name))
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityHint(Text("Shares this cost"))
            Spacer()
            if selected {
                if draft.custom {
                    AmountInput(title: "Amount", text: Binding(get: { draft.customShares[member.id] ?? "" }, set: { draft.customShares[member.id] = $0 }))
                        .frame(maxWidth: 110)
                        .accessibilityLabel(Text("Share of \(member.name)"))
                    Text(verbatim: currencySymbol(profile.currency))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                } else {
                    Text(verbatim: formatCents(equal, currency: profile.currency))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
    }

    @ViewBuilder
    private func splitFooter(_ shown: [FormError]) -> some View {
        let problems = shown.filter { $0 == .noSharers || $0 == .badAmount }
        if !problems.isEmpty {
            ErrorText(errors: problems)
        } else if draft.custom {
            let rest = draft.unassigned
            if rest > 0 {
                Text("\(formatCents(rest, currency: profile.currency)) left to assign")
                    .foregroundStyle(Color.overspendText)
            } else if rest < 0 {
                Text("\(formatCents(-rest, currency: profile.currency)) more than the amount")
                    .foregroundStyle(Color.overspendText)
            } else {
                Text("The shares add up to the amount.")
            }
        } else {
            Text("Everyone pays the same. Cents that do not divide evenly go to the first members.")
        }
    }

    /// Adds or removes a member from the cost and keeps the members in profile order.
    private func toggle(_ id: UUID) {
        var chosen = Set(draft.between)
        if chosen.contains(id) {
            chosen.remove(id)
        } else {
            chosen.insert(id)
        }
        draft.between = profile.members.map(\.id).filter { chosen.contains($0) }
        if draft.custom {
            fillShares()
        }
    }

    /// Fills the empty custom shares with the equal split, so switching to custom starts from a valid split.
    private func fillShares() {
        let equal = shares(Cost(amount: parseCents(draft.amount) ?? 0, between: draft.between))
        if draft.between.allSatisfy({ isBlank(draft.customShares[$0] ?? "") }) {
            for id in draft.between {
                draft.customShares[id] = centsText(equal[id] ?? 0)
            }
        }
    }
}
