import SwiftUI
import Charts

struct OverviewView: View {
    let profile: Profile
    @State private var selectedYear: Int
    @State private var selectedMonth: Int

    init(profile: Profile) {
        self.profile = profile
        let (y, m) = Budget.currentYearMonth()
        _selectedYear = State(initialValue: y)
        _selectedMonth = State(initialValue: m)
    }

    var summary: MonthSummary {
        Budget.summary(profile: profile, year: selectedYear, month: selectedMonth)
    }

    var yearSummary: MonthSummary {
        Budget.yearSummary(profile: profile, year: selectedYear)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    yearPicker
                    yearRing
                    monthGrid
                    monthDetail
                }
                .padding()
            }
            .navigationTitle(profile.name)
        }
    }

    private var yearPicker: some View {
        HStack {
            Button { selectedYear -= 1 } label: {
                Image(systemName: "chevron.left")
            }
            Text(verbatim: "\(selectedYear)")
                .font(.title2.bold())
            Button { selectedYear += 1 } label: {
                Image(systemName: "chevron.right")
            }
        }
    }

    private var yearRing: some View {
        let s = yearSummary
        let hasData = s.income > 0 || s.paid > 0 || s.saving > 0

        return VStack {
            if hasData {
                Chart {
                    if s.paid > 0 {
                        SectorMark(angle: .value("Spent", s.paid), innerRadius: .ratio(0.6), angularInset: 1)
                            .foregroundStyle(Theme.spending)
                    }
                    if s.saving > 0 {
                        SectorMark(angle: .value("Saved", s.saving), innerRadius: .ratio(0.6), angularInset: 1)
                            .foregroundStyle(Theme.saving)
                    }
                    if s.left > 0 {
                        SectorMark(angle: .value("Left", s.left), innerRadius: .ratio(0.6), angularInset: 1)
                            .foregroundStyle(Theme.left)
                    }
                    if s.left < 0 {
                        SectorMark(angle: .value("Overspent", -s.left), innerRadius: .ratio(0.6), angularInset: 1)
                            .foregroundStyle(Theme.overspend)
                    }
                }
                .frame(height: 200)
                .chartLegend(.hidden)
                .overlay {
                    VStack(spacing: 2) {
                        Text(Format.cents(s.income, currency: profile.currency))
                            .font(.title3.bold())
                            .foregroundStyle(Theme.incomeText)
                        Text("Income")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "chart.pie")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No data yet")
                        .foregroundStyle(.secondary)
                }
                .frame(height: 200)
            }
        }
    }

    private var monthGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
            ForEach(1...12, id: \.self) { month in
                Button {
                    selectedMonth = month
                } label: {
                    let s = Budget.summary(profile: profile, year: selectedYear, month: month)
                    VStack(spacing: 4) {
                        Text(Format.shortMonth(month: month))
                            .font(.caption.bold())
                        if s.income > 0 || s.paid > 0 {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(s.left >= 0 ? Theme.income : Theme.overspend)
                                .frame(height: 4)
                        }
                    }
                    .padding(8)
                    .background(selectedMonth == month ? Color.accentColor.opacity(0.1) : Color.clear)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var monthDetail: some View {
        let s = summary

        return VStack(alignment: .leading, spacing: 16) {
            Text(Format.monthName(year: selectedYear, month: selectedMonth))
                .font(.title3.bold())

            HStack(spacing: 12) {
                StatTile(title: "Income", amount: s.income, currency: profile.currency, color: Theme.income)
                StatTile(title: "Spent", amount: s.paid, currency: profile.currency, color: Theme.spending)
            }
            HStack(spacing: 12) {
                StatTile(title: "Saved", amount: s.saving, currency: profile.currency, color: Theme.saving)
                StatTile(title: "Left", amount: s.left, currency: profile.currency,
                         color: s.left >= 0 ? Theme.left : Theme.overspend)
            }

            let payments = Budget.paymentsForMonth(profile: profile, year: selectedYear, month: selectedMonth)
            if !payments.isEmpty {
                Text("Payments")
                    .font(.headline)
                    .padding(.top, 4)
                ForEach(payments, id: \.id) { payment in
                    HStack {
                        Text(payment.name)
                        Spacer()
                        Text(Format.cents(payment.amount, currency: profile.currency))
                            .foregroundStyle(Theme.spendingText)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

struct StatTile: View {
    let title: String
    let amount: Int
    let currency: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Format.cents(amount, currency: currency))
                .font(.title3.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.1))
        .cornerRadius(16)
    }
}
