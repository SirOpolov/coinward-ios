import SwiftUI
import Combine
import GlassCore

/// A "YYYY-MM" month chosen with a month menu and a year menu.
struct MonthField: View {
    let title: LocalizedStringKey
    @Binding var value: String

    private var parts: (year: Int, month: Int) {
        yearMonth(value) ?? yearMonth(isoMonth(.now)) ?? (year: 2026, month: 1)
    }

    private var years: [Int] {
        let now = yearMonth(isoMonth(.now))?.year ?? 2026
        return Array(min(parts.year, now - 10)...max(parts.year, now + 10))
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                Picker(title, selection: Binding(get: { parts.month }, set: { value = ym(year: parts.year, month: $0) })) {
                    ForEach(1...12, id: \.self) { number in
                        Text(shortMonthName(number)).tag(number)
                    }
                }
                Picker(title, selection: Binding(get: { parts.year }, set: { value = ym(year: $0, month: parts.month) })) {
                    ForEach(years, id: \.self) { number in
                        Text(verbatim: String(number)).tag(number)
                    }
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
        }
    }
}

/// A text field for an amount on the decimal pad, typed as written: "12" is 12,00 and "12,5" is 12,50. `text` holds
/// the amount as `parseCents` reads it and is shown with the decimal separator of the app language. Outside of
/// editing it shows two decimals, so "12" reads "12,00" once the field is left. Only the display changes.
struct AmountInput: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var prompt = Text(verbatim: "0")
    @FocusState private var editing: Bool

    var body: some View {
        TextField(title, text: Binding(get: { editing ? typedAmount(text) : completedAmount(text) }, set: { text = typedAmount($0) }), prompt: prompt)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .focused($editing)
    }
}

/// An `AmountInput` with the currency symbol behind it.
struct AmountField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    let currency: String

    var body: some View {
        HStack {
            AmountInput(title: title, text: $text, prompt: Text(title))
            Text(verbatim: currencySymbol(currency))
                .foregroundStyle(.secondary)
        }
    }
}

/// A coloured circle with the initials of the member's shown name.
struct Avatar: View {
    let member: Member
    var size: CGFloat = 32
    @Environment(Store.self) private var store

    var body: some View {
        Circle()
            .fill(memberColor(member.color))
            .frame(width: size, height: size)
            .overlay {
                Text(verbatim: initials(memberDisplayName(member, username: store.account.username)))
                    .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Red error lines for a form section footer. Shows nothing when `errors` is empty.
struct ErrorText: View {
    let errors: [FormError]

    var body: some View {
        if !errors.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(errors, id: \.self) { error in
                    Label(error.message, systemImage: "exclamationmark.circle")
                }
            }
            .foregroundStyle(Color.overspendText)
        }
    }
}

/// The member colours as a row of circles, the selected one with a checkmark.
struct ColorPalette: View {
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
            ForEach(memberColors, id: \.self) { color in
                let selected = selection == color
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(memberColor(color))
                        .frame(width: 34, height: 34)
                        .overlay {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.footnote.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(4)
                        .overlay {
                            Circle()
                                .strokeBorder(selected ? memberColor(color) : Color.clear, lineWidth: 2)
                        }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: colorName(color)))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A category text field with tappable suggestions below it: the categories already used, most used first,
/// narrowed down to the ones matching what is typed.
struct CategoryField: View {
    @Binding var text: String
    let suggestions: [String]

    var body: some View {
        let matches = Array(matchingCategories(text, suggestions).prefix(8))
        VStack(alignment: .leading, spacing: 10) {
            TextField("Category (optional)", text: $text)
                .textInputAutocapitalization(.words)
            if !matches.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(matches, id: \.self) { item in
                            Button {
                                text = item
                            } label: {
                                Label(item, systemImage: "tag")
                                    .font(.subheadline)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .accessibilityHint(Text("Uses this category"))
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.vertical, matches.isEmpty ? 0 : 4)
    }
}

/// The avatars of up to four members, overlapping.
struct AvatarStack: View {
    let members: [Member]
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(members.prefix(4)) { member in
                Avatar(member: member, size: size)
                    .overlay {
                        Circle()
                            .stroke(Color(uiColor: .systemBackground), lineWidth: 1.5)
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A small label that marks the member who uses this iPhone.
struct YouBadge: View {
    var body: some View {
        Text("You")
            .font(.caption.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(.tint)
            .background(.tint.opacity(0.15), in: .capsule)
    }
}

/// A banner for a profile after its end date: it is read-only until it is unlocked by removing or extending the date.
struct LockedBanner: View {
    let profile: Profile
    @Environment(Store.self) private var store
    @State private var asking = false
    @State private var unlocked = 0

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.title3)
                .foregroundStyle(Color.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("Read-only")
                    .font(.headline)
                Text("This space ended on \(longDayName(profile.expires ?? "")). Unlock it to make changes.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Unlock") {
                    asking = true
                }
                .buttonStyle(.bordered)
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.warning.opacity(0.14), in: .rect(cornerRadius: 16))
        .confirmationDialog("Unlock this space?", isPresented: $asking, titleVisibility: .visible) {
            Button("Remove End Date") {
                unlock(nil)
            }
            Button("Extend by 7 Days") {
                unlock(addDays(isoDay(.now), 7))
            }
            Button("Extend by 30 Days") {
                unlock(addDays(isoDay(.now), 30))
            }
        } message: {
            Text("Remove the end date for good or give the space more time.")
        }
        .sensoryFeedback(.success, trigger: unlocked)
    }

    private func unlock(_ day: String?) {
        store.unlock(profile.id, until: day)
        unlocked += 1
    }
}

/// True when the profile is past its end date today and must not be changed.
func isReadOnly(_ profile: Profile) -> Bool {
    isLocked(profile, today: isoDay(.now))
}

extension View {
    /// Exactly one button above the keyboard: the hide keyboard symbol. It hides the keyboard of whichever field is
    /// focused and never saves or closes anything.
    func keyboardDismiss() -> some View {
        modifier(KeyboardDismiss())
    }
}

/// Shows the hide keyboard button at the bottom edge while the keyboard is open. The bottom safe area follows the
/// keyboard, so the button floats right above it.
struct KeyboardDismiss: ViewModifier {
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if visible {
                    HStack {
                        Spacer()
                        Button("Hide Keyboard", systemImage: "keyboard.chevron.compact.down") {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                visible = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                visible = false
            }
    }
}

/// A settings row label with a white symbol on a coloured rounded square, like the iOS Settings app.
struct SettingsLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    let color: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 29, height: 29)
                .background(color, in: .rect(cornerRadius: 7))
        }
    }
}

/// True while `item` holds the record with `id`, so a dialog on that record's row opens anchored at the row.
/// Closing the dialog clears `item`.
func isShowing<T: Identifiable>(_ item: Binding<T?>, _ id: T.ID) -> Binding<Bool> {
    Binding(get: { item.wrappedValue?.id == id }, set: { if !$0 { item.wrappedValue = nil } })
}

/// A user's name as `memberTitle` shows it, with the account username for you.
struct MemberName: View {
    let member: Member
    @Environment(Store.self) private var store

    var body: some View {
        Text(verbatim: memberTitle(member, username: store.account.username))
    }
}
