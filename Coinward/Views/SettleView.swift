import SwiftUI
import UIKit
import GlassCore

/// The transfers that settle all split costs. Each opens the ways the receiver can be paid.
struct SettleView: View {
    let profileId: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Transfer] = []
    @State private var paid = 0

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let profile = store.profile(profileId) {
                    list(profile)
                } else {
                    ContentUnavailableView("Space not found", systemImage: "person.2")
                }
            }
            .navigationTitle("Settle Up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .navigationDestination(for: Transfer.self) { transfer in
                TransferView(profileId: profileId, transfer: transfer) {
                    paid += 1
                    path.removeAll()
                }
            }
            .sensoryFeedback(.success, trigger: paid)
        }
    }

    private func list(_ profile: Profile) -> some View {
        let open = openTransfers(profile)
        return List {
            if !open.isEmpty {
                Section {
                    ForEach(open) { transfer in
                        NavigationLink(value: transfer) {
                            TransferRow(transfer: transfer, profile: profile)
                        }
                    }
                } footer: {
                    Text("The fewest transfers that settle all costs. Tap one to pay it.")
                }
            }
        }
        .overlay {
            if open.isEmpty {
                ContentUnavailableView("All Settled", systemImage: "checkmark.circle", description: Text("Nobody owes anything."))
            }
        }
    }
}

/// A transfer in a list: who pays whom and how much.
struct TransferRow: View {
    let transfer: Transfer
    let profile: Profile

    var body: some View {
        HStack(spacing: 8) {
            MemberAvatar(id: transfer.from, profile: profile, size: 30)
            Image(systemName: "arrow.right")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            MemberAvatar(id: transfer.to, profile: profile, size: 30)
            Text("\(memberName(transfer.from, profile)) pays \(memberName(transfer.to, profile))")
                .padding(.leading, 4)
            Spacer()
            Text(verbatim: formatCents(transfer.amount, currency: profile.currency))
                .bold()
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(memberName(transfer.from, profile)) pays \(memberName(transfer.to, profile))"))
        .accessibilityValue(Text(verbatim: formatCents(transfer.amount, currency: profile.currency)))
    }
}

/// The avatar of a member by id, a grey question mark for an id without a member.
struct MemberAvatar: View {
    let id: UUID
    let profile: Profile
    var size: CGFloat = 32

    var body: some View {
        Avatar(member: profile.members.first { $0.id == id } ?? Member(name: "?", color: "gray"), size: size)
    }
}

/// One transfer: the amount, every way the receiver can be paid, and marking it as paid.
struct TransferView: View {
    let profileId: UUID
    let transfer: Transfer
    let onPaid: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var adding: PayMethod?
    @State private var copied = 0

    var body: some View {
        if let profile = store.profile(profileId) {
            content(profile)
        } else {
            ContentUnavailableView("Space not found", systemImage: "person.2")
        }
    }

