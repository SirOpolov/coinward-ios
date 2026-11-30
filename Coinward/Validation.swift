import Foundation

/// A problem that keeps a form from saving.
enum FormError: Equatable, CaseIterable {
    case noName
    case noMembers
    case memberWithoutName
    case severalYou
    case incomeWithoutName
    case noAmount
    case badAmount
    case badMonth
    case endBeforeStart
    case noEntries
    case badDate
    case badInterval

    /// The text shown under the field.
    var message: String {
        switch self {
        case .noName: String(localized: "Enter a name.")
        case .noMembers: String(localized: "Add at least one member.")
        case .memberWithoutName: String(localized: "Every member needs a name.")
        case .severalYou: String(localized: "Only one member can be you.")
        case .incomeWithoutName: String(localized: "Every income needs a name and an amount.")
        case .noAmount: String(localized: "Enter an amount above zero.")
        case .badAmount: String(localized: "Enter a valid amount.")
        case .badMonth: String(localized: "Choose a valid month.")
        case .endBeforeStart: String(localized: "The end must not be before the start.")
        case .noEntries: String(localized: "Add at least one entry.")
        case .badDate: String(localized: "Choose a valid date.")
        case .badInterval: String(localized: "The interval must be at least one month.")
        }
    }
}

/// True when the text is empty after trimming spaces and line breaks.
func isBlank(_ text: String) -> Bool {
    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

/// The problems of a profile: a name, at least one member, every member named, at most one member marked as you.
func profileErrors(_ profile: Profile) -> [FormError] {
    var errors: [FormError] = []
    if isBlank(profile.name) {
        errors.append(.noName)
    }
    if profile.members.isEmpty {
        errors.append(.noMembers)
    }
    if profile.members.contains(where: { isBlank($0.name) }) {
        errors.append(.memberWithoutName)
    }
    if profile.members.filter({ $0.isYou == true }).count > 1 {
        errors.append(.severalYou)
    }
    return errors
}

/// The problems of a member: a name, an income that is not negative (forms pass -1 for text that is no amount), and a name and an amount above zero for every named income.
func memberErrors(_ member: Member) -> [FormError] {
    var errors: [FormError] = []
    if isBlank(member.name) {
        errors.append(.noName)
    }
    if member.income < 0 {
        errors.append(.badAmount)
    }
    if (member.incomes ?? []).contains(where: { isBlank($0.name) || $0.amount <= 0 }) {
        errors.append(.incomeWithoutName)
    }
    return errors
}

/// The problems of a plan: a name, a valid start month, an end that is valid and not before the start, at least one entry.
func planErrors(_ plan: Plan) -> [FormError] {
    var errors: [FormError] = []
    if isBlank(plan.name) {
        errors.append(.noName)
    }
    if yearMonth(plan.startMonth) == nil || plan.endMonth.map({ yearMonth($0) == nil }) == true {
        errors.append(.badMonth)
    } else if let end = plan.endMonth, monthIndex(end) < monthIndex(plan.startMonth) {
        errors.append(.endBeforeStart)
    }
    if plan.entries.isEmpty {
        errors.append(.noEntries)
    }
    return errors
}

/// The problems of a plan entry: a name and an amount above zero.
func entryErrors(_ entry: Entry) -> [FormError] {
    var errors: [FormError] = []
    if isBlank(entry.name) {
        errors.append(.noName)
    }
    if entry.amount <= 0 {
        errors.append(.noAmount)
    }
    return errors
}

/// The problems of a payment: an amount above zero, a valid date, and for recurring payments an interval of at least
/// one month and a valid end month that is not before the month of the first payment. The name is optional.
func paymentErrors(_ payment: Payment) -> [FormError] {
    var errors: [FormError] = []
    if payment.amount <= 0 {
        errors.append(.noAmount)
    }
    if parseDay(payment.date) == nil {
        errors.append(.badDate)
    }
    if let every = payment.every, every < 1 {
        errors.append(.badInterval)
    }
    if let end = payment.end {
        if yearMonth(end) == nil {
            errors.append(.badMonth)
        } else if parseDay(payment.date) != nil, monthIndex(end) < monthIndex(payment.date) {
            errors.append(.endBeforeStart)
        }
    }
    return errors
}
