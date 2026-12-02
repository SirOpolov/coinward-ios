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

/// A sheet to rename a profile, change its currency and make it temporary: a first and a last day and an optional
/// spending limit for the whole time, like a trip. The personal space is never temporary.
struct ProfileForm: View {
    let onSave: (Profile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var profile: Profile
    @State private var ends: Bool
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var limit: String

    init(profile: Profile, onSave: @escaping (Profile) -> Void) {
        self.onSave = onSave
        _profile = State(initialValue: profile)
        _ends = State(initialValue: profile.expires != nil)
        _startDate = State(initialValue: profile.starts.flatMap { parseDay($0) } ?? Calendar(identifier: .gregorian).startOfDay(for: .now))
        _endDate = State(initialValue: profile.expires.flatMap { parseDay($0) } ?? addDays(isoDay(.now), 30).flatMap { parseDay($0) } ?? .now)
        _limit = State(initialValue: (profile.limit ?? 0) > 0 ? centsText(profile.limit ?? 0) : "")
    }

    private var result: Profile {
        var saved = profile
        saved.name = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.expires = ends ? isoDay(endDate) : nil
        saved.starts = ends ? isoDay(startDate) : nil
        let cents = isBlank(limit) ? 0 : parseCents(limit) ?? -1
        saved.limit = ends && cents != 0 ? cents : nil
        return saved
    }

    var body: some View {
        let errors = profileErrors(result)
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $profile.name, prompt: Text("Personal"))
                        .textInputAutocapitalization(.words)
                } footer: {
                    ErrorText(messages(errors))
                }
                Section {
                    Picker("Currency", selection: $profile.currency) {
                        Text(verbatim: "EUR").tag("EUR")
                        Text(verbatim: "USD").tag("USD")
                    }
                } footer: {
                    Text("Amounts stay as they are, nothing is converted.")
                }
                Section {
                    Toggle("Manual carry", isOn: Binding(get: { profile.manualCarry == true }, set: { profile.manualCarry = $0 ? true : nil }))
                } footer: {
                    Text("Carry starts at zero each month. Set it yourself when you know what you have.")
                }
                if profile.isPersonal != true {
                    Section {
                        Toggle("Count in my personal space", isOn: Binding(get: { profile.isCounted != false }, set: { profile.isCounted = $0 ? nil : false }))
                    } footer: {
                        Text("Your share of costs and what you paid here count in your personal space.")
                    }
                    Section {
                        Toggle("Temporary", isOn: $ends.animation())
                        if ends {
                            DatePicker("Starts on", selection: $startDate, displayedComponents: .date)
                            DatePicker("Ends on", selection: $endDate, in: max(startDate, Calendar(identifier: .gregorian).startOfDay(for: .now))..., displayedComponents: .date)
                            AmountField("Spending limit", text: $limit, currency: profile.currency)
                        }
                    } footer: {
                        Text("After its last day the space is read-only, like a finished trip. You can unlock it anytime. The limit counts expenses and shared costs from the first to the last day.")
                    }
                }
            }
            .navigationTitle("Edit Space")
            .navigationBarTitleDisplayMode(.inline)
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
