import SwiftUI
import UIKit
import GlassUI
import GlassExport

/// The Coinward logo and name at the top of every report.
struct ReportBranding: View {
    var body: some View {
        HStack(spacing: 12) {
            AppLogo(size: 40)
            Text(verbatim: "Coinward")
                .font(.title2.bold())
                .foregroundStyle(Color.brandGround)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The footer of every Coinward report: the app and the day of the export.
func reportFooter() -> String {
    tr("Created with Coinward on \(longDayName(isoDay(.now)))")
}

/// One line of a report: an optional colour dot, a name and an amount.
struct AmountLine: View {
    let title: String
    let amount: Int
    let currency: String
    var color: Color?
    var textColor: Color = .primary
    var bold = false

    var body: some View {
        HStack(spacing: 8) {
            if let color {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
            }
            Text(verbatim: title)
            Spacer(minLength: 16)
            Text(verbatim: formatCents(amount, currency: currency))
                .foregroundStyle(textColor)
                .monospacedDigit()
        }
        .font(bold ? .body.bold() : .body)
    }
}

/// The ring of a report with what is left in the centre and every amount next to it.
struct ReportRing: View {
    let totals: RingTotals
    let currency: String

    var body: some View {
        HStack(alignment: .center, spacing: 32) {
            ZStack {
                RingArcs(geometry: ringGeometry(totals), lineWidth: 22)
                VStack(spacing: 2) {
                    Text(verbatim: formatCents(totals.left < 0 ? totals.overspent : totals.left, currency: currency))
                        .font(.title3.bold())
                        .foregroundStyle(totals.left < 0 ? Color.overspendText : Color.primary)
                    Text(verbatim: totals.left < 0 ? tr("Overspent") : tr("Left"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(40)
            }
            .frame(width: 200, height: 200)
            VStack(alignment: .leading, spacing: 10) {
                AmountLine(title: tr("Income"), amount: totals.income, currency: currency, color: .clear, textColor: .incomeText)
                if totals.carryIn > 0 {
                    AmountLine(title: tr("Carried in"), amount: totals.carryIn, currency: currency, color: .clear, textColor: .carryText)
                }
                if totals.overspendIn > 0 {
                    AmountLine(title: ringName(.overspendIn), amount: totals.overspendIn, currency: currency, color: ringColor(.overspendIn), textColor: .overspendText)
                }
                AmountLine(title: ringName(.fixed), amount: totals.fixed, currency: currency, color: .fixedCost, textColor: .fixedCostText)
                AmountLine(title: ringName(.spent), amount: totals.spent, currency: currency, color: .spending, textColor: .spendingText)
                AmountLine(title: ringName(.saved), amount: totals.saved, currency: currency, color: .saving, textColor: .savingText)
                Divider()
                if totals.left < 0 {
                    AmountLine(title: ringName(.overspent), amount: totals.overspent, currency: currency, color: .overspend, textColor: .overspendText, bold: true)
                } else {
                    AmountLine(title: tr("Left"), amount: totals.left, currency: currency, color: .income, bold: true)
                }
            }
        }
    }
}

/// A month as an exported page: branding, its ring and numbers, plan entries, what earlier months carried in, and every payment by day.
struct MonthReport: View {
    let profile: Profile
    let value: String

    var body: some View {
        let totals = month(profile, value)
        let days = timeline(profile.payments, value)
        let incomes = incomeEntries(profile, value)
        let fixed = fixedEntries(profile, value)
        let savings = savingEntries(profile, value)
        ReportPage(title: monthName(value), subtitle: profile.name, footer: reportFooter()) {
            ReportBranding()
            ReportRing(totals: RingTotals(totals), currency: profile.currency)
            if !incomes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: tr("Income"))
                        .font(.title3.bold())
                    ForEach(incomes) { entry in
                        AmountLine(title: entry.name.isEmpty ? tr("Income") : entry.name, amount: entry.amount, currency: profile.currency, textColor: .incomeText)
                    }
                }
            }
            if !fixed.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: tr("Fixed Costs"))
                        .font(.title3.bold())
                    ForEach(fixed) { entry in
                        AmountLine(title: entry.name.isEmpty ? tr("Fixed cost") : entry.name, amount: entry.amount, currency: profile.currency, textColor: .fixedCostText)
                    }
                }
            }
            if !savings.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: tr("Savings"))
                        .font(.title3.bold())
                    ForEach(savings) { entry in
                        AmountLine(title: entry.name.isEmpty ? tr("Saving") : entry.name, amount: entry.amount, currency: profile.currency, textColor: .savingText)
                    }
                }
            }
            if totals.carryIn > 0 || totals.overspendIn > 0 {
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: tr("Earlier Months"))
                        .font(.title3.bold())
                    if totals.carryIn > 0 {
                        AmountLine(title: tr("Carried in"), amount: totals.carryIn, currency: profile.currency, textColor: .carryText)
                    }
                    if totals.overspendIn > 0 {
                        AmountLine(title: ringName(.overspendIn), amount: totals.overspendIn, currency: profile.currency, color: ringColor(.overspendIn), textColor: .overspendText)
                    }
                    AmountLine(title: tr("Left with earlier months"), amount: totals.left, currency: profile.currency, textColor: totals.left < 0 ? Color.overspendText : Color.primary, bold: true)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: tr("Payments"))
                    .font(.title3.bold())
                if days.isEmpty {
                    Text(verbatim: tr("No payments this month."))
                        .foregroundStyle(.secondary)
                }
                ForEach(days) { day in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(verbatim: dayName(day.day))
                            Spacer()
                            Text(verbatim: signedCents(day.total, currency: profile.currency))
                                .monospacedDigit()
                        }
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                        ForEach(day.payments) { payment in
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: payment.name)
                                    let detail = paymentDetail(payment)
                                    if !detail.isEmpty {
                                        Text(verbatim: detail)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 16)
                                Text(verbatim: signedCents(payment.signedAmount, currency: profile.currency))
                                    .foregroundStyle(payment.isIncoming == true ? Color.incomeText : Color.spendingText)
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
        }
    }
}

