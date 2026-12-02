import PhotosUI
import SwiftUI
import UIKit
import GlassCore
import GlassUI
import GlassExport

/// The statistics the showcase card can show, in the order they are offered.
let showcaseStats = ["saved", "plusMonths", "streak", "yearLeft"]

/// The statistics on the card when none were chosen yet.
let defaultShowcaseStats = ["saved", "plusMonths", "streak"]

/// The localized name of a showcase statistic.
func showcaseTitle(_ key: String) -> String {
    switch key {
    case "saved": tr("Saved all time")
    case "plusMonths": tr("Months in plus")
    case "streak": tr("Best plus streak")
    case "yearLeft": tr("Left this year")
    default: key
    }
}

/// The value of a showcase statistic for a profile in month `today` ("YYYY-MM").
func showcaseValue(_ key: String, _ profile: Profile, today: String) -> String {
    switch key {
    case "saved": formatCents(savedTotal(profile, upTo: today), currency: profile.currency)
    case "plusMonths": String(monthsInPlus(profile, upTo: today))
    case "streak": plusStreak(profile, upTo: today) == 1 ? tr("1 month") : tr("\(plusStreak(profile, upTo: today)) months")
    case "yearLeft": formatCents(year(profile, yearMonth(today)?.year ?? 2026).months.first { $0.month == today }?.left ?? 0, currency: profile.currency)
    default: ""
    }
}

/// A JPEG of at most 512 points on the longer side, small enough to keep in the account file. Nil for data that is no image.
func accountPhoto(_ data: Data) -> Data? {
    guard let image = UIImage(data: data) else { return nil }
    let scale = min(1, 512 / max(image.size.width, image.size.height, 1))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
        image.draw(in: CGRect(origin: .zero, size: size))
    }
    return resized.jpegData(compressionQuality: 0.8)
}

/// The account photo in a circle, or the initials on the accent colour when there is none.
struct AccountPhoto: View {
    let account: Account
    var size: CGFloat = 60
    @Environment(\.brand) private var brand
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(accentKey) private var accent = ""

    var body: some View {
        let shade = resolvedAccent(brand, stored: accent)
        let foreground = Color(uiColor: uiColor(contrastForeground(colorScheme == .dark ? shade.dark : shade.light)))
        Group {
            if let data = account.photo, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .fill(.tint)
                    .overlay {
                        if let name = account.name, !initials(name).isEmpty {
                            Text(verbatim: initials(name))
                                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                                .foregroundStyle(foreground)
                        } else {
                            Image(systemName: "person.fill")
                                .font(.system(size: size * 0.42))
                                .foregroundStyle(foreground)
                        }
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}

/// The account at the top of Settings: photo, name and username.
struct AccountRow: View {
    let account: Account

    var body: some View {
        HStack(spacing: 14) {
            AccountPhoto(account: account, size: 58)
            VStack(alignment: .leading, spacing: 3) {
                if let name = account.name, !name.isEmpty {
                    Text(verbatim: name)
                        .font(.title3.weight(.semibold))
                } else {
                    Text("Your Account")
                        .font(.title3.weight(.semibold))
                }
                if let username = account.username, !username.isEmpty {
                    Text(verbatim: "@" + username)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Name, photo and your statistics")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// A card to show off: photo, name and the chosen statistics of the active profile.
struct ShowcaseCard: View {
    let account: Account
    let profile: Profile
    let today: String

    var body: some View {
        let keys = account.stats ?? defaultShowcaseStats
        VStack(spacing: 18) {
            AccountPhoto(account: account, size: 88)
            VStack(spacing: 2) {
                Text(verbatim: (account.name ?? "").isEmpty ? profile.name : account.name ?? "")
                    .font(.title2.bold())
                if let username = account.username, !username.isEmpty {
                    Text(verbatim: "@" + username)
                        .foregroundStyle(.secondary)
                }
            }
            if !keys.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(keys, id: \.self) { key in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: showcaseTitle(key))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(verbatim: showcaseValue(key, profile, today: today))
                                .font(.title3.bold())
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.surface, in: .rect(cornerRadius: 12))
                    }
                }
            }
            Label("Coinward", systemImage: "chart.pie.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tint)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(TintShapeStyle.tint.opacity(0.12), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

/// The account: photo, name, username, contact, and the showcase card with the statistics to show on it.
struct AccountView: View {
    @Environment(Store.self) private var store
    @State private var draft = Account()
    @State private var item: PhotosPickerItem?
    @State private var card: URL?
    @State private var loaded = false

    var body: some View {
        let profile = store.active
        let today = isoMonth(.now)
        Form {
            Section {
                VStack(spacing: 12) {
                    AccountPhoto(account: draft, size: 96)
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $item, matching: .images) {
                            Label(draft.photo == nil ? LocalizedStringKey("Add Photo") : LocalizedStringKey("Change Photo"), systemImage: "photo")
                        }
                        .buttonStyle(.bordered)
                        if draft.photo != nil {
                            Button("Remove", role: .destructive) {
                                draft.photo = nil
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)
            Section {
                TextField("Name", text: text(\.name))
                    .textContentType(.name)
                TextField("Username", text: text(\.username))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Profile")
            }
            Section {
                TextField("Email", text: text(\.email))
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Phone", text: text(\.phone))
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
            } header: {
                Text("Contact")
            } footer: {
                Text("Stays on this iPhone and in your backups. Nothing is sent anywhere.")
            }
            if let profile {
                Section {
                    ShowcaseCard(account: draft, profile: profile, today: today)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text("Showcase")
                } footer: {
                    Text("Statistics of \(profile.name). Share the card as an image.")
                }
                Section {
                    ForEach(showcaseStats, id: \.self) { key in
                        Toggle(isOn: statBinding(key)) {
                            Text(verbatim: showcaseTitle(key))
                        }
                    }
                    if let card {
                        ShareLink(item: card) {
                            Label("Share Card", systemImage: "square.and.arrow.up")
                        }
                    }
                } header: {
                    Text("Show on the Card")
                }
                .task(id: [draft.stats ?? [], [draft.name ?? "", draft.username ?? "", profile.updatedAt.description]]) {
                    card = renderPNG(
                        ShowcaseCard(account: draft, profile: profile, today: today)
                            .frame(width: 360)
                            .padding(20)
                            .background(Color.white)
                            .tint(brandAccent)
                            .environment(\.colorScheme, .light),
                        name: "Coinward \(draft.name ?? profile.name)"
                    )
                }
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDismiss()
        .onAppear {
            if !loaded {
                draft = store.account
                loaded = true
            }
        }
        .onChange(of: draft) { _, new in
            store.saveAccount(new)
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                if let data = try? await new.loadTransferable(type: Data.self), let photo = accountPhoto(data) {
                    draft.photo = photo
                }
                item = nil
            }
        }
    }

    /// A text binding to an optional account field: empty text stores nil.
    private func text(_ path: WritableKeyPath<Account, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: path] ?? "" }, set: { draft[keyPath: path] = $0.isEmpty ? nil : $0 })
    }

    /// Whether a statistic is on the card. Turning one on adds it at the end.
    private func statBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { (draft.stats ?? defaultShowcaseStats).contains(key) }, set: { on in
            var keys = draft.stats ?? defaultShowcaseStats
            keys.removeAll { $0 == key }
            if on {
                keys.append(key)
            }
            draft.stats = keys
        })
    }
}
