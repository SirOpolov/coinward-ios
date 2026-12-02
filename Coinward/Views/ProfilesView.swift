import SwiftUI
import GlassUI

/// Every space on this iPhone, with switching, creating and deleting. Opened from the start menu.
struct ProfilesView: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var deleting: Profile?
    @State private var switched = 0

    var body: some View {
        List {
            ForEach(store.profiles) { profile in
                let active = profile.id == store.active?.id
                NavigationLink(value: SettingsRoute.profile(profile.id)) {
                    ProfileRow(profile: profile, isActive: active)
                }
                .confirmationDialog("Delete this space?", isPresented: isShowing($deleting, profile.id), titleVisibility: .visible) {
                    Button("Delete \(profile.name)", role: .destructive) {
                        store.delete(profile.id)
                    }
                } message: {
                    Text("Its members, plans and payments are deleted from this iPhone. This cannot be undone.")
                }
                .swipeActions(edge: .leading) {
                    if !active {
                        Button {
                            use(profile)
                        } label: {
                            Label("Use", systemImage: "checkmark")
                        }
                        .tint(brandAccent)
                    }
                }
                .swipeActions(edge: .trailing) {
                    if profile.isPersonal != true {
                        Button {
                            deleting = profile
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(Color.red)
                    }
                }
                .contextMenu {
                    if !active {
                        Button {
                            use(profile)
                        } label: {
                            Label("Use", systemImage: "checkmark")
                        }
                    }
                    if profile.isPersonal != true {
                        Button(role: .destructive) {
                            deleting = profile
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .glassBackground()
        .navigationTitle("Spaces")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Space", systemImage: "plus") {
                    adding = true
                }
            }
        }
        .sheet(isPresented: $adding) {
            AddProfileView()
        }
        .sensoryFeedback(.selection, trigger: switched)
    }

    private func use(_ profile: Profile) {
        store.activeId = profile.id
        switched += 1
    }
}

/// A profile in the list: member avatars, name, a badge for the personal space, member count and currency, a
/// checkmark when it is in use.
struct ProfileRow: View {
    let profile: Profile
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            AvatarStack(members: profile.members)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: profile.name)
                        .font(.headline)
                    if profile.isPersonal == true {
                        Text("Personal")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .foregroundStyle(.tint)
                            .background(TintShapeStyle.tint.opacity(0.12), in: .rect(cornerRadius: 6))
                    }
                }
                (profile.members.count == 1 ? Text("1 member, \(profile.currency)") : Text("\(profile.members.count) members, \(profile.currency)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
                    .accessibilityLabel(Text("Active"))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A sheet that creates a profile with you as its first member and switches to it.
struct AddProfileView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var currency = defaultCurrency()

    var body: some View {
        NavigationStack {
            Form {
                ProfileFields(name: $name, currency: $currency)
            }
            .navigationTitle("New Space")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        store.create(name: profileName(name), currency: currency)
                        dismiss()
                    }
                }
            }
        }
    }
}

