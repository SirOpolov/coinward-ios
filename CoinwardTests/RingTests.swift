import XCTest
@testable import Coinward
import GlassCore

final class RingTests: XCTestCase {
    private func assertSegments(_ segments: [RingSegment], _ expected: [(RingSegment.Kind, Double, Double)], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(segments.map(\.kind), expected.map { $0.0 }, file: file, line: line)
        for (segment, item) in zip(segments, expected) {
            XCTAssertEqual(segment.start, item.1, accuracy: 1e-9, "start of \(segment.kind)", file: file, line: line)
            XCTAssertEqual(segment.end, item.2, accuracy: 1e-9, "end of \(segment.kind)", file: file, line: line)
        }
    }

    private func assertContiguous(_ segments: [RingSegment], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(segments.first?.start ?? 0, 0, file: file, line: line)
        for (current, next) in zip(segments, segments.dropFirst()) {
            XCTAssertEqual(current.end, next.start, file: file, line: line)
        }
        for segment in segments {
            XCTAssertGreaterThan(segment.end, segment.start, file: file, line: line)
            XCTAssertGreaterThanOrEqual(segment.start, 0, file: file, line: line)
            XCTAssertLessThanOrEqual(segment.end, 1, file: file, line: line)
        }
        XCTAssertEqual(segments.last?.end ?? 1, 1, file: file, line: line)
    }

    func testEmptyRing() {
        XCTAssertTrue(ringGeometry(RingTotals()).isEmpty)
        XCTAssertEqual(ringGeometry(RingTotals()), RingGeometry())
    }

    func testNegativeAmountsCountAsZero() {
        XCTAssertTrue(ringGeometry(RingTotals(income: -100, carryIn: -5, overspendIn: -1, spent: -20, saved: -3)).isEmpty)
        assertSegments(ringGeometry(RingTotals(income: 1000, spent: -500)).segments, [(.money, 0, 1)])
    }

    func testOnlyIncomeIsAllLeft() {
        assertSegments(ringGeometry(RingTotals(income: 250_000)).segments, [(.money, 0, 1)])
    }

