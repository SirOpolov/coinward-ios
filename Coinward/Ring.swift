import SwiftUI

/// The amounts a ring shows, in cents, for a month or a year.
struct RingTotals: Equatable {
    var income = 0
    var carryIn = 0
    var overspendIn = 0
    var fixed = 0
    var spent = 0
    var saved = 0

    var left: Int {
        income + carryIn - overspendIn - fixed - spent - saved
    }

    /// How much more was used than was available, as a positive amount. Zero when something is left.
    var overspent: Int {
        max(-left, 0)
    }
}

extension RingTotals {
    /// The ring of one month.
    init(_ totals: MonthTotals) {
        self.init(income: totals.income, carryIn: totals.carryIn, overspendIn: totals.overspendIn, fixed: totals.fixed, spent: totals.spent, saved: totals.saving)
    }

    /// The ring of one year, carried in from December of the year before.
    init(_ totals: YearTotals) {
        self.init(income: totals.income, carryIn: totals.carryIn, overspendIn: totals.overspendIn, fixed: totals.fixed, spent: totals.spent, saved: totals.saving)
    }
}

/// One arc of a ring from `start` to `end`, both fractions of the full circle from 0 to 1.
struct RingSegment: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case income, carry, overspend, fixed, spent, saved, left
    }

    var kind: Kind
    var start: Double
    var end: Double

    var id: Kind { kind }
}

/// A ring in two layers. `track` is the money that came in: green income, then blue carry in.
/// `segments` is where it went: red overspend carried in, orange fixed costs, yellow spent, purple saved, then grey for what is left.
struct RingGeometry: Equatable {
    var track: [RingSegment] = []
    var segments: [RingSegment] = []

    var isEmpty: Bool {
        track.isEmpty && segments.isEmpty
    }
}

/// The arcs of a ring. The full circle is the larger of the money available (income plus carry in) and the money used
/// (overspend carried in, fixed costs, spent and saved), so nothing ever runs past the circle: when more was used than available,
/// the track stays short and the uses fill the circle without a grey part. Negative amounts count as zero,
/// zero amounts get no segment, and a ring without any money has no segments at all.
func ringGeometry(_ totals: RingTotals) -> RingGeometry {
    let income = max(totals.income, 0)
    let carry = max(totals.carryIn, 0)
    let overspend = max(totals.overspendIn, 0)
    let fixed = max(totals.fixed, 0)
    let spent = max(totals.spent, 0)
    let saved = max(totals.saved, 0)
    let available = income + carry
    let used = overspend + fixed + spent + saved
    let whole = max(available, used)
    guard whole > 0 else { return RingGeometry() }

    func lay(_ parts: [(RingSegment.Kind, Int)]) -> [RingSegment] {
        var result: [RingSegment] = []
        var position = 0
        for (kind, amount) in parts where amount > 0 {
            let start = Double(position) / Double(whole)
            position += amount
            result.append(RingSegment(kind: kind, start: start, end: Double(position) / Double(whole)))
        }
        return result
    }

    return RingGeometry(
        track: lay([(.income, income), (.carry, carry)]),
        segments: lay([(.overspend, overspend), (.fixed, fixed), (.spent, spent), (.saved, saved), (.left, max(available - used, 0))])
    )
}

/// What a ring shows as one sentence for VoiceOver, like "Income 2.000,00 €, spent 800,00 €, saved 200,00 €, left 1.000,00 €".
/// Fixed costs, carry and overspend carried in are only read when they are not zero.
func ringSummary(_ totals: RingTotals, currency: String) -> String {
    var parts = [tr("Income \(formatCents(totals.income, currency: currency))")]
    if totals.fixed > 0 {
        parts.append(tr("fixed costs \(formatCents(totals.fixed, currency: currency))"))
    }
    parts.append(tr("spent \(formatCents(totals.spent, currency: currency))"))
    parts.append(tr("saved \(formatCents(totals.saved, currency: currency))"))
    if totals.carryIn > 0 {
        parts.append(tr("carried in \(formatCents(totals.carryIn, currency: currency))"))
    }
    if totals.overspendIn > 0 {
        parts.append(tr("overspend carried in \(formatCents(totals.overspendIn, currency: currency))"))
    }
    if totals.left < 0 {
        parts.append(tr("overspent by \(formatCents(totals.overspent, currency: currency))"))
    } else {
        parts.append(tr("left \(formatCents(totals.left, currency: currency))"))
    }
    return parts.joined(separator: ", ")
}

