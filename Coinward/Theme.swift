import SwiftUI
import UIKit
import GlassUI
import GlassCore

/// Member colours in the order new members get them.
let memberColors = ["blue", "green", "orange", "purple", "pink", "teal", "indigo", "brown"]

/// The SwiftUI colour of a member colour name, grey for unknown names.
func memberColor(_ name: String) -> Color {
    switch name {
    case "blue": .blue
    case "green": .green
    case "orange": .orange
    case "purple": .purple
    case "pink": .pink
    case "teal": .teal
    case "indigo": .indigo
    case "brown": .brown
    default: .gray
    }
}

/// The localized name of a member colour.
func colorName(_ name: String) -> String {
    switch name {
    case "blue": tr("Blue")
    case "green": tr("Green")
    case "orange": tr("Orange")
    case "purple": tr("Purple")
    case "pink": tr("Pink")
    case "teal": tr("Teal")
    case "indigo": tr("Indigo")
    case "brown": tr("Brown")
    default: name
    }
}

/// The first member colour not in `used`, the first colour again when all are taken.
func nextColor(_ used: [String]) -> String {
    memberColors.first { !used.contains($0) } ?? memberColors[0]
}

/// Cards, tiles and month cells in light and dark mode, the `surface` token of the brand book.
let cardShade = Shade(light: "#FFFFFF", dark: "#1B1823")

/// The fill and text shades of every money colour. Fills go into the ring and symbols, text shades into numbers on cards.
let moneyShades: [(name: String, fill: Shade, text: Shade)] = [
    ("income", Shade(light: "#2E9E5B", dark: "#3DCB74"), Shade(light: "#1B7A43", dark: "#5DD68C")),
    ("spending", Shade(light: "#C98500", dark: "#F5B83D"), Shade(light: "#8A5A00", dark: "#FFC857")),
    ("saving", Shade(light: "#0E9384", dark: "#2DD4BF"), Shade(light: "#0B7468", dark: "#5EEAD4")),
    ("left", Shade(light: "#C9C5D3", dark: "#BDB8C9"), Shade(light: "#3E3A48", dark: "#D9D5E2")),
    ("overspend", Shade(light: "#E5484D", dark: "#FF6369"), Shade(light: "#C2272D", dark: "#FF8A8F")),
    ("carry", Shade(light: "#3B82F6", dark: "#5EA0FF"), Shade(light: "#1D5FD0", dark: "#7FB3FF")),
    ("warning", Shade(light: "#C2620A", dark: "#FFA552"), Shade(light: "#A34F00", dark: "#FFB870")),
    ("fixed", Shade(light: "#8F6200", dark: "#A87412"), Shade(light: "#6B4A00", dark: "#D9A441")),
]

/// The shades of a money colour by name.
func money(_ name: String) -> (fill: Shade, text: Shade) {
    let item = moneyShades.first { $0.name == name } ?? moneyShades[3]
    return (item.fill, item.text)
}

extension Color {
    static let income = money("income").fill.color
    static let spending = money("spending").fill.color
    static let fixedCost = money("fixed").fill.color
    static let saving = money("saving").fill.color
    static let leftOver = money("left").fill.color
    static let overspend = money("overspend").fill.color
    static let carry = money("carry").fill.color
    static let warning = money("warning").fill.color
    /// Overspend carried in from the month before: a paler red than overspend of the month itself.
    static let carriedOverspend = Shade(light: "#F2A9AB", dark: "#8E3236").color
    static let incomeText = money("income").text.color
    static let spendingText = money("spending").text.color
    static let fixedCostText = money("fixed").text.color
    static let savingText = money("saving").text.color
    static let leftText = money("left").text.color
    static let overspendText = money("overspend").text.color
    static let carryText = money("carry").text.color
    static let warningText = money("warning").text.color
    static let surface = cardShade.color
    /// The background behind every list: the `canvas` token, a faint violet grey in light mode, almost black in dark.
    static let appBackground = appBackgroundShade.color
    /// The deep violet ground of the welcome screen and the tour, the same in light and dark mode.
    static let brandGround = Shade(light: brandGroundHex, dark: brandGroundHex).color
}

