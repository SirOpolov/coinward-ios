import SwiftUI

/// The quickest way to log what was paid: the amount field is focused with the decimal pad open,
/// the date is today and the payer is you, so typing the amount and tapping Add is enough.
struct ExpenseView: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focused: Bool
    @State private var draft = PaymentDraft()
    @State private var last: Payment?
    @State private var added = 0

    private var errors: [FormError] {
        paymentErrors(draft.payment)
    }

    var body: some View {
        let readOnly = isReadOnly(profile)
        NavigationStack {
            Form {
                if readOnly {
                    Section {
                        LockedBanner(profile: profile)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if let last {
                    Section {
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.incomeText)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Added \(last.name)")
                                Text(verbatim: formatCents(last.amount, currency: profile.currency))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Spacer()
                            Button("Undo") {
                                undo(last)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                if !readOnly {
                    PaymentFields(draft: $draft, profile: profile, amountFocus: $focused, errors: draft.amount.isEmpty ? errors.filter { $0 != .noAmount } : errors)
                    Section {
                        Button(action: add) {
                            Label("Add Expense", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                                .bold()
                        }
                        .disabled(!errors.isEmpty)
                    }
                }
            }
            .navigationTitle("Quick Expense")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Button("Done") {
                        focused = false
                    }
                    Spacer()
                    Button("Add", action: add)
                        .bold()
                        .disabled(!errors.isEmpty || readOnly)
                }
            }
            .sensoryFeedback(.success, trigger: added)
            .onAppear {
                refresh()
                focused = !readOnly
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    refresh()
                }
            }
        }
    }

    /// Points the payer at a current member and, while nothing was typed, the date at today.
    private func refresh() {
        draft.memberId = memberOrDefault(draft.memberId, profile)
        if draft.isUntouched {
            draft.date = .now
        }
    }

    private func add() {
        draft.memberId = memberOrDefault(draft.memberId, profile)
        guard errors.isEmpty, !isReadOnly(profile) else { return }
        let payment = draft.payment
        guard store.update(profile.id, { $0.payments.append(payment) }) else { return }
        last = payment
        draft = PaymentDraft(memberId: draft.memberId)
        added += 1
    }

    private func undo(_ payment: Payment) {
        if store.update(profile.id, { $0.payments.removeAll { $0.id == payment.id } }) {
            last = nil
        }
    }
}
