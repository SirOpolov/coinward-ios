import Foundation
import GlassCore

/// Cents as a currency amount with a sign: "+12,50 €" for money in, "-12,50 €" for money out, no sign for zero.
func signedCents(_ cents: Int, currency: String) -> String {
    cents > 0 ? "+" + formatCents(cents, currency: currency) : formatCents(cents, currency: currency)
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
