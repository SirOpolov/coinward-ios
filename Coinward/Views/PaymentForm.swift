import SwiftUI
import GlassUI
import GlassCalendar

/// A payment while it is being typed: the amount as text, the date as a `Date`, the repeat options as switches.
struct PaymentDraft: Equatable {
    var id = UUID()
    var name = ""
    var amount = ""
    var date = Date.now
    var memberId: UUID?
    var category = ""
    var repeats = false
    var every = 1
    var hasEnd = false
    var end = isoMonth(.now)
    var incoming = false
    var skips: [String]?
}

extension PaymentDraft {
    /// The draft of a stored payment.
    init(_ payment: Payment) {
        let date = parseDay(payment.date) ?? .now
        self.init(
            id: payment.id,
            name: payment.name,
            amount: payment.amount == 0 ? "" : centsText(payment.amount),
            date: date,
            memberId: payment.memberId,
            category: payment.category ?? "",
            repeats: payment.every != nil,
            every: max(payment.every ?? 1, 1),
            hasEnd: payment.end != nil,
            end: payment.end ?? isoMonth(date),
            incoming: payment.isIncoming == true,
            skips: payment.skips
        )
    }

    /// True while nothing was typed: no name, amount or category and no repeat.
    var isUntouched: Bool {
        name.isEmpty && amount.isEmpty && category.isEmpty && !repeats
    }

    /// The payment the draft describes. Without a name it is named after its category, or "Expense" or "Money in".
    /// Text that is no amount gives 0 cents, which `paymentErrors` rejects.
    var payment: Payment {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        return Payment(
            id: id,
            name: cleanName.isEmpty ? (cleanCategory.isEmpty ? (incoming ? tr("Money in") : tr("Expense")) : cleanCategory) : cleanName,
            amount: parseCents(amount) ?? 0,
            date: isoDay(date),
            every: repeats ? every : nil,
            end: repeats && hasEnd ? end : nil,
            memberId: memberId,
            category: cleanCategory.isEmpty ? nil : cleanCategory,
            isIncoming: incoming ? true : nil,
            skips: repeats ? skips : nil
        )
    }
}

/// "Every month" or "Every 3 months".
func intervalText(_ every: Int) -> String {
    every == 1 ? tr("Every month") : tr("Every \(every) months")
}

/// The form sections of a payment: money out or in, a big amount, name and category, payer, date and repeat options.
struct PaymentFields: View {
    @Binding var draft: PaymentDraft
    let profile: Profile
    var amountFocus: FocusState<Bool>.Binding
    let errors: [FormError]
    var allowsRepeat = true
    @Environment(Store.self) private var store