    private func content(_ profile: Profile) -> some View {
        let receiver = memberName(transfer.to, profile)
        let methods = profile.members.first { $0.id == transfer.to }?.methods ?? []
        let readOnly = isReadOnly(profile)
        return List {
            Section {
                VStack(spacing: 12) {
                    HStack(spacing: 16) {
                        MemberAvatar(id: transfer.from, profile: profile, size: 52)
                        Image(systemName: "arrow.right")
                            .font(.title3.bold())
                            .foregroundStyle(.secondary)
                        MemberAvatar(id: transfer.to, profile: profile, size: 52)
                    }
                    .accessibilityHidden(true)
                    Text(verbatim: formatCents(transfer.amount, currency: profile.currency))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                    Text("\(memberName(transfer.from, profile)) pays \(receiver)")
                        .foregroundStyle(.secondary)
                    Button {
                        copyAmount()
                    } label: {
                        Label("Copy Amount", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)
            Section {
                ForEach(methods) { method in
                    methodRow(method, profile: profile)
                }
                if !readOnly {
                    Button {
                        adding = PayMethod(kind: .paypal)
                    } label: {
                        Label("Add Payment Method", systemImage: "plus.circle.fill")
                    }
                }
            } header: {
                Text("Pay \(receiver) with")
            } footer: {
                if methods.isEmpty {
                    Text("\(receiver) has no payment methods yet. Add one, or pay another way and mark it as paid.")
                }
            }
            Section {
                Button {
                    if store.update(profile.id, { $0.settlements.append(Settlement(from: transfer.from, to: transfer.to, amount: transfer.amount, date: isoDay(.now))) }) {
                        onPaid()
                    }
                } label: {
                    Label("Mark as Paid", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                        .bold()
                }
                .disabled(readOnly)
            } footer: {
                Text("Coinward never moves money. Mark the transfer as paid once it is done. Your budget stays the same.")
            }
        }
        .navigationTitle(receiver)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: copied)
        .sheet(item: $adding) { item in
            MethodForm(method: item, isNew: true) { saved in
                store.update(profile.id) { copy in
                    guard let index = copy.members.firstIndex(where: { $0.id == transfer.to }) else { return }
                    var list = copy.members[index].methods ?? []
                    list.append(saved)
                    copy.members[index].methods = list
                }
            }
        }
    }

    @ViewBuilder
    private func methodRow(_ method: PayMethod, profile: Profile) -> some View {
        if method.kind == .sepa {
            NavigationLink {
                BankTransferView(method: method, cents: transfer.amount, currency: profile.currency, note: profile.name)
            } label: {
                MethodRow(method: method)
            }
        } else if let url = link(method, cents: transfer.amount, currency: profile.currency, note: profile.name) {
            Button {
                if !prefillsAmount(method.kind) {
                    copyAmount()
                }
                openURL(url)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        MethodRow(method: method)
                        (prefillsAmount(method.kind) ? Text("The amount is filled in.") : Text("The amount is copied when it opens."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 40)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.forward.app")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .tint(Color.primary)
            .accessibilityHint(Text("Opens \(methodName(method))"))
        } else {
            MethodRow(method: method)
        }
    }

    private func copyAmount() {
        UIPasteboard.general.string = plainAmount(transfer.amount)
        copied += 1
    }
}

/// A bank transfer: the EPC QR code that banking apps scan, and every detail to copy by hand.
struct BankTransferView: View {
    let method: PayMethod
    let cents: Int
    let currency: String
    let note: String

    var body: some View {
        let payload = epcPayload(method, cents: cents, currency: currency, note: note)
        List {
            if let payload, let image = qrCode(payload) {
                Section {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 260)
                        .padding(20)
                        .background(Color.white, in: .rect(cornerRadius: 16))
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(Text("QR code for the bank transfer"))
                } footer: {
                    Text("Scan it in your banking app. Name, IBAN, amount and reference are filled in.")
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    Label {
                        currency == "EUR" ? Text("No QR code for this account. Check the IBAN.") : Text("QR codes for bank transfers work in euros only.")
                    } icon: {
                        Image(systemName: "qrcode")
                    }
                    .foregroundStyle(.secondary)
                }
            }
            Section {
                CopyRow(title: "Account holder", value: method.name ?? "")
                CopyRow(title: "IBAN", value: formatIBAN(method.value), copyValue: compactCode(method.value))
                if let bic = method.bic {
                    CopyRow(title: "BIC", value: bic)
                }
                CopyRow(title: "Amount", value: formatCents(cents, currency: currency), copyValue: plainAmount(cents))
                CopyRow(title: "Reference", value: note)
            }
        }
        .navigationTitle("Bank transfer")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A labelled value with a button that copies it.
struct CopyRow: View {
    let title: LocalizedStringKey
    let value: String
    var copyValue: String?
    @State private var copied = false

    var body: some View {
        LabeledContent {
            HStack(spacing: 10) {
                Text(verbatim: value)
                    .monospacedDigit()
                    .textSelection(.enabled)
                    .multilineTextAlignment(.trailing)
                Button {
                    UIPasteboard.general.string = copyValue ?? value
                    copied = true
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Copy"))
            }
        } label: {
            Text(title)
        }
        .sensoryFeedback(.success, trigger: copied)
    }
}
