import SwiftUI
import UIKit

/// A file name without characters that file systems reject.
func fileName(_ text: String) -> String {
    let clean = text.map { "/\\:?*\"<>|".contains($0) ? "-" : String($0) }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    return clean.isEmpty ? "Coinward" : clean
}

/// Renders a view as a PNG file in the temporary folder at twice its size. Nil when rendering or writing fails.
@MainActor
func renderPNG<V: View>(_ view: V, name: String) -> URL? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let data = renderer.uiImage?.pngData() else { return nil }
    let url = URL.temporaryDirectory.appending(path: "\(fileName(name)).png")
    do {
        try data.write(to: url, options: [.atomic, .completeFileProtection])
    } catch {
        return nil
    }
    return url
}

/// Renders a view as a one page PDF in the temporary folder, the page as large as the view. Text and shapes stay
/// sharp at any zoom. Nil when the file cannot be created.
@MainActor
func renderPDF<V: View>(_ view: V, name: String) -> URL? {
    let url = URL.temporaryDirectory.appending(path: "\(fileName(name)).pdf")
    let renderer = ImageRenderer(content: view)
    var written = false
    renderer.render { size, draw in
        var box = CGRect(origin: .zero, size: size)
        guard let consumer = CGDataConsumer(url: url as CFURL), let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
        context.beginPDFPage(nil)
        draw(context)
        context.endPDFPage()
        context.closePDF()
        written = true
    }
    return written ? url : nil
}

