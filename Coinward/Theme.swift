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

/// A colour that switches between a light and a dark mode variant.
func adaptiveColor(light: UIColor, dark: UIColor) -> Color {
    Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? dark : light
    })
}

extension Color {
    static let income = Color.green
    static let spending = Color.yellow
    static let saving = Color.purple
    static let leftOver = Color.gray
    static let overspend = Color.red
    static let carry = Color.blue
    static let fixedCost = Color.orange
    /// Income as text: darker than the ring green in light mode, lighter in dark mode, so it stays readable.
    static let incomeText = adaptiveColor(light: UIColor(red: 0.13, green: 0.5, blue: 0.2, alpha: 1), dark: UIColor(red: 0.45, green: 0.85, blue: 0.52, alpha: 1))
    /// Spending as text: darker than the ring yellow in light mode, lighter in dark mode, so it stays readable.
    static let spendingText = adaptiveColor(light: UIColor(red: 0.6, green: 0.42, blue: 0.0, alpha: 1), dark: UIColor(red: 1.0, green: 0.8, blue: 0.35, alpha: 1))
    /// Saving as text, readable in both modes.
    static let savingText = adaptiveColor(light: UIColor(red: 0.5, green: 0.25, blue: 0.7, alpha: 1), dark: UIColor(red: 0.78, green: 0.62, blue: 1.0, alpha: 1))
    /// Overspend as text, readable in both modes.
    static let overspendText = adaptiveColor(light: UIColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1), dark: UIColor(red: 1.0, green: 0.45, blue: 0.42, alpha: 1))
    /// Fixed costs as text, readable in both modes.
    static let fixedCostText = adaptiveColor(light: UIColor(red: 0.7, green: 0.3, blue: 0.0, alpha: 1), dark: UIColor(red: 1.0, green: 0.65, blue: 0.35, alpha: 1))
    /// Carry as text, readable in both modes.
    static let carryText = adaptiveColor(light: UIColor(red: 0.0, green: 0.38, blue: 0.8, alpha: 1), dark: UIColor(red: 0.45, green: 0.7, blue: 1.0, alpha: 1))
}

/// The accent colour of the app when none is chosen: the teal green of the app icon, lighter in dark mode.
let defaultAccent = adaptiveColor(light: UIColor(red: 0.22, green: 0.608, blue: 0.459, alpha: 1), dark: UIColor(red: 0.36, green: 0.78, blue: 0.6, alpha: 1))

/// The accent colours offered in Settings as "#RRGGBB", the empty string is the default accent.
let accentSwatches = ["", "#007AFF", "#5856D6", "#AF52DE", "#FF2D55", "#FF9500", "#30B0C7", "#A2845E"]

/// The localized name of an accent swatch for VoiceOver.
func swatchName(_ hex: String) -> String {
    switch hex {
    case "": tr("Default")
    case "#007AFF": tr("Blue")
    case "#5856D6": tr("Indigo")
    case "#AF52DE": tr("Purple")
    case "#FF2D55": tr("Pink")
    case "#FF9500": tr("Orange")
    case "#30B0C7": tr("Teal")
    case "#A2845E": tr("Brown")
    default: hex
    }
}

/// The colour of "#RRGGBB" or "RRGGBB", the default accent for anything else.
func themeColor(_ hex: String) -> Color {
    let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
    guard clean.count == 6, let value = Int(clean, radix: 16) else { return defaultAccent }
    return Color(red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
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
