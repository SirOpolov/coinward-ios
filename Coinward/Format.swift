import Foundation

enum Format {
    static func cents(_ cents: Int, currency: String) -> String {
        let value = Double(cents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    static func monthName(year: Int, month: Int) -> String {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        guard let date = Calendar.current.date(from: components) else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }

    static func shortMonth(month: Int) -> String {
        let formatter = DateFormatter()
        return formatter.shortMonthSymbols[month - 1]
    }

    static func parseCents(_ text: String) -> Int? {
        let cleaned = text.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value >= 0 else { return nil }
        return Int(round(value * 100))
    }

    static func centsToText(_ cents: Int) -> String {
        let value = Double(cents) / 100.0
        if cents % 100 == 0 {
            return String(Int(value))
        }
        return String(format: "%.2f", value)
    }
}