extension MonthReport {
    /// The category of a payment and, in profiles with several members, who paid it.
    func paymentDetail(_ payment: Payment) -> String {
        var parts: [String] = []
        if let category = payment.category {
            parts.append(category)
        }
        if profile.members.count > 1, let member = profile.members.first(where: { $0.id == payment.memberId }) {
            parts.append(member.name)
        }
        return parts.joined(separator: ", ")
    }
}

/// A year as an exported page: branding, the year ring and numbers, savings of all time, and a table of the twelve months.
struct YearReport: View {
    let profile: Profile
    let value: Int

    var body: some View {
        let totals = year(profile, value)
        let now = isoMonth(.now)
        let until = value >= (yearMonth(now)?.year ?? value) ? ym(year: value, month: 12) : now
        ReportPage(title: String(value), subtitle: profile.name, footer: reportFooter()) {
            ReportBranding()
            ReportRing(totals: RingTotals(totals), currency: profile.currency)
            AmountLine(title: tr("Saved all time"), amount: savedTotal(profile, upTo: until), currency: profile.currency, color: .saving, textColor: .savingText)
            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(verbatim: tr("Month"))
                        .gridColumnAlignment(.leading)
                    Text(verbatim: tr("Income"))
                    Text(verbatim: tr("Spending"))
                    Text(verbatim: ringName(.saved))
                    Text(verbatim: tr("Left"))
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                Divider()
                ForEach(totals.months, id: \.month) { item in
                    GridRow {
                        Text(verbatim: monthName(item.month))
                        Text(verbatim: formatCents(item.income, currency: profile.currency))
                        Text(verbatim: formatCents(item.spending, currency: profile.currency))
                        Text(verbatim: formatCents(item.saving, currency: profile.currency))
                        Text(verbatim: formatCents(item.withoutCarry.left, currency: profile.currency))
                            .foregroundStyle(item.withoutCarry.left < 0 ? Color.overspendText : Color.primary)
                    }
                    .font(.caption)
                    .monospacedDigit()
                }
            }
        }
    }
}
