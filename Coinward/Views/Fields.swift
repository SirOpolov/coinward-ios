import SwiftUI
import Combine
import GlassUI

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

/// A user's name as `memberTitle` shows it, with the account username for you.
struct MemberName: View {
    let member: Member
    @Environment(Store.self) private var store

    var body: some View {
        Text(verbatim: memberTitle(member, username: store.account.username))
    }
}