/// The background behind every list in light and dark mode.
let appBackgroundShade = Shade(light: "#F6F5FA", dark: "#0F0D15")

/// Violet 950, the flat ground of the welcome screen, the tour and the app icon. White text sits on it.
let brandGroundHex = "#2E1065"

/// The tiles behind the settings symbols: violet shades and graphite for information. The same in light and dark
/// mode, so the white symbol on them always has enough contrast.
let accentShades: [(key: String, shade: Shade)] = [
    ("Violet", Shade(light: "#6D28D9", dark: "#6D28D9")),
    ("Deep", Shade(light: "#5B21B6", dark: "#5B21B6")),
    ("Grape", Shade(light: "#7C3AED", dark: "#7C3AED")),
    ("Plum", Shade(light: "#86198F", dark: "#86198F")),
    ("Iris", Shade(light: "#4338CA", dark: "#4338CA")),
    ("Night", Shade(light: "#4C1D95", dark: "#4C1D95")),
    ("Purple", Shade(light: "#6B21A8", dark: "#6B21A8")),
    ("Graphite", Shade(light: "#57534E", dark: "#57534E")),
]

/// The default accent of Coinward: near-black in light mode, white in dark mode. It marks the selected tab, switches
/// that are on and tappable text, nothing else. Filled buttons use `brandGround` when this accent is active.
let brandAccentShade = Shade(light: "#1C1B1F", dark: "#FFFFFF")

/// The default accent as a colour, for renders and swipe actions that always show the brand look.
let brandAccent = brandAccentShade.color

/// The look of Coinward for glass-skeleton: the neutral accent as default with selectable swatches, and the app
/// background behind every list, the lock screen and the privacy cover.
let coinwardBrand = Brand(name: "Coinward", accent: brandAccentShade, background: appBackgroundShade, accentPolicy: .selectable(accentSwatches))

/// The fill of filled buttons as "#RRGGBB": `brandGround` for the default accent, otherwise the accent in this mode.
func prominentFill(_ accent: Shade, isDefault: Bool, dark: Bool) -> String {
    isDefault ? brandGroundHex : (dark ? accent.dark : accent.light)
}

/// The "on" colour of switches as "#RRGGBB": the accent in this mode, or Grape violet when the accent is so light
/// that the white knob would vanish on it.
func switchTint(_ accent: Shade, dark: Bool) -> String {
    let hex = dark ? accent.dark : accent.light
    return contrastRatio(hex, "#FFFFFF") < 1.5 ? accentShades[2].shade.light : hex
}

/// Filled buttons on the accent, or on `brandGround` for the default accent, with black or white text by contrast.
struct ProminentTint: ViewModifier {
    @Environment(\.brand) private var brand
    @Environment(\.colorScheme) private var scheme
    @AppStorage(accentKey) private var accent = ""

    func body(content: Content) -> some View {
        let shade = resolvedAccent(brand, stored: accent)
        let fill = prominentFill(shade, isDefault: shade == brand.accent, dark: scheme == .dark)
        content
            .tint(Shade(fill).color)
            .foregroundStyle(Shade(contrastForeground(fill)).color)
    }
}

extension View {
    func prominentTint() -> some View {
        modifier(ProminentTint())
    }
}

/// Switches in their system look, tinted with `switchTint` so the white knob stays visible on any accent.
struct AccentToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        AccentToggle(configuration: configuration)
    }
}

/// One switch of `AccentToggleStyle`.
struct AccentToggle: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.brand) private var brand
    @Environment(\.colorScheme) private var scheme
    @AppStorage(accentKey) private var accent = ""

    var body: some View {
        Toggle(configuration)
            .tint(Shade(switchTint(resolvedAccent(brand, stored: accent), dark: scheme == .dark)).color)
    }
}

/// The app icon as a rounded square, for the welcome screen and the first tour page.
struct AppLogo: View {
    let size: CGFloat

    var body: some View {
        Image("Logo")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}
