import Foundation

/// The numbers of one month in cents.
///
/// Income rule: every member's monthly `income` and named `incomes` count in every month,
/// plan income entries active that month add to it. `fixed` is the spending of the active plans, deducted in every
/// month a plan runs, `spent` the payments due that month. `left` subtracts fixed costs, spending and saving.
struct MonthTotals: Equatable {
    var month = ""
    var income = 0
    var fixed = 0
    var saving = 0
    var spent = 0
    /// Positive leftover of the previous month.
    var carryIn = 0
    /// Overspend of the previous month as a positive number.
    var overspendIn = 0

    var left: Int {
        income + carryIn - overspendIn - fixed - spent - saving
    }
}

/// The twelve months of one year. Sums cover all months, carry comes from December of the year before.
struct YearTotals: Equatable {
    var year = 0
    var months: [MonthTotals] = []

    var income: Int { months.reduce(0) { $0 + $1.income } }
    var fixed: Int { months.reduce(0) { $0 + $1.fixed } }
    var saving: Int { months.reduce(0) { $0 + $1.saving } }
    var spent: Int { months.reduce(0) { $0 + $1.spent } }
    var carryIn: Int { months.first?.carryIn ?? 0 }
    var overspendIn: Int { months.first?.overspendIn ?? 0 }

    var left: Int {
        income + carryIn - overspendIn - fixed - spent - saving
    }
}

/// "YYYY-MM" for a year and a month from 1 to 12.
func ym(year: Int, month: Int) -> String {
    String(format: "%04d-%02d", year, month)
}

/// Year and month of a "YYYY-MM" or "YYYY-MM-DD" string, nil when it is malformed or the year is not four digits.
func yearMonth(_ value: String) -> (year: Int, month: Int)? {
    let bytes = Array(value.utf8)
    let dash = UInt8(ascii: "-")
    guard bytes.count == 7 || (bytes.count == 10 && bytes[7] == dash), bytes[4] == dash else { return nil }
    func number(_ range: Range<Int>) -> Int? {
        var result = 0
        for index in range {
            let byte = bytes[index]
            guard byte >= UInt8(ascii: "0"), byte <= UInt8(ascii: "9") else { return nil }
            result = result * 10 + Int(byte - UInt8(ascii: "0"))
        }
        return result
    }
    guard let year = number(0..<4), let month = number(5..<7), year >= 1000, (1...12).contains(month) else { return nil }
    if bytes.count == 10 && number(8..<10) == nil {
        return nil
    }
    return (year, month)
}

/// Months since year 0, used to compare and count months. Malformed strings count as 0.
func monthIndex(_ value: String) -> Int {
    guard let parts = yearMonth(value) else { return 0 }
    return parts.year * 12 + parts.month - 1
}

/// The month `count` months after `value`, negative counts go back.
func addMonths(_ value: String, _ count: Int) -> String {
    let index = monthIndex(value) + count
    let year = index >= 0 ? index / 12 : (index - 11) / 12
    return ym(year: year, month: index - year * 12 + 1)
}

/// Number of months from `start` to `end`, negative when `end` is earlier.
func monthsBetween(_ start: String, _ end: String) -> Int {
    monthIndex(end) - monthIndex(start)
}

/// "YYYY-MM" of a date in the Gregorian calendar and the current time zone.
func isoMonth(_ date: Date) -> String {
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
    return ym(year: parts.year ?? 2000, month: parts.month ?? 1)
}

/// "YYYY-MM-DD" of a date in the Gregorian calendar and the current time zone.
func isoDay(_ date: Date) -> String {
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
}

/// The date of a "YYYY-MM-DD" string at noon in the current time zone, nil when it is malformed.
func parseDay(_ value: String) -> Date? {
    let parts = value.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
    let components = DateComponents(year: year, month: month, day: day, hour: 12)
    guard components.isValidDate(in: Calendar(identifier: .gregorian)) else { return nil }
    return Calendar(identifier: .gregorian).date(from: components)
}

/// True when the plan runs in month `value`. A plan whose end is before its start never runs.
func isActive(_ plan: Plan, _ value: String) -> Bool {
    guard yearMonth(plan.startMonth) != nil else { return false }
    let index = monthIndex(value)
    guard monthIndex(plan.startMonth) <= index else { return false }
    if let end = plan.endMonth, yearMonth(end) != nil, monthIndex(end) < index { return false }
    return true
}

/// The payments due in month `value`.
///
/// One-time payments are due in the month of their date. Recurring payments are due every `every` months
/// from the month of their date until their `end` month inclusive. `every` below 1 counts as one-time.
/// Payments with a malformed date are never due.
func due(_ payments: [Payment], _ value: String) -> [Payment] {
    let index = monthIndex(value)
    return payments.filter { payment in
        guard let parts = yearMonth(payment.date) else { return false }
        let start = parts.year * 12 + parts.month - 1
        guard let every = payment.every, every > 0 else { return start == index }
        guard start <= index else { return false }
        if let end = payment.end, yearMonth(end) != nil, monthIndex(end) < index { return false }
        return (index - start) % every == 0
    }
}

/// The earliest month with a plan or a payment, where carry chains start. Nil for a profile with neither.
func firstMonth(_ profile: Profile) -> String? {
    let months = profile.plans.map(\.startMonth) + profile.payments.map { String($0.date.prefix(7)) }
    return months.filter { yearMonth($0) != nil }.min { monthIndex($0) < monthIndex($1) }
}