    func testMonthWithLeftOver() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 300, saved: 200))
        assertSegments(geometry.segments, [(.spent, 0, 0.3), (.saved, 0.3, 0.5), (.money, 0.5, 1)])
    }

    func testUserExample() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 1000, saved: 100))
        assertSegments(geometry.segments, [(.spent, 0, 1000.0 / 1100), (.overspent, 1000.0 / 1100, 1)])
        XCTAssertEqual(RingTotals(income: 1000, spent: 1000, saved: 100).overspent, 100)
    }

    func testCarryInCountsAsMoneyAvailable() {
        let geometry = ringGeometry(RingTotals(income: 800, carryIn: 200, spent: 500))
        assertSegments(geometry.segments, [(.spent, 0, 0.5), (.money, 0.5, 1)])
    }

    func testOverspendCarriedInComesFirst() {
        let geometry = ringGeometry(RingTotals(income: 1000, overspendIn: 200, spent: 300))
        assertSegments(geometry.segments, [(.overspendIn, 0, 0.2), (.spent, 0.2, 0.5), (.money, 0.5, 1)])
    }

    func testExactlyUsedUpHasNoLeft() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 700, saved: 300))
        assertSegments(geometry.segments, [(.spent, 0, 0.7), (.saved, 0.7, 1)])
    }

    func testOverspentArcIsThePartBeyondTheMoney() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 1500))
        assertSegments(geometry.segments, [(.spent, 0, 1000.0 / 1500), (.overspent, 1000.0 / 1500, 1)])
    }

    func testSavingBeyondTheMoneyIsOverspent() {
        let geometry = ringGeometry(RingTotals(income: 1000, overspendIn: 500, spent: 1000, saved: 500))
        assertSegments(geometry.segments, [(.overspendIn, 0, 0.25), (.spent, 0.25, 0.5), (.overspent, 0.5, 1)])
    }

    func testZeroIncomeIsAllOverspent() {
        let geometry = ringGeometry(RingTotals(spent: 500))
        assertSegments(geometry.segments, [(.overspent, 0, 1)])
        XCTAssertFalse(geometry.isEmpty)
    }

    func testZeroIncomeWithCarryOnly() {
        let geometry = ringGeometry(RingTotals(carryIn: 300, spent: 100))
        assertSegments(geometry.segments, [(.spent, 0, 1.0 / 3.0), (.money, 1.0 / 3.0, 1)])
    }

    func testCarriedAndNewMoneyAreOneMoneyArc() {
        assertSegments(ringGeometry(RingTotals(income: 500, carryIn: 2000)).segments, [(.money, 0, 1)])
        assertSegments(ringGeometry(RingTotals(income: 500, carryIn: 2000, spent: 1000)).segments, [(.spent, 0, 0.4), (.money, 0.4, 1)])
    }

    func testFixedCostsComeBeforeExpenses() {
        let geometry = ringGeometry(RingTotals(income: 1000, overspendIn: 100, fixed: 400, spent: 200, saved: 100))
        assertSegments(geometry.segments, [(.overspendIn, 0, 0.1), (.fixed, 0.1, 0.5), (.spent, 0.5, 0.7), (.saved, 0.7, 0.8), (.money, 0.8, 1)])
    }

    func testMissingKindsCollapseWhereTheyWouldStart() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 300))
        XCTAssertEqual(ringArc(geometry, .spent), RingSegment(kind: .spent, start: 0, end: 0.3))
        XCTAssertEqual(ringArc(geometry, .overspendIn), RingSegment(kind: .overspendIn, start: 0, end: 0))
        XCTAssertEqual(ringArc(geometry, .saved), RingSegment(kind: .saved, start: 0.3, end: 0.3))
        XCTAssertEqual(ringArc(geometry, .overspent), RingSegment(kind: .overspent, start: 1, end: 1))
        XCTAssertEqual(ringArc(RingGeometry(), .money), RingSegment(kind: .money, start: 0, end: 0))
    }

    func testSegmentsAreContiguousAndFillTheCircle() {
        let cases = [
            RingTotals(income: 1, spent: 1),
            RingTotals(income: 333_333, carryIn: 1, spent: 111_111, saved: 77_777),
            RingTotals(income: 5, overspendIn: 7, spent: 3, saved: 2),
            RingTotals(income: 0, carryIn: 0, overspendIn: 1, spent: 1, saved: 1),
            RingTotals(income: 12_345, carryIn: 6_789, overspendIn: 0, spent: 19_134, saved: 0),
            RingTotals(income: 99_999_999_999_999, spent: 1),
        ]
        for totals in cases {
            assertContiguous(ringGeometry(totals).segments)
        }
    }

    func testSegmentLengthsMatchAmounts() {
        let totals = RingTotals(income: 4000, carryIn: 1000, overspendIn: 500, spent: 1500, saved: 1000)
        let lengths = Dictionary(uniqueKeysWithValues: ringGeometry(totals).segments.map { ($0.kind, $0.end - $0.start) })
        XCTAssertEqual(lengths[.overspendIn] ?? 0, 0.1, accuracy: 1e-9)
        XCTAssertEqual(lengths[.spent] ?? 0, 0.3, accuracy: 1e-9)
        XCTAssertEqual(lengths[.saved] ?? 0, 0.2, accuracy: 1e-9)
        XCTAssertEqual(lengths[.money] ?? 0, Double(totals.left) / 5000, accuracy: 1e-9)
        XCTAssertNil(lengths[.overspent])
    }

    func testRingTotalsKeepFixedCostsAndExpensesApart() {
        let month = MonthTotals(month: "2026-03", income: 1000, fixed: 400, saving: 100, spent: 300, carryIn: 50, overspendIn: 20)
        let ring = RingTotals(month)
        XCTAssertEqual(ring, RingTotals(income: 1000, carryIn: 50, overspendIn: 20, fixed: 400, spent: 300, saved: 100))
        XCTAssertEqual(ring.left, month.left)

        var profile = Profile(name: "Test", plans: [Plan(name: "Salary", startMonth: "2025-12", entries: [Entry(kind: .income, amount: 1000)]), Plan(name: "Plan", startMonth: "2026-01", entries: [Entry(kind: .spending, amount: 100)])], payments: [Payment(name: "Rent", amount: 1500, date: "2025-12-01")])
        profile.manualCarry = nil
        let totals = year(profile, 2026)
        let yearRing = RingTotals(totals)
        XCTAssertEqual(yearRing.income, totals.income)
        XCTAssertEqual(yearRing.fixed, totals.fixed)
        XCTAssertEqual(yearRing.spent, totals.spent)
        XCTAssertEqual(yearRing.saved, totals.saving)
        XCTAssertEqual(yearRing.overspendIn, 500)
        XCTAssertEqual(yearRing.carryIn, 0)
        XCTAssertEqual(yearRing.left, totals.left)
    }

    func testRingSummary() {
        let plain = ringSummary(RingTotals(income: 1000, spent: 300, saved: 200), currency: "EUR")
        XCTAssertTrue(plain.contains(formatCents(1000, currency: "EUR")))
        XCTAssertTrue(plain.contains(formatCents(300, currency: "EUR")))
        XCTAssertTrue(plain.contains(formatCents(500, currency: "EUR")))
        XCTAssertFalse(plain.contains("carried"))

        let carried = ringSummary(RingTotals(income: 1000, carryIn: 70, overspendIn: 30, spent: 2000), currency: "USD")
        XCTAssertTrue(carried.contains("carried in"))
        XCTAssertTrue(carried.contains("overspend carried in"))
        XCTAssertTrue(carried.contains("overspent by"))
        XCTAssertTrue(carried.contains(formatCents(960, currency: "USD")))
    }

    func testEveryKindHasItsOwnColourAndName() {
        let kinds = RingSegment.Kind.allCases
        XCTAssertEqual(Set(kinds.map { ringColor($0) }).count, kinds.count)
        XCTAssertEqual(Set(kinds.map { ringName($0) }).count, kinds.count)
    }

    func testMonthState() {
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01")), .empty)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, spent: 400)), .covered)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", fixed: 400)), .overspent)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, fixed: 400)), .covered)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, spent: 1001)), .overspent)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, spent: 900, carryIn: 50)), .covered)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 900, spent: 950, carryIn: 500)), .overspent)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, overspendIn: 1200)), .covered)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", carryIn: 300)), .empty)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", overspendIn: 300)), .empty)
        XCTAssertEqual(monthState(MonthTotals(month: "2026-01", income: 1000, spent: 1000)), .covered)
    }

    func testMonthStatesThroughAYear() {
        let profile = Profile(name: "Test", plans: [Plan(name: "Salary", startMonth: "2026-01", entries: [Entry(kind: .income, amount: 1000)])], payments: [Payment(name: "Car", amount: 2500, date: "2026-03-10")])
        let states = year(profile, 2026).months.map(monthState)
        XCTAssertEqual(Array(states.prefix(6)), [.covered, .covered, .overspent, .covered, .covered, .covered])
    }

    func testOverspentIsPositive() {
        XCTAssertEqual(RingTotals(income: 1000, overspendIn: 100, spent: 1500).overspent, 600)
        XCTAssertEqual(RingTotals(income: 1000, spent: 1000).overspent, 0)
        XCTAssertEqual(RingTotals(income: 1000, spent: 300).overspent, 0)
    }

    func testRingBandKeepsTheLengthOfItsAmount() {
        let rect = CGRect(x: 0, y: 0, width: 200, height: 200)
        XCTAssertTrue(RingBand(start: 0.3, end: 0.3, lineWidth: 20, corner: 4, gap: 0).path(in: rect).isEmpty)
        let quarter = RingBand(start: 0, end: 0.25, lineWidth: 20, corner: 4, gap: 0).path(in: rect).boundingRect
        XCTAssertEqual(quarter.minX, 100, accuracy: 0.5)
        XCTAssertEqual(quarter.maxY, 100, accuracy: 0.5)
        XCTAssertEqual(quarter.maxX, 210, accuracy: 1.5)
        XCTAssertEqual(quarter.minY, -10, accuracy: 1.5)
        let tiny = RingBand(start: 0, end: 0.002, lineWidth: 20, corner: 4, gap: 0).path(in: rect).boundingRect
        XCTAssertFalse(tiny.isEmpty)
        XCTAssertGreaterThanOrEqual(tiny.minX, 99.5)
        XCTAssertLessThanOrEqual(tiny.maxX, 101.5)
        let cut = RingBand(start: 0, end: 0.25, lineWidth: 20, corner: 4, gap: 10).path(in: rect).boundingRect
        XCTAssertLessThan(cut.maxY, 95)
        let full = RingBand(start: 0, end: 1, lineWidth: 20, corner: 4, gap: 3).path(in: rect).boundingRect
        XCTAssertEqual(full.width, 220, accuracy: 0.5)
    }
}
