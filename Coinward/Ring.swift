import SwiftUI

/// The amounts a ring shows, in cents, for a month or a year. `spent` is everything spent: fixed costs and expenses.
struct RingTotals: Equatable {
    var income = 0
    var carryIn = 0
    var overspendIn = 0
    var spent = 0
    var saved = 0

    var left: Int {
        income + carryIn - overspendIn - spent - saved
    }

    /// How much more was used than was available, as a positive amount. Zero when something is left.
    var overspent: Int {
        max(-left, 0)
    }
}

extension RingTotals {
    /// The ring of one month, fixed costs and expenses together as spending.
    init(_ totals: MonthTotals) {
        self.init(income: totals.income, carryIn: totals.carryIn, overspendIn: totals.overspendIn, spent: totals.spending, saved: totals.saving)
    }

    /// The ring of one year, carried in from December of the year before.
    init(_ totals: YearTotals) {
        self.init(income: totals.income, carryIn: totals.carryIn, overspendIn: totals.overspendIn, spent: totals.spending, saved: totals.saving)
    }
}

/// One arc of a ring from `start` to `end`, both fractions of the full circle from 0 to 1.
struct RingSegment: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case overspendIn, spent, saved, carried, left, overspent
    }

    var kind: Kind
    var start: Double
    var end: Double

    var id: Kind { kind }
}

/// The arcs of one ring.
struct RingGeometry: Equatable {
    var segments: [RingSegment] = []

    var isEmpty: Bool {
        segments.isEmpty
    }
}

/// The arcs of a single ring that shows where the money went.
///
/// The money available is income plus carry in, the money used is overspend carried in, spending and saving.
/// The full circle is the larger of both. The uses fill the circle in that order up to the money available.
/// What is left is split in two: money carried in from earlier months (grey) and fresh money that came in this
/// month or year (green). Spending uses carried money first, so fresh money stays green until the carry is gone.
/// Whatever was used beyond the money available is one red overspent arc at the end.
/// Negative amounts count as zero, zero amounts get no arc, and a ring without any money has no arcs.
func ringGeometry(_ totals: RingTotals) -> RingGeometry {
    let income = max(totals.income, 0)
    let carry = max(totals.carryIn, 0)
    let available = income + carry
    let uses: [(RingSegment.Kind, Int)] = [
        (.overspendIn, max(totals.overspendIn, 0)),
        (.spent, max(totals.spent, 0)),
        (.saved, max(totals.saved, 0)),
    ]
    let used = uses.reduce(0) { $0 + $1.1 }
    let whole = max(available, used)
    guard whole > 0 else { return RingGeometry() }

    var segments: [RingSegment] = []
    var position = 0
    func add(_ kind: RingSegment.Kind, _ amount: Int) {
        guard amount > 0 else { return }
        let start = Double(position) / Double(whole)
        position += amount
        segments.append(RingSegment(kind: kind, start: start, end: Double(position) / Double(whole)))
    }
    for (kind, amount) in uses {
        add(kind, min(amount, available - position))
    }
    let carried = max(carry - used, 0)
    add(.carried, carried)
    add(.left, max(available - used, 0) - carried)
    add(.overspent, used - available)
    return RingGeometry(segments: segments)
}

