import Foundation
import GlassCore

/// The numbers of one month in cents.
///
/// Income rule: plan income entries of the active plans and incoming payments due that month. Member incomes of
/// files before version 3 count in every month until `migrate` moves them into plans. `fixed` is the spending of the active plans,
/// deducted in every month a plan runs, `spent` the outgoing payments due that month. `left` subtracts fixed costs,
/// spending and saving.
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

    /// Everything spent: fixed costs and expenses.
    var spending: Int {
        fixed + spent
    }

    /// The month on its own, without what was carried in or overspent in earlier months.
    var withoutCarry: MonthTotals {
        var result = self
        result.carryIn = 0
        result.overspendIn = 0
        return result
    }
}

/// The twelve months of one year. Sums cover all months, carry comes from December of the year before.
struct YearTotals: Equatable {
    var year = 0
    var months: [MonthTotals] = []

    var income: Int { months.reduce(0) { $0 + $1.income } }
    var fixed: Int { months.reduce(0) { $0 + $1.fixed } }
    var spending: Int { fixed + spent }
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

/// Whether month `value` comes after month `now`, both "YYYY-MM".
func isFuture(_ value: String, now: String) -> Bool {
    monthIndex(value) > monthIndex(now)
}

/// "YYYY-MM" of a date in the Gregorian calendar and the current time zone.
func isoMonth(_ date: Date) -> String {
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
    return ym(year: parts.year ?? 2000, month: parts.month ?? 1)
}

/// The month the overview shows: `stored` when it is a valid "YYYY-MM", otherwise `today`.
func overviewMonth(_ stored: String, today: String) -> String {
    stored.count == 7 && yearMonth(stored) != nil ? stored : today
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
/// from the month of their date until their `end` month inclusive, except in their `skips` months. `every` below 1
/// counts as one-time.
/// Payments with a malformed date are never due.
func due(_ payments: [Payment], _ value: String) -> [Payment] {
    let index = monthIndex(value)
    return payments.filter { payment in
        guard let parts = yearMonth(payment.date) else { return false }
        let start = parts.year * 12 + parts.month - 1
        guard let every = payment.every, every > 0 else { return start == index }
        guard start <= index else { return false }
        if let end = payment.end, yearMonth(end) != nil, monthIndex(end) < index { return false }
        return (index - start) % every == 0 && !(payment.skips ?? []).contains { monthIndex($0) == index }
    }
}

/// The payment without its occurrence in month `value`: the month is added to `skips` once.
func skipping(_ payment: Payment, _ value: String) -> Payment {
    var result = payment
    var skips = payment.skips ?? []
    if !skips.contains(value) {
        skips.append(value)
    }
    result.skips = skips.sorted()
    return result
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
    for payment in due(profile.payments, value) {
        if payment.isIncoming == true {
            result.income += payment.amount
        } else {
            result.spent += payment.amount
        }
    }
    result.carryIn = max(previous, 0)
    result.overspendIn = max(-previous, 0)
    return result
}

/// The carry into month `value`: the override when one is set, zero in manual carry mode, otherwise the
/// chained leftover from the month before.
func carryInto(_ profile: Profile, _ value: String, chained: Int) -> Int {
    if let override = profile.carryOverrides?[value] {
        return override
    }
    return profile.manualCarry == true ? 0 : chained
}

/// What was left at the end of the month before `value`, chained month by month from the profile's first month.
/// An override for `value` replaces the chain, manual carry mode defaults to zero.
func leftBefore(_ profile: Profile, _ value: String) -> Int {
    if profile.carryOverrides?[value] != nil {
        return profile.carryOverrides![value]!
    }
    if profile.manualCarry == true {
        return 0
    }
    guard let start = firstMonth(profile) else { return 0 }
    var left = 0
    for offset in stride(from: 0, to: monthsBetween(start, value), by: 1) {
        let m = addMonths(start, offset)
        left = totals(profile, m, previous: carryInto(profile, m, chained: left)).left
    }
    return left
}

/// The totals of month `value` ("YYYY-MM") with carry and overspend chained from the profile's first month.
func month(_ profile: Profile, _ value: String) -> MonthTotals {
    totals(profile, value, previous: leftBefore(profile, value))
}

/// The totals of the twelve months of year `value`, carried in from December of the year before.
/// Every month equals `month(profile, ...)`: months up to the profile's first month chain nothing, only an override
/// carries into them.
func year(_ profile: Profile, _ value: Int) -> YearTotals {
    let first = firstMonth(profile).map(monthIndex)
    var previous = leftBefore(profile, ym(year: value, month: 1))
    var months: [MonthTotals] = []
    for number in 1...12 {
        let name = ym(year: value, month: number)
        if number > 1 {
            let chains = first.map { monthIndex(name) > $0 } ?? false
            previous = carryInto(profile, name, chained: chains ? previous : 0)
        }
        let current = totals(profile, name, previous: previous)
        months.append(current)
        previous = current.left
    }
    return YearTotals(year: value, months: months)
}

/// The months from the profile's first month up to `value` that ended in plus on their own, without carry.
func plusMonths(_ profile: Profile, upTo value: String) -> [Bool] {
    guard let first = firstMonth(profile), monthIndex(first) <= monthIndex(value) else { return [] }
    return (0...monthsBetween(first, value)).map { offset in
        monthState(totals(profile, addMonths(first, offset), previous: 0)) == .covered
    }
}

/// How many months up to `value` ended in plus on their own.
func monthsInPlus(_ profile: Profile, upTo value: String) -> Int {
    plusMonths(profile, upTo: value).filter { $0 }.count
}

/// The longest run of months in a row up to `value` that ended in plus on their own.
func plusStreak(_ profile: Profile, upTo value: String) -> Int {
    var best = 0
    var run = 0
    for plus in plusMonths(profile, upTo: value) {
        run = plus ? run + 1 : 0
        best = max(best, run)
    }
    return best
}

/// How the expenses of a month are sorted in the Expense tab.
enum ExpenseSort: String, CaseIterable {
    case newest, oldest, amount, category
}

/// The one-time payments of month `value`, money out and money in, sorted. Newest and oldest go by date, and on the same
/// day by the order they were added. Amount puts the largest first, category sorts by name with uncategorized last.
func monthExpenses(_ profile: Profile, _ value: String, sort: ExpenseSort) -> [Payment] {
    let items = profile.payments.enumerated().filter { $0.element.every == nil && $0.element.date.hasPrefix(value + "-") }
    let sorted = items.sorted { first, second in
        let a = first.element
        let b = second.element
        switch sort {
        case .newest:
            return a.date != b.date ? a.date > b.date : first.offset > second.offset
        case .oldest:
            return a.date != b.date ? a.date < b.date : first.offset < second.offset
        case .amount:
            return a.amount != b.amount ? a.amount > b.amount : a.date > b.date
        case .category:
            let left = a.category ?? ""
            let right = b.category ?? ""
            if left.isEmpty != right.isEmpty {
                return !left.isEmpty
            }
            let order = left.localizedStandardCompare(right)
            return order != .orderedSame ? order == .orderedAscending : a.date > b.date
        }
    }
    return sorted.map(\.element)
}

/// Payments grouped by their day in the order given, for lists sorted by date.
func groupedByDay(_ payments: [Payment]) -> [TimelineDay] {
    var days: [TimelineDay] = []
    for payment in payments {
        if days.last?.day == payment.date {
            days[days.count - 1].payments.append(payment)
        } else {
            days.append(TimelineDay(day: payment.date, payments: [payment]))
        }
    }
    return days
}

/// The fixed cost entries of every plan active in month `value`, in plan order.
func fixedEntries(_ profile: Profile, _ value: String) -> [Entry] {
    profile.plans.filter { isActive($0, value) }.flatMap { $0.entries.filter { $0.kind == .spending } }
}

/// The income entries of every plan active in month `value`, in plan order.
func incomeEntries(_ profile: Profile, _ value: String) -> [Entry] {
    profile.plans.filter { isActive($0, value) }.flatMap { $0.entries.filter { $0.kind == .income } }
}

/// The saving entries of every plan active in month `value`, in plan order.
func savingEntries(_ profile: Profile, _ value: String) -> [Entry] {
    profile.plans.filter { isActive($0, value) }.flatMap { $0.entries.filter { $0.kind == .saving } }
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

/// The payments due on one day of a month. `total` is what the day changed: negative when more went out than came in.
struct TimelineDay: Identifiable, Equatable {
    var day = ""
    var payments: [Payment] = []

    var id: String { day }
    var total: Int { payments.reduce(0) { $0 + $1.signedAmount } }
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

/// How a month went on its own, for the marker in the month grid.
enum MonthState: Equatable {
    /// Nothing earned, fixed, spent or saved.
    case empty
    /// More fixed costs, spending and saving than came in this month.
    case overspent
    /// Income of the month covered the month.
    case covered
}

/// The state of a month on its own. Carry and overspend from earlier months never count.
func monthState(_ totals: MonthTotals) -> MonthState {
    let own = totals.withoutCarry
    if own.income == 0 && own.spent == 0 && own.saving == 0 && own.fixed == 0 {
        return .empty
    }
    return own.left < 0 ? .overspent : .covered
}

/// What a temporary space spent from its first to its last day: shared costs and expenses, less money that came in.
/// Without a start day it counts from the earliest payment or cost. Zero for a space without an end day.
func periodSpent(_ profile: Profile) -> Int {
    guard let end = profile.expires, yearMonth(end) != nil else { return 0 }
    let first = profile.starts ?? (profile.payments.map(\.date) + profile.costs.map(\.date)).filter { yearMonth($0) != nil }.min() ?? end
    guard yearMonth(first) != nil else { return 0 }
    var total = profile.costs.filter { $0.date >= first && $0.date <= end }.reduce(0) { $0 + $1.amount }
    var value = String(first.prefix(7))
    let last = String(end.prefix(7))
    while value <= last {
        for payment in due(profile.payments, value) {
            let day = occurrenceDay(payment, value)
            if day >= first && day <= end {
                total -= payment.signedAmount
            }
        }
        value = addMonths(value, 1)
    }
    return total
}

/// Your share of another space as payments of the personal space: your part of every shared cost on its day, and
/// the expenses and money in you paid there, with their repeats. Plans of the space never count. Empty without a
/// member marked as you.
func sharePayments(_ space: Profile) -> [Payment] {
    guard let you = space.members.first(where: { $0.isYou == true }) else { return [] }
    var result: [Payment] = []
    for cost in space.costs {
        if let share = shares(cost)[you.id], share != 0 {
            result.append(Payment(name: cost.name, amount: share, date: cost.date, category: space.name))
        }
    }
    for payment in space.payments where memberOrDefault(payment.memberId, space) == you.id {
        var copy = payment
        copy.memberId = nil
        copy.category = space.name
        result.append(copy)
    }
    return result
}

/// The spaces whose share counts in `personal`: every other space in the same currency that is not switched off.
func countedSpaces(_ personal: Profile, _ profiles: [Profile]) -> [Profile] {
    profiles.filter { $0.id != personal.id && $0.isCounted != false && $0.currency == personal.currency }
}

/// The personal space with your share of every counted space added as payments, so its months, carry and ring
/// include them. Any other profile is returned unchanged. Only for showing, never saved.
func withOtherSpaces(_ profile: Profile, _ profiles: [Profile]) -> Profile {
    guard profile.isPersonal == true else { return profile }
    var result = profile
    for space in countedSpaces(profile, profiles) {
        result.payments += sharePayments(space)
    }
    return result
}

/// What your share of a space changed in these months: negative when more went out than came in.
func shareTotal(_ space: Profile, months: [String]) -> Int {
    let payments = sharePayments(space)
    return months.reduce(0) { total, value in
        total + due(payments, value).reduce(0) { $0 + $1.signedAmount }
    }
}

/// The profile as the overview and the start menu show it: the personal space with the share of the other spaces,
/// without the members switched off for the overview. Only for showing, never saved.
func overviewProfile(_ profile: Profile, _ profiles: [Profile]) -> Profile {
    withoutHiddenMembers(withOtherSpaces(profile, profiles))
}

/// The profile without the members whose `inOverview` is false: their incomes, their plan entries and the payments
/// they made no longer count. Payments without a payer belong to `defaultMember`.
func withoutHiddenMembers(_ profile: Profile) -> Profile {
    let hidden = Set(profile.members.filter { $0.inOverview == false }.map(\.id))
    guard !hidden.isEmpty else { return profile }
    var result = profile
    result.members.removeAll { hidden.contains($0.id) }
    for index in result.plans.indices {
        result.plans[index].entries.removeAll { entry in entry.memberId.map { hidden.contains($0) } ?? false }
    }
    result.payments.removeAll { payment in memberOrDefault(payment.memberId, profile).map { hidden.contains($0) } ?? false }
    return result
}

/// What one member brought in and used: incomes, plan entries and payments. `memberId` is nil for the plan entries
/// the whole space shares.
struct MemberTotals: Equatable {
    var memberId: UUID?
    var income = 0
    var fixed = 0
    var spent = 0
    var saving = 0
}

/// The months split by member, in member order, then one shared line for plan entries without a member when there
/// are any. Payments without a payer count for `defaultMember`. All lines together add up to the month totals.
func memberBreakdown(_ profile: Profile, months: [String]) -> [MemberTotals] {
    var lines = profile.members.map { MemberTotals(memberId: $0.id) }
    var shared = MemberTotals()
    for value in months {
        for (index, member) in profile.members.enumerated() {
            lines[index].income += member.income + (member.incomes ?? []).reduce(0) { $0 + $1.amount }
        }
        for plan in profile.plans where isActive(plan, value) {
            for entry in plan.entries {
                if let index = lines.firstIndex(where: { $0.memberId != nil && $0.memberId == entry.memberId }) {
                    lines[index] = adding(entry, to: lines[index])
                } else {
                    shared = adding(entry, to: shared)
                }
            }
        }
        for payment in due(profile.payments, value) {
            let payer = memberOrDefault(payment.memberId, profile)
            guard let index = lines.firstIndex(where: { $0.memberId == payer }) else { continue }
            if payment.isIncoming == true {
                lines[index].income += payment.amount
            } else {
                lines[index].spent += payment.amount
            }
        }
    }
    return shared == MemberTotals() ? lines : lines + [shared]
}

/// The line with a plan entry added under its kind.
func adding(_ entry: Entry, to line: MemberTotals) -> MemberTotals {
    var result = line
    switch entry.kind {
    case .income: result.income += entry.amount
    case .spending: result.fixed += entry.amount
    case .saving: result.saving += entry.amount
    }
    return result
}
