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

/// Cards, tiles and month cells in light and dark mode, the system grouped card colour.
let cardShade = Shade(light: "#FFFFFF", dark: "#1C1C1E")

/// The fill and text shades of every money colour. Fills go into the ring and symbols, text shades into numbers on cards.
let moneyShades: [(name: String, fill: Shade, text: Shade)] = [
    ("income", Shade(light: "#2E9E5B", dark: "#3DCB74"), Shade(light: "#1B7A43", dark: "#5DD68C")),
    ("spending", Shade(light: "#C98500", dark: "#F5B83D"), Shade(light: "#8A5A00", dark: "#FFC857")),
    ("saving", Shade(light: "#8B5CF6", dark: "#A98BFF"), Shade(light: "#6D3FD1", dark: "#C4A8FF")),
    ("left", Shade(light: "#B4BAC2", dark: "#5A6068"), Shade(light: "#3C4248", dark: "#D5D9DE")),
    ("overspend", Shade(light: "#E5484D", dark: "#FF6369"), Shade(light: "#C2272D", dark: "#FF8A8F")),
    ("carry", Shade(light: "#3B82F6", dark: "#5EA0FF"), Shade(light: "#1D5FD0", dark: "#7FB3FF")),
    ("warning", Shade(light: "#C2620A", dark: "#FFA552"), Shade(light: "#A34F00", dark: "#FFB870")),
]

/// The shades of a money colour by name.
func money(_ name: String) -> (fill: Shade, text: Shade) {
    let item = moneyShades.first { $0.name == name } ?? moneyShades[3]
    return (item.fill, item.text)
}

extension Color {
    static let income = money("income").fill.color
    static let spending = money("spending").fill.color
    static let saving = money("saving").fill.color
    static let leftOver = money("left").fill.color
    static let overspend = money("overspend").fill.color
    static let carry = money("carry").fill.color
    static let warning = money("warning").fill.color
    /// Overspend carried in from the month before: a paler red than overspend of the month itself.
    static let carriedOverspend = Shade(light: "#F2A9AB", dark: "#8E3236").color
    static let incomeText = money("income").text.color
    static let spendingText = money("spending").text.color
    static let savingText = money("saving").text.color
    static let leftText = money("left").text.color
    static let overspendText = money("overspend").text.color
    static let carryText = money("carry").text.color
    static let warningText = money("warning").text.color
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
}

/// The accent colours offered in Settings with their localized name keys. The light value is what Settings stores,
/// the dark value is used in dark mode. The first one is the default and stored as the empty string.
let accentShades: [(key: String, shade: Shade)] = [
    ("Teal", Shade(light: "#237A5C", dark: "#4CC79A")),
    ("Ocean", Shade(light: "#0874AE", dark: "#4FB3F0")),
    ("Indigo", Shade(light: "#3F5BD9", dark: "#7D93FF")),
    ("Violet", Shade(light: "#6E4BD8", dark: "#A58BFF")),
    ("Berry", Shade(light: "#B5359A", dark: "#F07AD0")),
    ("Tangerine", Shade(light: "#B04E05", dark: "#FF9A4D")),
    ("Bronze", Shade(light: "#8A6D1F", dark: "#E0BE5A")),
    ("Graphite", Shade(light: "#4A5560", dark: "#A8B3BF")),
]

/// The accent colour of the app when none is chosen: the teal of the app icon, lighter in dark mode.
let defaultAccent = accentShades[0].shade.color

/// The accent values offered in Settings as stored: the empty string for the default, "#RRGGBB" for the others.
let accentSwatches = [""] + accentShades.dropFirst().map(\.shade.light)

/// The shade of a stored accent value, nil for custom colours.
func accentShade(_ hex: String) -> Shade? {
    if hex.isEmpty {
        return accentShades[0].shade
    }
    return accentShades.first { $0.shade.light.caseInsensitiveCompare(hex) == .orderedSame }?.shade
}

/// The localized name of a stored accent value, "Custom" for any other colour.
func swatchName(_ hex: String) -> String {
    if hex.isEmpty {
        return tr("Teal")
    }
    switch accentShades.first(where: { $0.shade.light.caseInsensitiveCompare(hex) == .orderedSame })?.key {
    case "Ocean": return tr("Ocean")
    case "Indigo": return tr("Indigo")
    case "Violet": return tr("Violet")
    case "Berry": return tr("Berry")
    case "Tangerine": return tr("Tangerine")
    case "Bronze": return tr("Bronze")
    case "Graphite": return tr("Graphite")
    default: return tr("Custom")
    }
}

/// The colour of a stored accent value: the offered accents with their dark variant, any other "#RRGGBB" as is,
/// the default accent for the empty string and anything that is no colour.
func themeColor(_ hex: String) -> Color {
    if hex.isEmpty {
        return defaultAccent
    }
    if let shade = accentShade(hex) {
        return shade.color
    }
    guard let value = rgb(hex) else { return defaultAccent }
    return Color(red: value.red, green: value.green, blue: value.blue)
}

/// A colour as "#RRGGBB" in sRGB.
func hexString(_ color: Color) -> String {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    let channel = { (value: CGFloat) in max(0, min(255, Int((value * 255).rounded()))) }
    return String(format: "#%02X%02X%02X", channel(red), channel(green), channel(blue))
}

/// The colour scheme of the theme setting: 1 light, 2 dark, anything else follows the iPhone.
func themeScheme(_ theme: Int) -> ColorScheme? {
    switch theme {
    case 1: .light
    case 2: .dark
    default: nil
    }
}
