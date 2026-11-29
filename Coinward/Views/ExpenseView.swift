import SwiftUI

struct ExpenseView: View {
    let profile: Profile
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var amountText = ""
    @State private var selectedMemberId: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What did you pay for?", text: $name)
                    TextField("Amount", text: $amountText)
                        .keyboardType(.decimalPad)
                }

                if profile.members.count > 1 {
                    Section("Paid by") {
                        Picker("Member", selection: $selectedMemberId) {
                            ForEach(profile.members, id: \.id) { member in
                                HStack {
                                    Circle()
                                        .fill(Theme.color(for: member.color))
                                        .frame(width: 12, height: 12)
                                    Text(member.name)
                                }
                                .tag(Optional(member.id))
                            }
                        }
                    }
                }

                Section {
                    Button("Add Expense") {
                        guard let cents = Format.parseCents(amountText) else { return }
                        let payment = Payment(name: name, amount: cents,
                                              memberId: selectedMemberId ?? profile.members.first?.id)
                        payment.profile = profile
                        context.insert(payment)
                        name = ""
                        amountText = ""
                    }
                    .disabled(name.isEmpty || Format.parseCents(amountText) == nil)
                }
            }
            .navigationTitle("Quick Expense")
            .onAppear {
                if selectedMemberId == nil {
                    selectedMemberId = profile.members.first?.id
                }
            }
        }
    }
}