/// What a ring shows as one sentence for VoiceOver, like "Income 2.000,00 €, spending 800,00 €, saved 200,00 €, left 1.000,00 €".
/// Carry and overspend carried in are only read when they are not zero.
func ringSummary(_ totals: RingTotals, currency: String) -> String {
    var parts = [
        tr("Income \(formatCents(totals.income, currency: currency))"),
        tr("spending \(formatCents(totals.spent, currency: currency))"),
        tr("saved \(formatCents(totals.saved, currency: currency))"),
    ]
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

/// The arc of `kind`, or an empty arc where it would start when the ring has none of it.
func ringArc(_ geometry: RingGeometry, _ kind: RingSegment.Kind) -> RingSegment {
    if let segment = geometry.segments.first(where: { $0.kind == kind }) {
        return segment
    }
    let order = RingSegment.Kind.allCases
    let position = geometry.segments.last { order.firstIndex(of: $0.kind) ?? 0 < order.firstIndex(of: kind) ?? 0 }?.end ?? 0
    return RingSegment(kind: kind, start: position, end: position)
}

/// The fill colour of a ring segment.
func ringColor(_ kind: RingSegment.Kind) -> Color {
    switch kind {
    case .overspendIn: .carriedOverspend
    case .spent: .spending
    case .saved: .saving
    case .carried: .leftOver
    case .left: .income
    case .overspent: .overspend
    }
}

/// The localized name of a ring segment for legends.
func ringName(_ kind: RingSegment.Kind) -> String {
    switch kind {
    case .overspendIn: tr("Overspend carried in")
    case .spent: tr("Spending")
    case .saved: tr("Saved")
    case .carried: tr("Carried in")
    case .left: tr("New money")
    case .overspent: tr("Overspent")
    }
}

/// One ring segment from `start` to `end` as a band with slightly rounded corners, both fractions of the full
/// circle from 12 o'clock. The band is inset by `corner` and stroked back out with round joins by
/// `RingArcs`, which rounds its corners. Empty segments draw nothing, a full one is a plain band.
struct RingBand: Shape {
    var start: Double
    var end: Double
    let lineWidth: CGFloat
    let corner: CGFloat

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(start, end) }
        set { (start, end) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let band = lineWidth - 2 * corner
        guard end > start, radius > 0, band > 0 else { return Path() }
        if end - start >= 1 {
            return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
                .strokedPath(StrokeStyle(lineWidth: band))
        }
        let inset = Double(corner / radius)
        let from = start * 2 * .pi - .pi / 2 + inset
        let to = max(from, end * 2 * .pi - .pi / 2 - inset)
        var path = Path()
        path.addArc(center: center, radius: radius + band / 2, startAngle: .radians(from), endAngle: .radians(to), clockwise: false)
        path.addArc(center: center, radius: radius - band / 2, startAngle: .radians(to), endAngle: .radians(from), clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// The drawn arcs of a ring without any text, starting at 12 o'clock on a faint full circle. Every kind always has
/// an arc, a missing one is collapsed where it would start, so changes animate as arcs growing and shrinking.
struct RingArcs: View {
    let geometry: RingGeometry
    var lineWidth: CGFloat = 22

    var body: some View {
        let spacing = geometry.segments.count > 1 ? 0.004 : 0
        let corner = lineWidth * 0.2
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.15), lineWidth: lineWidth)
            ForEach(RingSegment.Kind.allCases, id: \.self) { kind in
                let segment = ringArc(geometry, kind)
                RingBand(start: segment.start, end: max(segment.start, segment.end - spacing), lineWidth: lineWidth, corner: corner)
                    .fill(ringColor(kind))
                    .stroke(ringColor(kind), style: StrokeStyle(lineWidth: 2 * corner, lineJoin: .round))
            }
        }
        .padding(lineWidth / 2)
        .animation(.smooth, value: geometry)
        .accessibilityHidden(true)
    }
}

/// A month or year ring with what is left, or what was overspent, in the centre. VoiceOver reads it as one summary.
struct RingView: View {
    let totals: RingTotals
    let currency: String
    let title: String
    @ScaledMetric(relativeTo: .body) private var lineWidth: CGFloat = 24

    var body: some View {
        let over = totals.left < 0
        ZStack {
            RingArcs(geometry: ringGeometry(totals), lineWidth: lineWidth)
            VStack(spacing: 2) {
                Text(verbatim: formatCents(over ? totals.overspent : totals.left, currency: currency))
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .foregroundStyle(over ? Color.overspendText : Color.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(verbatim: over ? tr("Overspent") : tr("Left"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(lineWidth * 1.6)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 240)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: ringSummary(totals, currency: currency)))
    }
}

/// The colours of a ring with their names in a fixed grid of two columns. Parts that are zero are dimmed, never
/// left out, so the legend and the ring above it keep their place when the month changes.
struct RingLegend: View {
    let geometry: RingGeometry

    var body: some View {
        let kinds = RingSegment.Kind.allCases
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(0..<(kinds.count + 1) / 2, id: \.self) { row in
                GridRow {
                    item(kinds[row * 2])
                    if row * 2 + 1 < kinds.count {
                        item(kinds[row * 2 + 1])
                    }
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func item(_ kind: RingSegment.Kind) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ringColor(kind))
                .frame(width: 8, height: 8)
            Text(verbatim: ringName(kind))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .opacity(geometry.segments.contains { $0.kind == kind } ? 1 : 0.35)
    }
}
