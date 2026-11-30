import SwiftUI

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

/// A text field for an amount with the currency symbol behind it.
struct AmountField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    let currency: String

    var body: some View {
        HStack {
            TextField(title, text: $text)
                .keyboardType(.decimalPad)
            Text(verbatim: currencySymbol(currency))
                .foregroundStyle(.secondary)
        }
    }
}

/// A coloured circle with the member's initials.
struct Avatar: View {
    let member: Member
    var size: CGFloat = 32

    var body: some View {
        Circle()
            .fill(memberColor(member.color).gradient)
            .frame(width: size, height: size)
            .overlay {
                Text(verbatim: initials(member.name))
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
                        .fill(memberColor(color).gradient)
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

/// A category text field with a menu of the categories already used in the profile.
struct CategoryField: View {
    @Binding var text: String
    let suggestions: [String]

    var body: some View {
        HStack {
            TextField("Category (optional)", text: $text)
                .textInputAutocapitalization(.words)
            if !suggestions.isEmpty {
                Menu {
                    ForEach(suggestions, id: \.self) { item in
                        Button(item) {
                            text = item
                        }
                    }
                } label: {
                    Image(systemName: "tag")
                }
                .accessibilityLabel(Text("Choose Category"))
            }
        }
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
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("Read-only")
                    .font(.headline)
                Text("This profile ended on \(longDayName(profile.expires ?? "")). Unlock it to make changes.")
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
        .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 16))
        .confirmationDialog("Unlock this profile?", isPresented: $asking, titleVisibility: .visible) {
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
            Text("Remove the end date for good or give the profile more time.")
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
