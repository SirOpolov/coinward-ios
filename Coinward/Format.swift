import Foundation

/// "de" when the iPhone prefers German, "en" otherwise.
func systemLanguage() -> String {
    Locale.preferredLanguages.first?.hasPrefix("de") == true ? "de" : "en"
}

/// The app language chosen in Settings, "en" or "de". The iPhone language until one is chosen.
func appLanguage() -> String {
    if let stored = UserDefaults.standard.string(forKey: "language"), stored == "en" || stored == "de" {
        return stored
    }
    return systemLanguage()
}

/// The locale of the app language, used for month and day names.
func appLocale() -> Locale {
    Locale(identifier: appLanguage())
}

/// A text in the app language. Unlike `String(localized:)` it follows a language switch in Settings right away,
/// because it reads the strings of the chosen language directly.
func tr(_ key: String.LocalizationValue) -> String {
    let bundle = Bundle.main.path(forResource: appLanguage(), ofType: "lproj").flatMap { Bundle(path: $0) } ?? .main
    return String(localized: key, bundle: bundle, locale: appLocale())
}

/// Cents as a currency amount in the current locale, like "12,50 €".
func formatCents(_ cents: Int, currency: String) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = currency
    return formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? centsText(cents)
}

/// Cents as a currency amount with a sign: "+12,50 €" for money in, "-12,50 €" for money out, no sign for zero.
func signedCents(_ cents: Int, currency: String) -> String {
    cents > 0 ? "+" + formatCents(cents, currency: currency) : formatCents(cents, currency: currency)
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

/// The long name of a "YYYY-MM" month in the app language, like "March 2026".
func monthName(_ value: String) -> String {
    guard let parts = yearMonth(value), let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: parts.year, month: parts.month, day: 1, hour: 12)) else { return value }
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = appLocale()
    formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
    return formatter.string(from: date)
}

/// The short name of a month from 1 to 12 in the app language, like "Mar".
func shortMonthName(_ month: Int) -> String {
    let formatter = DateFormatter()
    formatter.locale = appLocale()
    let symbols = formatter.shortStandaloneMonthSymbols ?? []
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

/// The weekday and date of a "YYYY-MM-DD" day in the app language, like "Monday, 2 March". The input when it is malformed.
func dayName(_ value: String) -> String {
    guard let date = parseDay(value) else { return value }
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = appLocale()
    formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    return formatter.string(from: date)
}

/// The date of a "YYYY-MM-DD" day in the app language, like "2 March 2026". The input when it is malformed.
func longDayName(_ value: String) -> String {
    guard let date = parseDay(value) else { return value }
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = appLocale()
    formatter.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
    return formatter.string(from: date)
}

/// Cents as a plain number to paste into a banking app: two decimals, the decimal separator of the iPhone region,
/// no grouping and no currency, like "1234,50".
func plainAmount(_ cents: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = false
    formatter.minimumFractionDigits = 2
    formatter.maximumFractionDigits = 2
    return formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? centsText(cents)
}

/// Cents as the text of an amount field, with two decimals and the decimal separator of the app language:
/// "12,50" or "12.50". Empty for zero, so the field shows its "0" prompt.
func amountText(_ cents: Int, separator: String = appLocale().decimalSeparator ?? ".") -> String {
    guard cents > 0 else { return "" }
    return String(cents / 100) + separator + String(format: "%02d", cents % 100)
}

/// The text of an amount field once editing ends: the same amount with two decimals, "12" gives "12,00" and "12,5"
/// gives "12,50". Empty or unreadable text stays as it is.
func completedAmount(_ text: String, separator: String = appLocale().decimalSeparator ?? ".") -> String {
    guard !text.isEmpty, let cents = parseCents(text), cents >= 0 else { return text }
    return String(cents / 100) + separator + String(format: "%02d", cents % 100)
}

/// The text of an amount field after a key press, as typed: digits and one decimal separator, shown as the
/// separator of the app language, at most 2 decimals and 12 whole digits, no leading zeros. With "," and "." both
/// in a pasted text, the last one is the decimal separator: "1.234,56" gives "1234,56".
func typedAmount(_ text: String, separator: String = appLocale().decimalSeparator ?? ".") -> String {
    var cleaned = text
    if let last = text.last(where: { $0 == "," || $0 == "." }), text.contains(","), text.contains(".") {
        cleaned = text.filter { $0 != (last == "," ? "." : ",") }
    }
    var whole = ""
    var fraction = ""
    var decimal = false
    for character in cleaned where character.isASCII {
        if character == "," || character == "." {
            decimal = true
        } else if character.isNumber {
            if decimal {
                if fraction.count < 2 { fraction.append(character) }
            } else if whole.count < 12 {
                whole.append(character)
            }
        }
    }
    while whole.count > 1, whole.first == "0" {
        whole.removeFirst()
    }
    if decimal, whole.isEmpty {
        whole = "0"
    }
    return decimal ? whole + separator + fraction : whole
}

/// How a user is shown. You are the registered user once the account has a username: "Name [username]", with the
/// username as name while yours is empty or still the default "You". Every other user is local and shows its name.
func memberTitle(_ member: Member, username: String?) -> String {
    let account = (username ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard member.isYou == true, !account.isEmpty else { return member.name }
    return "\(memberDisplayName(member, username: account)) [\(account)]"
}

/// The name part of `memberTitle`: your account username while your name is empty or still the default "You",
/// otherwise the member's name.
func memberDisplayName(_ member: Member, username: String?) -> String {
    let account = (username ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let name = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard member.isYou == true, !account.isEmpty, name.isEmpty || name == "You" || name == tr("You") else { return member.name }
    return account
}
