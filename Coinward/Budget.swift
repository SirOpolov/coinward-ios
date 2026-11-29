import Foundation

struct MonthSummary {
    let income: Int
    let spending: Int
    let saving: Int
    let paid: Int
    let left: Int
}

enum Budget {
    static func summary(profile: Profile, year: Int, month: Int) -> MonthSummary {
        let ym = ymString(year: year, month: month)

        var income = 0
        var spending = 0
        var saving = 0

        for plan in profile.plans {
            guard plan.startMonth <= ym else { continue }
            if let end = plan.endMonth, end < ym { continue }

            for entry in plan.entries {
                switch entry.kind {
                case "income": income += entry.amount
                case "spending": spending += entry.amount
                case "saving": saving += entry.amount
                default: break
                }
            }
        }

        let paid = paymentsForMonth(profile: profile, year: year, month: month)
            .reduce(0) { $0 + $1.amount }

        let left = income - paid - saving

        return MonthSummary(income: income, spending: spending, saving: saving, paid: paid, left: left)
    }

    static func paymentsForMonth(profile: Profile, year: Int, month: Int) -> [Payment] {
        let calendar = Calendar.current
        let ym = ymString(year: year, month: month)

        return profile.payments.filter { payment in
            if !payment.isRecurring {
                let c = calendar.dateComponents([.year, .month], from: payment.date)
                return c.year == year && c.month == month
            }

            let start = calendar.dateComponents([.year, .month], from: payment.date)
            guard let sy = start.year, let sm = start.month else { return false }
            let startYm = ymString(year: sy, month: sm)
            guard ym >= startYm else { return false }
            if let end = payment.recurringEnd, ym > end { return false }

            let startMonths = sy * 12 + sm
            let currentMonths = year * 12 + month
            return (currentMonths - startMonths) % payment.intervalMonths == 0
        }
    }

    static func yearSummary(profile: Profile, year: Int) -> MonthSummary {
        var totalIncome = 0
        var totalSpending = 0
        var totalSaving = 0
        var totalPaid = 0

        for month in 1...12 {
            let s = summary(profile: profile, year: year, month: month)
            totalIncome += s.income
            totalSpending += s.spending
            totalSaving += s.saving
            totalPaid += s.paid
        }

        return MonthSummary(
            income: totalIncome,
            spending: totalSpending,
            saving: totalSaving,
            paid: totalPaid,
            left: totalIncome - totalPaid - totalSaving
        )
    }

    static func currentYearMonth() -> (Int, Int) {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return (c.year ?? 2026, c.month ?? 1)
    }

    static func ymString(year: Int, month: Int) -> String {
        String(format: "%04d-%02d", year, month)
    }
}
