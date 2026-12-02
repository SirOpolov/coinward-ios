import SwiftUI
import GlassCore

/// The users of a space with their payment methods: tap to edit, swipe to remove anyone but you, and a
/// row to add one.
struct UsersView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var member: Member?
    @State private var removing: Member?
    @State private var changed = 0

    var body: some View {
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
                        MemberRow(member: item)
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
                Text("Add incomes in the plan and assign them to a user.")
            }
        }
        .brandBackground()
        .navigationTitle("Users")
        .sheet(item: $member) { item in
            MemberForm(member: item, isNew: !profile.members.contains(where: { $0.id == item.id })) { saved in
                if store.update(profile.id, { saveMember(saved, in: &$0) }) {
                    changed += 1
                }
            }
        }
        .sensoryFeedback(.success, trigger: changed)
    }
}
