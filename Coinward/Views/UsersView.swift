import SwiftUI

/// The users of a space with their incomes and payment methods: tap to edit, swipe to remove anyone but you, and a
/// row to add one.
struct UsersView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var member: Member?
    @State private var removing: Member?
    @State private var changed = 0

    var body: some View {
        let income = profile.members.reduce(0) { $0 + totalIncome($1) }
        let readOnly = isReadOnly(profile)
        List {
            if readOnly {
                Section {
                    LockedBanner(profile: profile)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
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
                    .confirmationDialog("Remove this member?", isPresented: isShowing($removing, item.id), titleVisibility: .visible) {
                        Button("Remove \(item.name)", role: .destructive) {
                            if store.update(profile.id, { removeMember(item.id, from: &$0) }) {
                                changed += 1
                            }
                        }
                    } message: {
                        Text(verbatim: removeWarning(item, profile))
                    }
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
                        if item.isYou != true && !readOnly {
                            Button {
                                var you = item
                                you.isYou = true
                                if store.update(profile.id, { saveMember(you, in: &$0) }) {
                                    changed += 1
                                }
                            } label: {
                                Label("Count toward My Space", systemImage: "person.crop.circle.badge.checkmark")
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
                if income > 0 {
                    Text("Together \(formatCents(income, currency: profile.currency)) per month. Incomes count in every month.")
                } else {
                    Text("Incomes count in every month. Trip friends who only share costs need none.")
                }
            }
        }
        .brandBackground()
        .navigationTitle("Users")
        .sheet(item: $member) { item in
            MemberForm(member: item, isNew: !profile.members.contains(where: { $0.id == item.id }), currency: profile.currency) { saved in
                if store.update(profile.id, { saveMember(saved, in: &$0) }) {
                    changed += 1
                }
            }
        }
        .sensoryFeedback(.success, trigger: changed)
    }
}
