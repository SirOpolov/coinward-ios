import SwiftUI
import GlassUI

/// One space: name, currency, carry, temporary dates and actions. Editable inline, saved on Done.
struct ProfileDetailView: View {
    let profileId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Profile?
    @State private var ends = false
    @State private var startDate = Date.now
    @State private var endDate = Date.now
    @State private var limit = ""
    @State private var deleting = false
    @State private var changed = 0

    var body: some View {
        if let profile = store.profile(profileId) {
            content(profile)
                .onAppear { load(profile) }
        } else {
            ContentUnavailableView("Space not found", systemImage: "person.2")
        }
    }

    private func load(_ profile: Profile) {
        guard draft == nil else { return }
        draft = profile
        ends = profile.expires != nil
        startDate = profile.starts.flatMap { parseDay($0) } ?? Calendar(identifier: .gregorian).startOfDay(for: .now)
        endDate = profile.expires.flatMap { parseDay($0) } ?? addDays(isoDay(.now), 30).flatMap { parseDay($0) } ?? .now
        limit = (profile.limit ?? 0) > 0 ? centsText(profile.limit ?? 0) : ""
    }

    private func result(_ d: Profile) -> Profile {
        var saved = d
        saved.name = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.expires = ends ? isoDay(endDate) : nil
        saved.starts = ends ? isoDay(startDate) : nil
        let cents = isBlank(limit) ? 0 : parseCents(limit) ?? -1
        saved.limit = ends && cents != 0 ? cents : nil
        return saved
    }