/// The totals of month `value` when the previous month ended with `previous` cents left.
func totals(_ profile: Profile, _ value: String, previous: Int) -> MonthTotals {
    var result = MonthTotals(month: value)
    for member in profile.members {
        result.income += member.income + (member.incomes ?? []).reduce(0) { $0 + $1.amount }
    }
    for plan in profile.plans where isActive(plan, value) {
        for entry in plan.entries {
            switch entry.kind {
            case .income: result.income += entry.amount
            case .spending: result.fixed += entry.amount
            case .saving: result.saving += entry.amount
            }
        }
    }
    result.spent = due(profile.payments, value).reduce(0) { $0 + $1.amount }
    result.carryIn = max(previous, 0)
    result.overspendIn = max(-previous, 0)
    return result
}

/// What was left at the end of the month before `value`, chained month by month from the profile's first month.
/// Zero when `value` is not after the first month, so the work is bounded by the months that hold data.
func leftBefore(_ profile: Profile, _ value: String) -> Int {
    guard let start = firstMonth(profile) else { return 0 }
    var left = 0
    for offset in stride(from: 0, to: monthsBetween(start, value), by: 1) {
        left = totals(profile, addMonths(start, offset), previous: left).left
    }
    return left
}

/// The totals of month `value` ("YYYY-MM") with carry and overspend chained from the profile's first month.
func month(_ profile: Profile, _ value: String) -> MonthTotals {
    totals(profile, value, previous: leftBefore(profile, value))
}

/// The totals of the twelve months of year `value`, carried in from December of the year before.
/// Every month equals `month(profile, ...)`: months up to the profile's first month start without carry.
func year(_ profile: Profile, _ value: Int) -> YearTotals {
    let first = firstMonth(profile).map(monthIndex)
    var previous = leftBefore(profile, ym(year: value, month: 1))
    var months: [MonthTotals] = []
    for number in 1...12 {
        let name = ym(year: value, month: number)
        if first.map({ monthIndex(name) <= $0 }) ?? true {
            previous = 0
        }
        let current = totals(profile, name, previous: previous)
        months.append(current)
        previous = current.left
    }
    return YearTotals(year: value, months: months)
}

/// The saving entries of every plan summed over its active months up to month `value` inclusive.
func savedTotal(_ profile: Profile, upTo value: String) -> Int {
    let last = monthIndex(value)
    var total = 0
    for plan in profile.plans where yearMonth(plan.startMonth) != nil {
        let first = monthIndex(plan.startMonth)
        var end = last
        if let endMonth = plan.endMonth, yearMonth(endMonth) != nil {
            end = min(monthIndex(endMonth), last)
        }
        guard end >= first else { continue }
        let saving = plan.entries.filter { $0.kind == .saving }.reduce(0) { $0 + $1.amount }
        total += saving * (end - first + 1)
    }
    return total
}

/// Days in month `value` ("YYYY-MM") in the Gregorian calendar, 30 for a malformed month.
func daysInMonth(_ value: String) -> Int {
    guard let parts = yearMonth(value) else { return 30 }
    switch parts.month {
    case 2:
        let leap = parts.year % 4 == 0 && (parts.year % 100 != 0 || parts.year % 400 == 0)
        return leap ? 29 : 28
    case 4, 6, 9, 11:
        return 30
    default:
        return 31
    }
}

/// The day ("YYYY-MM-DD") a payment falls on in month `value`: the day of month of its date, moved to the last day
/// of shorter months, so a payment on the 31st falls on the 30th in April. Dates without a day count as the 1st.
func occurrenceDay(_ payment: Payment, _ value: String) -> String {
    let bytes = Array(payment.date.utf8)
    var day = 1
    if bytes.count == 10, let number = Int(String(decoding: bytes[8..<10], as: UTF8.self)), number > 0 {
        day = number
    }
    return value + String(format: "-%02d", min(day, daysInMonth(value)))
}

/// The payments due on one day of a month with their sum in cents.
struct TimelineDay: Identifiable, Equatable {
    var day = ""
    var payments: [Payment] = []

    var id: String { day }
    var total: Int { payments.reduce(0) { $0 + $1.amount } }
}

/// The payments due in month `value` grouped by the day they fall on, earliest day first.
/// Within a day the payments keep their order in `payments`.
func timeline(_ payments: [Payment], _ value: String) -> [TimelineDay] {
    var days: [TimelineDay] = []
    for payment in due(payments, value) {
        let day = occurrenceDay(payment, value)
        if let index = days.firstIndex(where: { $0.day == day }) {
            days[index].payments.append(payment)
        } else {
            days.append(TimelineDay(day: day, payments: [payment]))
        }
    }
    return days.sorted { $0.day < $1.day }
}

/// How a month ended, for the marker in the month grid.
enum MonthState: Equatable {
    /// Nothing planned, earned or spent.
    case empty
    /// More fixed costs, spending and saving than came in, the gap carries into the next month as red.
    case overspent
    /// Money left over from the month before carried in and the month did not overspend.
    case carried
    /// Income covered the month without help from the month before.
    case covered
}

/// The state of a month: overspent wins over carried, carried over covered.
func monthState(_ totals: MonthTotals) -> MonthState {
    if totals.income == 0 && totals.spent == 0 && totals.saving == 0 && totals.fixed == 0 && totals.carryIn == 0 && totals.overspendIn == 0 {
        return .empty
    }
    if totals.left < 0 {
        return .overspent
    }
    if totals.carryIn > 0 {
        return .carried
    }
    return .covered
}
