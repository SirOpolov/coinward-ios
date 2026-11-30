import XCTest
@testable import Coinward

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
    }

    func testEmptyRing() {
        let geometry = ringGeometry(RingTotals())
        XCTAssertTrue(geometry.isEmpty)
        XCTAssertEqual(geometry, RingGeometry())
    }

    func testNegativeAmountsCountAsZero() {
        XCTAssertTrue(ringGeometry(RingTotals(income: -100, carryIn: -5, overspendIn: -1, spent: -20, saved: -3)).isEmpty)
        let geometry = ringGeometry(RingTotals(income: 1000, spent: -500))
        assertSegments(geometry.track, [(.income, 0, 1)])
        assertSegments(geometry.segments, [(.left, 0, 1)])
    }

    func testOnlyIncomeIsAllLeft() {
        let geometry = ringGeometry(RingTotals(income: 250_000))
        assertSegments(geometry.track, [(.income, 0, 1)])
        assertSegments(geometry.segments, [(.left, 0, 1)])
    }

    func testMonthWithLeftOver() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 300, saved: 200))
        assertSegments(geometry.track, [(.income, 0, 1)])
        assertSegments(geometry.segments, [(.spent, 0, 0.3), (.saved, 0.3, 0.5), (.left, 0.5, 1)])
    }

    func testCarryInExtendsTheTrack() {
        let geometry = ringGeometry(RingTotals(income: 800, carryIn: 200, spent: 500))
        assertSegments(geometry.track, [(.income, 0, 0.8), (.carry, 0.8, 1)])
        assertSegments(geometry.segments, [(.spent, 0, 0.5), (.left, 0.5, 1)])
    }

    func testOverspendCarriedInComesFirst() {
        let geometry = ringGeometry(RingTotals(income: 1000, overspendIn: 200, spent: 300))
        assertSegments(geometry.track, [(.income, 0, 1)])
        assertSegments(geometry.segments, [(.overspend, 0, 0.2), (.spent, 0.2, 0.5), (.left, 0.5, 1)])
    }

    func testAllSixColours() {
        let geometry = ringGeometry(RingTotals(income: 600, carryIn: 400, overspendIn: 100, spent: 200, saved: 300))
        assertSegments(geometry.track, [(.income, 0, 0.6), (.carry, 0.6, 1)])
        assertSegments(geometry.segments, [(.overspend, 0, 0.1), (.spent, 0.1, 0.3), (.saved, 0.3, 0.6), (.left, 0.6, 1)])
    }

    func testExactlyUsedUpHasNoLeft() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 700, saved: 300))
        assertSegments(geometry.segments, [(.spent, 0, 0.7), (.saved, 0.7, 1)])
    }

    func testClampsWhenSpendingExceedsIncome() {
        let geometry = ringGeometry(RingTotals(income: 1000, spent: 1500))
        assertSegments(geometry.track, [(.income, 0, 1000.0 / 1500.0)])
        assertSegments(geometry.segments, [(.spent, 0, 1)])
        XCTAssertFalse(geometry.segments.contains { $0.kind == .left })
    }

    func testClampsWithSavingAndOverspendBeyondIncome() {
        let geometry = ringGeometry(RingTotals(income: 1000, carryIn: 0, overspendIn: 500, spent: 1000, saved: 500))
        assertSegments(geometry.track, [(.income, 0, 0.5)])
        assertSegments(geometry.segments, [(.overspend, 0, 0.25), (.spent, 0.25, 0.75), (.saved, 0.75, 1)])
    }

    func testZeroIncome() {
        let geometry = ringGeometry(RingTotals(spent: 500))
        XCTAssertTrue(geometry.track.isEmpty)
        assertSegments(geometry.segments, [(.spent, 0, 1)])
        XCTAssertFalse(geometry.isEmpty)
    }

    func testZeroIncomeWithCarryOnly() {
        let geometry = ringGeometry(RingTotals(carryIn: 300, spent: 100))
        assertSegments(geometry.track, [(.carry, 0, 1)])
        assertSegments(geometry.segments, [(.spent, 0, 1.0 / 3.0), (.left, 1.0 / 3.0, 1)])
    }

    func testOnlyOverspend() {
        let geometry = ringGeometry(RingTotals(overspendIn: 500))
        XCTAssertTrue(geometry.track.isEmpty)
        assertSegments(geometry.segments, [(.overspend, 0, 1)])
    }

    func testSegmentsAreContiguousAndTheLargerLayerFillsTheCircle() {
        let cases = [
            RingTotals(income: 1, spent: 1),
            RingTotals(income: 333_333, carryIn: 1, spent: 111_111, saved: 77_777),
            RingTotals(income: 5, overspendIn: 7, spent: 3, saved: 2),
            RingTotals(income: 0, carryIn: 0, overspendIn: 1, spent: 1, saved: 1),
            RingTotals(income: 12_345, carryIn: 6_789, overspendIn: 0, spent: 19_134, saved: 0),
        ]
        for totals in cases {
            let geometry = ringGeometry(totals)
            assertContiguous(geometry.track)
            assertContiguous(geometry.segments)
            let available = totals.income + totals.carryIn
            let used = totals.overspendIn + totals.spent + totals.saved
            if available >= used {
                XCTAssertEqual(geometry.track.last?.end, 1)
            }
            XCTAssertEqual(geometry.segments.last?.end, 1)
        }
    }

    func testSegmentLengthsMatchAmounts() {
        let totals = RingTotals(income: 4000, carryIn: 1000, overspendIn: 500, spent: 1500, saved: 1000)
        let geometry = ringGeometry(totals)
        let lengths = Dictionary(uniqueKeysWithValues: (geometry.track + geometry.segments).map { ($0.kind, $0.end - $0.start) })
        XCTAssertEqual(lengths[.income] ?? 0, 0.8, accuracy: 1e-9)
        XCTAssertEqual(lengths[.carry] ?? 0, 0.2, accuracy: 1e-9)
        XCTAssertEqual(lengths[.overspend] ?? 0, 0.1, accuracy: 1e-9)
        XCTAssertEqual(lengths[.spent] ?? 0, 0.3, accuracy: 1e-9)
        XCTAssertEqual(lengths[.saved] ?? 0, 0.2, accuracy: 1e-9)
        XCTAssertEqual(lengths[.left] ?? 0, Double(totals.left) / 5000, accuracy: 1e-9)
    }

    func testFixedCostsComeBeforeSpent() {
        let geometry = ringGeometry(RingTotals(income: 1000, fixed: 300, spent: 200, saved: 100))
        assertSegments(geometry.segments, [(.fixed, 0, 0.3), (.spent, 0.3, 0.5), (.saved, 0.5, 0.6), (.left, 0.6, 1)])
        let over = ringGeometry(RingTotals(income: 1000, fixed: 800, spent: 700))
        assertSegments(over.segments, [(.fixed, 0, 800.0 / 1500), (.spent, 800.0 / 1500, 1)])
        XCTAssertEqual(RingTotals(income: 1000, fixed: 800, spent: 700).overspent, 500)
    }

    func testTinyAmountNextToHugeIncome() {
        let geometry = ringGeometry(RingTotals(income: 99_999_999_999_999, spent: 1))
        XCTAssertEqual(geometry.segments.map(\.kind), [.spent, .left])
        XCTAssertGreaterThan(geometry.segments[0].end, 0)
        XCTAssertEqual(geometry.segments[1].end, 1)
    }

    func testRingTotalsFromMonthAndYear() {
        let month = MonthTotals(month: "2026-03", income: 1000, fixed: 400, saving: 100, spent: 300, carryIn: 50, overspendIn: 20)
        let ring = RingTotals(month)
        XCTAssertEqual(ring, RingTotals(income: 1000, carryIn: 50, overspendIn: 20, fixed: 400, spent: 300, saved: 100))
        XCTAssertEqual(ring.left, month.left)

        let profile = Profile(name: "Test", members: [Member(name: "Anna", income: 1000)], payments: [Payment(name: "Rent", amount: 1500, date: "2025-12-01")])
        let totals = year(profile, 2026)
        let yearRing = RingTotals(totals)
        XCTAssertEqual(yearRing.income, totals.income)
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
        XCTAssertFalse(plain.contains("fixed costs"))

        let fixed = ringSummary(RingTotals(income: 1000, fixed: 400, spent: 300), currency: "EUR")
        XCTAssertTrue(fixed.contains("fixed costs"))
        XCTAssertTrue(fixed.contains(formatCents(400, currency: "EUR")))
        XCTAssertTrue(fixed.contains(formatCents(300, currency: "EUR")))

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
        let profile = Profile(name: "Test", members: [Member(name: "Anna", income: 1000)], payments: [Payment(name: "Car", amount: 2500, date: "2026-03-10")])
        let states = year(profile, 2026).months.map(monthState)
        XCTAssertEqual(Array(states.prefix(6)), [.covered, .covered, .overspent, .covered, .covered, .covered])
    }

    func testOverspentIsPositive() {
        XCTAssertEqual(RingTotals(income: 1000, overspendIn: 100, spent: 1500).overspent, 600)
        XCTAssertEqual(RingTotals(income: 1000, spent: 1000).overspent, 0)
        XCTAssertEqual(RingTotals(income: 1000, spent: 300).overspent, 0)
    }
}
