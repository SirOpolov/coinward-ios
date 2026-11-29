import SwiftUI

enum Theme {
    static let income = Color.green
    static let spending = Color.yellow
    static let saving = Color.purple
    static let left = Color.gray
    static let overspend = Color.red
    static let carried = Color.blue

    static let incomeText = Color(red: 0.2, green: 0.6, blue: 0.2)
    static let spendingText = Color(red: 0.7, green: 0.5, blue: 0.0)

    static let memberColors: [String] = [
        "blue", "green", "orange", "purple", "pink", "teal", "indigo", "brown"
    ]

    static func color(for name: String) -> Color {
        switch name {
        case "blue": return .blue
        case "green": return .green
        case "orange": return .orange
        case "purple": return .purple
        case "pink": return .pink
        case "teal": return .teal
        case "indigo": return .indigo
        case "brown": return .brown
        default: return .gray
        }
    }

    static func nextColor(used: [String]) -> String {
        memberColors.first { !used.contains($0) } ?? memberColors[0]
    }
}
