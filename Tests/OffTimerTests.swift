import XCTest
@testable import NightCryRescue

final class OffTimerTests: XCTestCase {
    func testOptions() {
        XCTAssertEqual(OffTimer.options.count, 4)
        XCTAssertNil(OffTimer.options[0])
        XCTAssertEqual(OffTimer.options[1], 15)
        XCTAssertEqual(OffTimer.options[2], 30)
        XCTAssertEqual(OffTimer.options[3], 60)
    }

    func testLabels() {
        XCTAssertEqual(OffTimer.label(nil), "なし")
        XCTAssertEqual(OffTimer.label(30), "30分")
    }

    func testEndDate() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(OffTimer.endDate(start: start, minutes: nil))
        XCTAssertEqual(OffTimer.endDate(start: start, minutes: 15), start.addingTimeInterval(900))
    }

    func testFadeStartsBeforeEnd() {
        let end = Date(timeIntervalSince1970: 1_800_000_000)
        let fadeStart = OffTimer.fadeStartDate(end: end)
        XCTAssertEqual(fadeStart, end.addingTimeInterval(-OffTimer.fadeDuration))
        XCTAssertTrue(OffTimer.isFading(endDate: end, now: fadeStart))
        XCTAssertFalse(OffTimer.isFading(endDate: end, now: fadeStart.addingTimeInterval(-1)))
        XCTAssertFalse(OffTimer.isFading(endDate: nil, now: end))
    }

    func testRemainingNeverNegative() {
        let end = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(OffTimer.remaining(endDate: end, now: end.addingTimeInterval(-60)), 60)
        XCTAssertEqual(OffTimer.remaining(endDate: end, now: end.addingTimeInterval(30)), 0)
        XCTAssertNil(OffTimer.remaining(endDate: nil, now: end))
    }

    func testFadeIsShorterThanShortestTimer() {
        XCTAssertLessThan(OffTimer.fadeDuration, 15 * 60)
    }
}
