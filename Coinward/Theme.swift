import SwiftUI
import UIKit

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

/// A colour for light and dark mode as "#RRGGBB" strings.
struct Shade: Equatable {
    let light: String
    let dark: String

    var color: Color {
        let lightColor = uiColor(light)
        let darkColor = uiColor(dark)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }
}

/// The colour of "#RRGGBB" or "RRGGBB", nil for anything else.
func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
    let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
    guard clean.count == 6, let value = Int(clean, radix: 16) else { return nil }
    return (Double((value >> 16) & 255) / 255, Double((value >> 8) & 255) / 255, Double(value & 255) / 255)
}

/// The UIKit colour of "#RRGGBB", black for anything else.
func uiColor(_ hex: String) -> UIColor {
    let value = rgb(hex) ?? (0, 0, 0)
    return UIColor(red: value.red, green: value.green, blue: value.blue, alpha: 1)
}

/// The contrast ratio of two "#RRGGBB" colours after WCAG 2.2, from 1 to 21.
func contrastRatio(_ first: String, _ second: String) -> Double {
    func luminance(_ hex: String) -> Double {
        let value = rgb(hex) ?? (0, 0, 0)
        let channel = { (part: Double) in part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(value.red) + 0.7152 * channel(value.green) + 0.0722 * channel(value.blue)
    }
    let a = luminance(first)
    let b = luminance(second)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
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
    static let card = cardShade.color
    /// The background behind every list: the `canvas` token, a faint violet grey in light mode, almost black in dark.
    static let appBackground = appBackgroundShade.color
    /// The deep violet ground of the welcome screen and the tour, the same in light and dark mode.
    static let brandGround = Shade(light: brandGroundHex, dark: brandGroundHex).color
}

/// The background behind every list in light and dark mode.
let appBackgroundShade = Shade(light: "#F6F5FA", dark: "#0F0D15")

/// Violet 950, the flat ground of the welcome screen, the tour and the app icon. White text sits on it.
let brandGroundHex = "#2E1065"

extension View {
    /// The Coinward background behind a list or form instead of the system grey.
    func brandBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.appBackground)
    }
}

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

/// The accent of Coinward: violet 600, a light violet in dark mode. It marks the primary action, the selected tab and
/// switches that are on, nothing else. It cannot be changed.
let brandAccentShade = Shade(light: "#7C3AED", dark: "#A07CF8")

/// The fixed accent of Coinward as a colour.
let brandAccent = brandAccentShade.color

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
