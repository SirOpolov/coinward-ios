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
    case "blue": String(localized: "Blue")
    case "green": String(localized: "Green")
    case "orange": String(localized: "Orange")
    case "purple": String(localized: "Purple")
    case "pink": String(localized: "Pink")
    case "teal": String(localized: "Teal")
    case "indigo": String(localized: "Indigo")
    case "brown": String(localized: "Brown")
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
    /// Income as text: darker than the ring green in light mode, lighter in dark mode, so it stays readable.
    static let incomeText = adaptiveColor(light: UIColor(red: 0.13, green: 0.5, blue: 0.2, alpha: 1), dark: UIColor(red: 0.45, green: 0.85, blue: 0.52, alpha: 1))
    /// Spending as text: darker than the ring yellow in light mode, lighter in dark mode, so it stays readable.
    static let spendingText = adaptiveColor(light: UIColor(red: 0.6, green: 0.42, blue: 0.0, alpha: 1), dark: UIColor(red: 1.0, green: 0.8, blue: 0.35, alpha: 1))
    /// Saving as text, readable in both modes.
    static let savingText = adaptiveColor(light: UIColor(red: 0.5, green: 0.25, blue: 0.7, alpha: 1), dark: UIColor(red: 0.78, green: 0.62, blue: 1.0, alpha: 1))
    /// Overspend as text, readable in both modes.
    static let overspendText = adaptiveColor(light: UIColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1), dark: UIColor(red: 1.0, green: 0.45, blue: 0.42, alpha: 1))
    /// Carry as text, readable in both modes.
    static let carryText = adaptiveColor(light: UIColor(red: 0.0, green: 0.38, blue: 0.8, alpha: 1), dark: UIColor(red: 0.45, green: 0.7, blue: 1.0, alpha: 1))
}