    private func content(_ profile: Profile) -> some View {
        let readOnly = isReadOnly(profile)
        return Form {
            if readOnly {
                Section {
                    LockedBanner(profile: profile)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if let d = Binding($draft) {
                let saved = result(d.wrappedValue)
                let errors = profileErrors(saved)
                Section {
                    TextField("Name", text: d.name, prompt: Text("Personal"))
                        .textInputAutocapitalization(.words)
                        .disabled(readOnly)
                } footer: {
                    ErrorText(messages(errors))
                }
                Section {
                    Picker("Currency", selection: d.currency) {
                        Text(verbatim: "EUR").tag("EUR")
                        Text(verbatim: "USD").tag("USD")
                    }
                    .disabled(readOnly)
                } footer: {
                    Text("Amounts stay as they are, nothing is converted.")
                }
                Section {
                    Toggle("Manual carry", isOn: Binding(get: { d.wrappedValue.manualCarry == true }, set: { d.wrappedValue.manualCarry = $0 ? true : nil }))
                        .disabled(readOnly)
                } footer: {
                    Text("Carry starts at zero each month. Set it yourself when you know what you have.")
                }
                if profile.isPersonal != true {
                    Section {
                        Toggle("Count in my personal space", isOn: Binding(get: { d.wrappedValue.isCounted != false }, set: { d.wrappedValue.isCounted = $0 ? nil : false }))
                            .disabled(readOnly)
                    } footer: {
                        Text("Your share of costs and what you paid here count in your personal space.")
                    }
                    Section {
                        Toggle("Temporary", isOn: $ends.animation())
                            .disabled(readOnly)
                        if ends {
                            DatePicker("Starts on", selection: $startDate, displayedComponents: .date)
                                .disabled(readOnly)
                            DatePicker("Ends on", selection: $endDate, in: max(startDate, Calendar(identifier: .gregorian).startOfDay(for: .now))..., displayedComponents: .date)
                                .disabled(readOnly)
                            AmountField("Spending limit", text: $limit, currency: d.wrappedValue.currency)
                                .disabled(readOnly)
                        }
                    } footer: {
                        Text("After its last day the space is read-only, like a finished trip. You can unlock it anytime. The limit counts expenses and shared costs from the first to the last day.")
                    }
                }
            }
            Section {
                if profile.id != store.active?.id {
                    Button {
                        store.activeId = profile.id
                        changed += 1
                    } label: {
                        Label("Use this space", systemImage: "checkmark.circle")
                    }
                }
                if profile.isPersonal != true {
                    Button {
                        store.makePersonal(profile.id)
                        changed += 1
                    } label: {
                        Label("Make Personal", systemImage: "person.crop.circle")
                    }
                }
            } footer: {
                if profile.isPersonal == true {
                    Text("Your personal space never ends and can't be deleted.")
                }
            }
            if profile.isPersonal != true {
                Section {
                    Button(role: .destructive) {
                        deleting = true
                    } label: {
                        Label("Delete Space", systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle(profile.name)
        .keyboardDismiss()
        .toolbar {
            if !readOnly, let d = draft {
                ToolbarItem(placement: .confirmationAction) {
                    let saved = result(d)
                    Button("Done") {
                        let done = store.update(profile.id) { copy in
                            copy.name = saved.name
                            copy.currency = saved.currency
                            copy.expires = saved.expires
                            copy.starts = saved.starts
                            copy.limit = saved.limit
                            copy.isCounted = saved.isCounted
                            copy.manualCarry = saved.manualCarry
                        }
                        if done { changed += 1 }
                        dismiss()
                    }
                    .disabled(!profileErrors(saved).isEmpty)
                }
            }
        }
        .confirmationDialog("Delete this space?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete \(profile.name)", role: .destructive) {
                dismiss()
                store.delete(profile.id)
            }
        } message: {
            Text("Its members, plans and payments are deleted from this iPhone. This cannot be undone.")
        }
        .sensoryFeedback(.success, trigger: changed)
    }
}

/// A member in a list: avatar, name and the "You" marker.
struct MemberRow: View {
    let member: Member

    var body: some View {
        HStack(spacing: 12) {
            Avatar(member: member)
            HStack(spacing: 6) {
                MemberName(member: member)
                if member.isYou == true {
                    YouBadge()
                }
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Name, colour, "You" marker and payment methods of a member.
struct MemberForm: View {
    let isNew: Bool
    let onSave: (Member) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var member: Member
    @State private var method: PayMethod?
    @State private var touched = false

    init(member: Member, isNew: Bool, onSave: @escaping (Member) -> Void) {
        self.isNew = isNew
        self.onSave = onSave
        _member = State(initialValue: member)
    }

    private var result: Member {
        var saved = member
        saved.name = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return saved
    }

    var body: some View {
        let saved = result
        let errors = memberErrors(saved)
        let shown = touched || !isNew ? errors : []
        NavigationStack {
            Form {
                Section {
                    Avatar(member: saved, size: 72)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                Section {
                    TextField("Name", text: $member.name)
                        .textInputAutocapitalization(.words)
                    Toggle("Count toward My Space", isOn: Binding(get: { member.isYou == true }, set: { member.isYou = $0 ? true : nil }))
                } footer: {
                    if shown.contains(.noName) {
                        ErrorText(messages([.noName]))
                    } else {
                        Text("This user is you: your share of costs and what you pay here count in your personal space.")
                    }
                }
                Section("Color") {
                    ColorPalette(selection: $member.color)
                }
                Section {
                    Toggle("Counts in the overview", isOn: Binding(get: { member.inOverview != false }, set: { member.inOverview = $0 ? nil : false }))
                } footer: {
                    Text("When off, their plan entries and payments are left out of the overview, the months and the exports of this space.")
                }
                Section {
                    ForEach(member.methods ?? []) { item in
                        Button {
                            method = item
                        } label: {
                            MethodRow(method: item)
                        }
                        .tint(Color.primary)
                    }
                    .onDelete { offsets in
                        var list = member.methods ?? []
                        list.remove(atOffsets: offsets)
                        member.methods = list.isEmpty ? nil : list
                    }
                    Button {
                        method = PayMethod(kind: .paypal)
                    } label: {
                        Label("Add Payment Method", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Payment Methods")
                } footer: {
                    Text("Shown when someone settles up with this member.")
                }
            }
            .navigationTitle(isNew ? Text("New Member") : Text("Edit Member"))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled(touched)
            .onChange(of: member) {
                touched = true
            }
            .sheet(item: $method) { item in
                MethodForm(method: item, isNew: !(member.methods ?? []).contains(where: { $0.id == item.id })) { saved in
                    var list = member.methods ?? []
                    upsert(saved, in: &list)
                    member.methods = list
                }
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
                        onSave(saved)
                        dismiss()
                    }
                    .disabled(!errors.isEmpty)
                }
            }
        }
    }
}
