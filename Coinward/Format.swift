import Foundation

/// Cents as a currency amount in the current locale, like "12,50 €".
func formatCents(_ cents: Int, currency: String) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = currency
    return formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? centsText(cents)
}

/// A typed amount as cents. Accepts a comma or a dot as decimal separator with up to two decimals, and dots,
/// commas, spaces or apostrophes as grouping: "12,50", "12.5", "1.234,56", "1,234.56", "1 000". A separator that
/// appears more than once counts as grouping. Nil for empty, negative, ambiguous ("1,234") or too large amounts.
func parseCents(_ text: String) -> Int? {
    let cleaned = text.filter { !$0.isWhitespace && $0 != "'" && $0 != "\u{2019}" }
    guard !cleaned.isEmpty, cleaned.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "," || $0 == ".") }) else { return nil }
    var whole = cleaned
    var fraction = ""
    if let last = cleaned.lastIndex(where: { $0 == "," || $0 == "." }), cleaned.filter({ $0 == cleaned[last] }).count == 1 {
        whole = String(cleaned[..<last])
        fraction = String(cleaned[cleaned.index(after: last)...])
    }
    let digits = whole.filter { $0.isNumber }
    guard fraction.count <= 2, !digits.isEmpty || !fraction.isEmpty, digits.count <= 12 else { return nil }
    let units = Int(digits.isEmpty ? "0" : digits) ?? 0
    let cents = Int(fraction.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0
    return units * 100 + cents
}

/// Cents as plain text for editing: "12.50", "100" or "0.99".
func centsText(_ cents: Int) -> String {
    let sign = cents < 0 ? "-" : ""
    let value = abs(cents)
    if value % 100 == 0 {
        return sign + String(value / 100)
    }
    return sign + String(value / 100) + "." + String(format: "%02d", value % 100)
}

/// The long name of a "YYYY-MM" month in the current locale, like "March 2026".
func monthName(_ value: String) -> String {
    guard let parts = yearMonth(value), let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: parts.year, month: parts.month, day: 1, hour: 12)) else { return value }
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
    return formatter.string(from: date)
}

/// The short name of a month from 1 to 12 in the current locale, like "Mar".
func shortMonthName(_ month: Int) -> String {
    let symbols = DateFormatter().shortStandaloneMonthSymbols ?? []
    guard (1...12).contains(month), symbols.count == 12 else { return String(month) }
    return symbols[month - 1]
}

/// The symbol of a profile currency: "$" for USD, "€" otherwise.
func currencySymbol(_ currency: String) -> String {
    currency == "USD" ? "$" : "€"
}

/// Up to two initials of a name, like "AB" for "anna berg".
func initials(_ name: String) -> String {
    name.split(separator: " ").prefix(2).compactMap(\.first).map { String($0) }.joined().uppercased()
}

/// The weekday and date of a "YYYY-MM-DD" day in the current locale, like "Monday, 2 March". The input when it is malformed.
func dayName(_ value: String) -> String {
    guard let date = parseDay(value) else { return value }
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    return formatter.string(from: date)
}
