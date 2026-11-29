import SwiftUI
import SwiftData

struct ProfilesView: View {
    @AppStorage("activeProfileId") private var activeProfileId: String = ""
    @Environment(\.modelContext) private var context
    @Query private var profiles: [Profile]
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(profiles, id: \.id) { profile in
                    NavigationLink(value: profile) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(profile.name)
                                    .font(.headline)
                                Text("\(profile.members.count) member\(profile.members.count == 1 ? "" : "s") - \(profile.currency)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if profile.id.uuidString == activeProfileId {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.accentColor)
                            }
                        }
                    }
                    .swipeActions {
                        if profile.id.uuidString != activeProfileId {
                            Button(role: .destructive) {
                                context.delete(profile)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        Button {
                            activeProfileId = profile.id.uuidString
                        } label: {
                            Label("Activate", systemImage: "checkmark")
                        }
                        .tint(.accentColor)
                    }
                }
            }
            .navigationTitle("Profiles")
            .navigationDestination(for: Profile.self) { profile in
                ProfileDetailView(profile: profile)
            }
            .toolbar {
                Button { showingAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddProfileView()
            }
        }
    }
}

struct AddProfileView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("activeProfileId") private var activeProfileId: String = ""
    @State private var name = ""
    @State private var currency = "EUR"
    @State private var memberName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    TextField("Name", text: $name)
                    Picker("Currency", selection: $currency) {
                        Text("EUR").tag("EUR")
                        Text("USD").tag("USD")
                    }
                }
                Section("Your Name") {
                    TextField("Name", text: $memberName)
                }
            }
            .navigationTitle("New Profile")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let profile = Profile(name: name.isEmpty ? "Personal" : name, currency: currency)
                        let member = Member(name: memberName.isEmpty ? "You" : memberName, color: "blue")
                        profile.members.append(member)
                        context.insert(profile)
                        activeProfileId = profile.id.uuidString
                        dismiss()
                    }
                }
            }
        }
    }
}
