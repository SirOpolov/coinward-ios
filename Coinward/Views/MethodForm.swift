import SwiftUI
import GlassCore

/// A payment method in a list: its symbol, name and username, IBAN or text.
struct MethodRow: View {
    let method: PayMethod

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: methodIcon(method.kind))
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: methodName(method))
                Text(verbatim: methodDetail(method))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A sheet to add or edit a way a member can be paid: PayPal, a bank account, Revolut, Wise, a payment link or
/// something else like cash.
struct MethodForm: View {
    let isNew: Bool
    let onSave: (PayMethod) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var method: PayMethod
    @State private var original: PayMethod

    init(method: PayMethod, isNew: Bool, onSave: @escaping (PayMethod) -> Void) {
        self.isNew = isNew
        self.onSave = onSave
        _method = State(initialValue: method)
        _original = State(initialValue: method)
    }

    private var name: Binding<String> {
        Binding(get: { method.name ?? "" }, set: { method.name = $0 })
    }

    private var bic: Binding<String> {
        Binding(get: { method.bic ?? "" }, set: { method.bic = $0 })
    }

    var body: some View {
        let result = cleanMethod(method)
        let errors = methodErrors(result)
        let touched = method != original
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $method.kind) {
                        ForEach(PayMethod.Kind.allCases, id: \.self) { kind in
                            Label(methodTitle(kind), systemImage: methodIcon(kind))
                                .tag(kind)
                        }
                    }
                }
                Section {
                    fields
                } footer: {
                    if touched || !isNew, !errors.isEmpty {
                        ErrorText(errors: errors)
                    } else {
                        hint
                    }
                }
            }
            .navigationTitle(isNew ? Text("New Payment Method") : Text("Edit Payment Method"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(touched)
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

    @ViewBuilder
    private var fields: some View {
        switch method.kind {
        case .paypal, .revolut, .wise:
            HStack(spacing: 2) {
                Text(verbatim: method.kind == .paypal ? "paypal.me/" : method.kind == .revolut ? "revolut.me/" : "wise.com/pay/me/")
                    .foregroundStyle(.secondary)
                TextField("Username", text: $method.value)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        case .sepa:
            TextField("Account holder", text: name)
                .textInputAutocapitalization(.words)
                .textContentType(.name)
            TextField("IBAN", text: $method.value)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.body.monospaced())
            TextField("BIC (optional)", text: bic)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.body.monospaced())
        case .link:
            TextField("Label (optional)", text: name)
                .textInputAutocapitalization(.words)
            TextField("Link", text: $method.value, prompt: Text(verbatim: "https://"))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .manual:
            TextField("How to pay", text: $method.value, prompt: Text("Cash"))
                .textInputAutocapitalization(.sentences)
        }
    }

    private var hint: Text {
        switch method.kind {
        case .paypal: Text("The link fills in the amount.")
        case .revolut, .wise: Text("Opens the profile. The amount is copied for you to paste.")
        case .sepa: Text("Shows a QR code that banking apps scan, with name, IBAN and amount filled in. Euro only.")
        case .link: Text("Opens the link. The amount is copied for you to paste.")
        case .manual: Text("For cash or anything else. Mark it as paid by hand.")
        }
    }
}
