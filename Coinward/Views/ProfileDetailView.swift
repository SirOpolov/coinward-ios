import SwiftUI

struct ProfileDetailView: View {
    let profile: Profile
    @Environment(\.modelContext) private var context
    @State private var showingAddMember = false
    @State private var editingMember: Member?

    var body: some View {
        List {
            Section("Profile") {
                LabeledContent("Name", value: profile.name)
                LabeledContent("Currency", value: profile.currency)
            }

            Section("Members") {
                ForEach(profile.members, id: \.id) { member in
                    Button {
                        editingMember = member
                    } label: {
                        HStack {
                            Circle()
                                .fill(Theme.color(for: member.color))
                                .frame(width: 32, height: 32)
                                .overlay {
                                    Text(String(member.name.prefix(1)).uppercased())
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                }
                            VStack(alignment: .leading) {
                                Text(member.name)
                                if member.income > 0 {
                                    Text(Format.cents(member.income, currency: profile.currency) + "/mo")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { offsets in
                    for index in offsets {
                        context.delete(profile.members[index])
                    }
                }
            }

            Section {
                Button { showingAddMember = true } label: {
                    Label("Add Member", systemImage: "person.badge.plus")
                }
            }
        }
        .navigationTitle(profile.name)
        .sheet(isPresented: $showingAddMember) {
            MemberFormView(profile: profile)
        }
        .sheet(item: $editingMember) { member in
            MemberFormView(profile: profile, editing: member)
        }
    }
}

struct MemberFormView: View {
    let profile: Profile
    var editing: Member?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var color: String
    @State private var incomeText: String

    init(profile: Profile, editing: Member? = nil) {
        self.profile = profile
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _color = State(initialValue: editing?.color ?? Theme.nextColor(used: profile.members.map(\.color)))
        _incomeText = State(initialValue: editing.map { Format.centsToText($0.income) } ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)

                Picker("Color", selection: $color) {
                    ForEach(Theme.memberColors, id: \.self) { c in
                        HStack {
                            Circle().fill(Theme.color(for: c)).frame(width: 16, height: 16)
                            Text(c.capitalized)
                        }
                        .tag(c)
                    }
                }

                Section("Monthly Net Income") {
                    TextField("Amount", text: $incomeText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle(editing == nil ? "New Member" : "Edit Member")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let income = Format.parseCents(incomeText) ?? 0

                        if let member = editing {
                            member.name = name
                            member.color = color
                            member.income = income
                        } else {
                            let member = Member(name: name.isEmpty ? "Member" : name, color: color, income: income)
                            member.profile = profile
                            context.insert(member)
                        }
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
