import SwiftUI
import GlassUI

/// One space: name, currency, dates and limit, switching to it, making it personal and deleting it. Its users are in
/// `UsersView`.
struct ProfileDetailView: View {
    let profileId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var deleting = false
    @State private var changed = 0

    var body: some View {
        if let profile = store.profile(profileId) {
            content(profile)
        } else {
            ContentUnavailableView("Space not found", systemImage: "person.2")
        }
    }

    private func content(_ profile: Profile) -> some View {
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
                LabeledContent("Name") {
                    Text(verbatim: profile.name)
                }
                LabeledContent("Currency") {
                    Text(verbatim: profile.currency)
                }
                if let starts = profile.starts {
                    LabeledContent("Starts on") {
                        Text(verbatim: longDayName(starts))
                    }
                }
                if let expires = profile.expires {
                    LabeledContent("Ends on") {
                        Text(verbatim: longDayName(expires))
                    }
                }
                if let limit = profile.limit {
                    LabeledContent("Spending limit") {
                        Text(verbatim: formatCents(limit, currency: profile.currency))
                    }
                }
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
            } header: {
                Text("Space")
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
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit Space", systemImage: "pencil") {
                    editing = true
                }
                .disabled(readOnly)
            }
        }
        .sheet(isPresented: $editing) {
            ProfileForm(profile: profile) { saved in
                let done = store.update(profile.id) { copy in
                    copy.name = saved.name
                    copy.currency = saved.currency
                    copy.expires = saved.expires
                    copy.starts = saved.starts
                    copy.limit = saved.limit
                    copy.isCounted = saved.isCounted
                    copy.manualCarry = saved.manualCarry
                }
                if done {
                    changed += 1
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
                    Text("When off, their plan entries and payments are left out of the ring and the tiles of this space.")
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
