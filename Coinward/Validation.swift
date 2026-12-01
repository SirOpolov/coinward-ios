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
    case noSharers
    case splitMismatch
    case badHandle
    case badIBAN
    case badBIC
    case badLink
    case noInstructions
    case shortPassword
    case passwordMismatch

    /// The text shown under the field.
    var message: String {
        switch self {
        case .noName: tr("Enter a name.")
        case .noMembers: tr("Add at least one member.")
        case .memberWithoutName: tr("Every member needs a name.")
        case .severalYou: tr("Only one member can be you.")
        case .incomeWithoutName: tr("Every income needs a name and an amount.")
        case .noAmount: tr("Enter an amount above zero.")
        case .badAmount: tr("Enter a valid amount.")
        case .badMonth: tr("Choose a valid month.")
        case .endBeforeStart: tr("The end must not be before the start.")
        case .noEntries: tr("Add at least one entry.")
        case .badDate: tr("Choose a valid date.")
        case .badInterval: tr("The interval must be at least one month.")
        case .noSharers: tr("Choose at least one member to share with.")
        case .splitMismatch: tr("The shares must add up to the amount.")
        case .badHandle: tr("Enter a valid username.")
        case .badIBAN: tr("Enter a valid IBAN.")
        case .badBIC: tr("Enter a valid BIC or leave it empty.")
        case .badLink: tr("Enter a link that starts with https://.")
        case .noInstructions: tr("Describe how to pay, like cash.")
        case .shortPassword: tr("Use at least \(minimumPasswordLength) characters.")
        case .passwordMismatch: tr("The passwords do not match.")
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
    if let starts = profile.starts, let expires = profile.expires, expires < starts {
        errors.append(.endBeforeStart)
    }
    if (profile.limit ?? 0) < 0 {
        errors.append(.badAmount)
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

/// The problems of a plan item: a name, an amount above zero, valid months and an end that is not before the start.
func itemErrors(_ item: PlanItem) -> [FormError] {
    entryErrors(item.entry) + planErrors(item.plan).filter { $0 == .badMonth || $0 == .endBeforeStart }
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

/// The problems of a split cost: an amount above zero, a valid date, at least one member to share with,
/// and custom shares that are valid amounts and add up to the amount. The name is optional.
func costErrors(_ cost: Cost) -> [FormError] {
    var errors: [FormError] = []
    if cost.amount <= 0 {
        errors.append(.noAmount)
    }
    if parseDay(cost.date) == nil {
        errors.append(.badDate)
    }
    if cost.between.isEmpty {
        errors.append(.noSharers)
    }
    if let split = cost.split {
        if split.values.contains(where: { $0 < 0 }) {
            errors.append(.badAmount)
        } else if cost.amount > 0, !cost.between.isEmpty, split.values.reduce(0, +) != cost.amount {
            errors.append(.splitMismatch)
        }
    }
    return errors
}

/// The problems of a backup password typed twice: long enough and the same both times.
func backupPasswordErrors(_ password: String, _ repeated: String) -> [FormError] {
    var errors: [FormError] = []
    if password.count < minimumPasswordLength {
        errors.append(.shortPassword)
    }
    if password != repeated {
        errors.append(.passwordMismatch)
    }
    return errors
}