    var body: some View {
        Section {
            Picker("Direction", selection: $draft.incoming) {
                Text("Money out").tag(false)
                Text("Money in").tag(true)
            }
            .pickerStyle(.segmented)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                AmountInput("Amount", text: $draft.amount)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(draft.incoming ? Color.incomeText : Color.primary)
                    .focused(amountFocus)
                Text(verbatim: currencySymbol(profile.currency))
                    .font(.system(.title, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
        } footer: {
            ErrorText(messages(errors.filter { $0 == .noAmount }))
        }
        Section {
            TextField("What for?", text: $draft.name)
                .textInputAutocapitalization(.sentences)
            CategoryField(text: $draft.category, suggestions: rankedCategories(profile))
            if profile.members.count > 1 {
                Picker(draft.incoming ? LocalizedStringKey("Received by") : LocalizedStringKey("Paid by"), selection: $draft.memberId) {
                    ForEach(profile.members) { member in
                        Label {
                            Text(verbatim: memberTitle(member, username: store.account.username))
                        } icon: {
                            Image(systemName: "circle.fill")
                                .foregroundStyle(memberColor(member.color))
                        }
                        .tag(Optional(member.id))
                    }
                    Text("Nobody").tag(UUID?.none)
                }
            }
        }
        Section {
            DatePicker(selection: $draft.date, displayedComponents: .date) {
                draft.repeats ? Text("First payment") : Text("Date")
            }
            if allowsRepeat {
                Toggle("Repeats", isOn: $draft.repeats.animation())
            }
            if draft.repeats {
                Stepper(value: $draft.every, in: 1...120) {
                    Text(verbatim: intervalText(draft.every))
                }
                Toggle("Ends", isOn: $draft.hasEnd.animation())
                if draft.hasEnd {
                    MonthField("Last month", value: $draft.end)
                }
            }
        } footer: {
            let problems = errors.filter { $0 != .noAmount }
            if !problems.isEmpty {
                ErrorText(messages(problems))
            } else if draft.repeats {
                Text("Counts in every month it is due, on the same day of the month.")
            }
        }
        .onChange(of: draft.name) { _, name in
            if draft.category.isEmpty, let category = categoryFor(name, profile) {
                draft.category = category
            }
        }
        .onChange(of: draft.hasEnd) { _, hasEnd in
            let start = isoMonth(draft.date)
            if hasEnd && monthIndex(draft.end) < monthIndex(start) {
                draft.end = addMonths(start, 11)
            }
        }
    }
}

/// A sheet to add or edit a payment, with delete for stored payments. With `skipMonth` and `onSkip`, a recurring
/// payment can also be deleted from that month only.
struct PaymentForm: View {
    let profile: Profile
    let isNew: Bool
    let onSave: (Payment) -> Void
    let onDelete: (() -> Void)?
    let skipMonth: String?
    let onSkip: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var draft: PaymentDraft
    @State private var original: PaymentDraft
    @State private var deleting = false

    init(payment: Payment, profile: Profile, isNew: Bool, skipMonth: String? = nil, onSave: @escaping (Payment) -> Void, onDelete: (() -> Void)? = nil, onSkip: (() -> Void)? = nil) {
        self.profile = profile
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
        self.skipMonth = skipMonth
        self.onSkip = onSkip
        var draft = PaymentDraft(payment)
        if isNew && draft.memberId == nil {
            draft.memberId = defaultMember(profile)?.id
        }
        _draft = State(initialValue: draft)
        _original = State(initialValue: draft)
    }

    private var errors: [FormError] {
        paymentErrors(draft.payment)
    }

    private var shown: [FormError] {
        draft.amount.isEmpty && isNew ? errors.filter { $0 != .noAmount } : errors
    }

    var body: some View {
        NavigationStack {
            Form {
                PaymentFields(draft: $draft, profile: profile, amountFocus: $focused, errors: shown)
                if !isNew, onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            deleting = true
                        } label: {
                            Label("Delete Payment", systemImage: "trash")
                        }
                    } footer: {
                        if draft.repeats {
                            Text("Changes apply to every month the payment is due.")
                        }
                    }
                }
            }
            .navigationTitle(isNew ? Text("New Payment") : Text("Edit Payment"))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled(draft != original)
            .keyboardDismiss()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft.payment)
                        dismiss()
                    }
                    .disabled(!errors.isEmpty)
                }
            }
            .confirmationDialog("Delete this payment?", isPresented: $deleting, titleVisibility: .visible) {
                if original.repeats, let skipMonth, let onSkip {
                    Button("Only in \(monthName(skipMonth))", role: .destructive) {
                        onSkip()
                        dismiss()
                    }
                    Button("Every Month", role: .destructive) {
                        onDelete?()
                        dismiss()
                    }
                } else {
                    Button("Delete Payment", role: .destructive) {
                        onDelete?()
                        dismiss()
                    }
                }
            } message: {
                if original.repeats {
                    if let skipMonth, onSkip != nil {
                        Text("Remove it only from \(monthName(skipMonth)) or from every month it is due in.")
                    } else {
                        Text("It is removed from every month it is due in.")
                    }
                }
            }
            .onAppear {
                if isNew {
                    focused = true
                }
            }
        }
    }
}