/// The fill colour of a ring segment.
func ringColor(_ kind: RingSegment.Kind) -> Color {
    switch kind {
    case .income: .income
    case .carry: .carry
    case .overspend: .overspend
    case .fixed: .fixedCost
    case .spent: .spending
    case .saved: .saving
    case .left: .leftOver
    }
}

/// The localized name of a ring segment for legends.
func ringName(_ kind: RingSegment.Kind) -> String {
    switch kind {
    case .income: tr("Income")
    case .carry: tr("Carried in")
    case .overspend: tr("Overspend carried in")
    case .fixed: tr("Fixed costs")
    case .spent: tr("Spent")
    case .saved: tr("Saved")
    case .left: tr("Left")
    }
}

/// The drawn arcs of a ring without any text: a thin outer track and a thick inner ring, starting at 12 o'clock.
struct RingArcs: View {
    let geometry: RingGeometry
    var lineWidth: CGFloat = 22

    var body: some View {
        let trackWidth = max(lineWidth * 0.3, 2)
        let gap = max(lineWidth * 0.15, 1)
        ZStack {
            arcs(geometry.track, width: trackWidth)
                .padding(trackWidth / 2)
            arcs(geometry.segments, width: lineWidth)
                .padding(trackWidth + gap + lineWidth / 2)
        }
        .rotationEffect(.degrees(-90))
        .animation(.smooth, value: geometry)
        .accessibilityHidden(true)
    }

    private func arcs(_ segments: [RingSegment], width: CGFloat) -> some View {
        let spacing = segments.count > 1 ? 0.004 : 0
        return ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.15), lineWidth: width)
            ForEach(segments) { segment in
                Circle()
                    .trim(from: segment.start, to: max(segment.start, segment.end - spacing))
                    .stroke(ringColor(segment.kind), style: StrokeStyle(lineWidth: width, lineCap: .butt))
            }
        }
    }
}

/// A month or year ring with income and spending in the centre, read by VoiceOver as one summary.
struct RingView: View {
    let totals: RingTotals
    let currency: String
    let title: String
    @ScaledMetric(relativeTo: .body) private var lineWidth: CGFloat = 22

    var body: some View {
        ZStack {
            RingArcs(geometry: ringGeometry(totals), lineWidth: lineWidth)
            VStack(spacing: 2) {
                Text(verbatim: formatCents(totals.income, currency: currency))
                    .font(.title2.bold())
                    .foregroundStyle(Color.incomeText)
                Text("Income")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: formatCents(totals.spent, currency: currency))
                    .font(.headline)
                    .foregroundStyle(Color.spendingText)
                    .padding(.top, 6)
                Text("Spent")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(lineWidth * 2.2)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 280)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: ringSummary(totals, currency: currency)))
    }
}

/// The colours of a ring with their names, only for the parts that are not zero.
struct RingLegend: View {
    let geometry: RingGeometry

    var body: some View {
        let kinds = RingSegment.Kind.allCases.filter { kind in
            geometry.track.contains { $0.kind == kind } || geometry.segments.contains { $0.kind == kind }
        }
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                items(kinds)
            }
            VStack(alignment: .leading, spacing: 6) {
                items(kinds)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func items(_ kinds: [RingSegment.Kind]) -> some View {
        ForEach(kinds, id: \.self) { kind in
            HStack(spacing: 4) {
                Circle()
                    .fill(ringColor(kind))
                    .frame(width: 8, height: 8)
                Text(verbatim: ringName(kind))
            }
        }
    }
}
