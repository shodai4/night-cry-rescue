import XCTest
@testable import NightCryRescue

final class RelativeTimeTests: XCTestCase {
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 28) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tokyo
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        return calendar.date(from: components)!
    }

    func testElapsedUnder45SecondsIsNow() {
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 45, 0), to: date(2, 45, 44)), "いま")
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 45, 0), to: date(2, 45, 0)), "いま")
    }

    func testElapsedMinutes() {
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 45, 0), to: date(2, 45, 45)), "1分前")
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 22, 0), to: date(2, 45, 0)), "23分前")
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 45, 0), to: date(3, 45, 0)), "1時間前")
    }

    func testElapsedHoursAndDays() {
        XCTAssertEqual(RelativeTime.elapsed(from: date(1, 33, 0), to: date(2, 45, 0)), "1時間12分前")
        XCTAssertEqual(RelativeTime.elapsed(from: date(0, 0, 0), to: date(2, 45, 0)), "2時間45分前")
        XCTAssertEqual(RelativeTime.elapsed(from: date(2, 45, 0, day: 26), to: date(2, 45, 0)), "2日前")
    }

    func testClockUsesTwoDigits() {
        XCTAssertEqual(RelativeTime.clock(date(2, 45), timeZone: tokyo), "02:45")
        XCTAssertEqual(RelativeTime.clock(date(0, 5), timeZone: tokyo), "00:05")
        XCTAssertEqual(RelativeTime.clock(date(23, 59), timeZone: tokyo), "23:59")
    }

    func testStampJoinsElapsedAndClock() {
        let stamp = RelativeTime.stamp(date(2, 22, 0), now: date(2, 45, 0), timeZone: tokyo)
        XCTAssertEqual(stamp, "23分前 · 02:22")
    }

    func testDurationText() {
        XCTAssertEqual(RelativeTime.durationText(0), "1分")
        XCTAssertEqual(RelativeTime.durationText(59), "1分")
        XCTAssertEqual(RelativeTime.durationText(24 * 60), "24分")
        XCTAssertEqual(RelativeTime.durationText(72 * 60), "1時間12分")
        XCTAssertEqual(RelativeTime.durationText(120 * 60), "2時間")
    }

    func testRemainingText() {
        XCTAssertEqual(RelativeTime.remainingText(0), "まもなく")
        XCTAssertEqual(RelativeTime.remainingText(-3), "まもなく")
        XCTAssertEqual(RelativeTime.remainingText(30), "30秒")
        XCTAssertEqual(RelativeTime.remainingText(90), "1分")
        XCTAssertEqual(RelativeTime.remainingText(28 * 60), "28分")
        XCTAssertEqual(RelativeTime.remainingText(2 * 3600), "2時間")
    }
}