/// An exported page: white, as wide as A4, with a title, the content and the export date.
struct ReportPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: subtitle)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text(verbatim: title)
                    .font(.largeTitle.bold())
            }
            content
            Divider()
            Text(verbatim: tr("Created with Coinward on \(longDayName(isoDay(.now)))"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(40)
        .frame(width: 595, alignment: .leading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

/// One line of a report: an optional colour dot, a name and an amount.
struct ReportLine: View {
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

/// The ring of a report with income and spending in the centre and every amount next to it.
struct ReportRing: View {
    let totals: RingTotals
    let currency: String

    var body: some View {
        HStack(alignment: .center, spacing: 32) {
            ZStack {
                RingArcs(geometry: ringGeometry(totals), lineWidth: 22)
                VStack(spacing: 2) {
                    Text(verbatim: formatCents(totals.income, currency: currency))
                        .font(.title3.bold())
                        .foregroundStyle(Color.incomeText)
                    Text(verbatim: ringName(.income))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(verbatim: formatCents(totals.spent, currency: currency))
                        .font(.headline)
                        .foregroundStyle(Color.spendingText)
                        .padding(.top, 4)
                    Text(verbatim: ringName(.spent))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(48)
            }
            .frame(width: 200, height: 200)
            VStack(alignment: .leading, spacing: 10) {
                ReportLine(title: ringName(.income), amount: totals.income, currency: currency, color: .income, textColor: .incomeText)
                if totals.carryIn > 0 {
                    ReportLine(title: ringName(.carry), amount: totals.carryIn, currency: currency, color: .carry, textColor: .carryText)
                }
                if totals.overspendIn > 0 {
                    ReportLine(title: ringName(.overspend), amount: totals.overspendIn, currency: currency, color: .overspend, textColor: .overspendText)
                }
                if totals.fixed > 0 {
                    ReportLine(title: ringName(.fixed), amount: totals.fixed, currency: currency, color: .fixedCost, textColor: .fixedCostText)
                }
                ReportLine(title: ringName(.spent), amount: totals.spent, currency: currency, color: .spending, textColor: .spendingText)
                ReportLine(title: ringName(.saved), amount: totals.saved, currency: currency, color: .saving, textColor: .savingText)
                Divider()
                if totals.left < 0 {
                    ReportLine(title: tr("Overspent"), amount: totals.overspent, currency: currency, color: .overspend, textColor: .overspendText, bold: true)
                } else {
                    ReportLine(title: ringName(.left), amount: totals.left, currency: currency, color: .leftOver, bold: true)
                }
            }
        }
    }
}

/// A month as an exported page: its ring and numbers on their own, what earlier months carried in, and every payment by day.
struct MonthReport: View {
    let profile: Profile
    let value: String

    var body: some View {
        let totals = month(profile, value)
        let days = timeline(profile.payments, value)
        ReportPage(title: monthName(value), subtitle: profile.name) {
            ReportRing(totals: RingTotals(totals.withoutCarry), currency: profile.currency)
            if totals.carryIn > 0 || totals.overspendIn > 0 {
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: tr("Earlier Months"))
                        .font(.title3.bold())
                    if totals.carryIn > 0 {
                        ReportLine(title: ringName(.carry), amount: totals.carryIn, currency: profile.currency, color: .carry, textColor: .carryText)
                    }
                    if totals.overspendIn > 0 {
                        ReportLine(title: ringName(.overspend), amount: totals.overspendIn, currency: profile.currency, color: .overspend, textColor: .overspendText)
                    }
                    ReportLine(title: tr("Left with earlier months"), amount: totals.left, currency: profile.currency, textColor: totals.left < 0 ? Color.overspendText : Color.primary, bold: true)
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
                            Text(verbatim: formatCents(day.total, currency: profile.currency))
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
                                Text(verbatim: formatCents(payment.amount, currency: profile.currency))
                                    .foregroundStyle(Color.spendingText)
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

/// A year as an exported page: the year ring and numbers, savings of all time, and a table of the twelve months, each on its own.
struct YearReport: View {
    let profile: Profile
    let value: Int

    var body: some View {
        let totals = year(profile, value)
        let now = isoMonth(.now)
        let until = value >= (yearMonth(now)?.year ?? value) ? ym(year: value, month: 12) : now
        ReportPage(title: String(value), subtitle: profile.name) {
            ReportRing(totals: RingTotals(totals), currency: profile.currency)
            ReportLine(title: tr("Saved all time"), amount: savedTotal(profile, upTo: until), currency: profile.currency, color: .saving, textColor: .savingText)
            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(verbatim: tr("Month"))
                        .gridColumnAlignment(.leading)
                    Text(verbatim: ringName(.income))
                    Text(verbatim: ringName(.fixed))
                    Text(verbatim: ringName(.spent))
                    Text(verbatim: ringName(.saved))
                    Text(verbatim: ringName(.left))
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                Divider()
                ForEach(totals.months, id: \.month) { item in
                    GridRow {
                        Text(verbatim: monthName(item.month))
                        Text(verbatim: formatCents(item.income, currency: profile.currency))
                        Text(verbatim: formatCents(item.fixed, currency: profile.currency))
                        Text(verbatim: formatCents(item.spent, currency: profile.currency))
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

/// A sheet that renders a report once, shows a preview and shares it as PDF or PNG.
struct ExportSheet<Report: View>: View {
    let name: String
    let report: Report
    @Environment(\.dismiss) private var dismiss
    @State private var format = "pdf"
    @State private var pdf: URL?
    @State private var png: URL?
    @State private var preview: UIImage?
    @State private var done = false

    var body: some View {
        let file = format == "pdf" ? pdf : png
        NavigationStack {
            ScrollView {
                if let preview {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 8))
                        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                        .padding()
                        .accessibilityLabel(Text("Preview of \(name)"))
                } else if done {
                    ContentUnavailableView("Export failed", systemImage: "exclamationmark.triangle", description: Text("The report could not be created. Try again."))
                } else {
                    ProgressView()
                        .padding(60)
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                    Picker("Format", selection: $format) {
                        Text(verbatim: "PDF").tag("pdf")
                        Text(verbatim: "PNG").tag("png")
                    }
                    .pickerStyle(.segmented)
                    if let file {
                        ShareLink(item: file) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
                .padding()
            }
            .sensoryFeedback(.selection, trigger: format)
            .task {
                render()
            }
        }
    }

    private func render() {
        let page = report.environment(\.locale, appLocale())
        pdf = renderPDF(page, name: name)
        png = renderPNG(page, name: name)
        preview = png.flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
        done = true
    }
}
