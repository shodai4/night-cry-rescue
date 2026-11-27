import XCTest
@testable import NightCryRescue

final class RescueTextTests: XCTestCase {
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tokyo
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 28
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components)!
    }

    func testMessageWithoutContext() {
        let message = RescueText.sos(SOSContext(now: date(3, 5), timeZone: tokyo))
        XCTAssertEqual(
            message,
            """
            いま限界なので、交代をお願いしたいです。

            泣き止まなくて、ひとりでは難しくなりました。
            """
        )
    }

    func testMessageWithSessionAndEntries() {
        let entries = [
            CheckEntry(stepID: DefaultFlow.diaper, title: "おむつ", at: date(2, 45)),
            CheckEntry(stepID: DefaultFlow.milk, title: "ミルク・授乳", at: date(2, 52)),
        ]
        let message = RescueText.sos(
            SOSContext(
                sessionStartedAt: date(2, 41),
                entries: entries,
                now: date(3, 5),
                timeZone: tokyo
            )
        )
        XCTAssertEqual(
            message,
            """
            いま限界なので、交代をお願いしたいです。

            02:41 から 24分。
            ・02:45 おむつ
            ・02:52 ミルク・授乳

            まだ泣き止みません。
            """
        )
    }

    func testEntriesAreSortedByTime() {
        let entries = [
            CheckEntry(stepID: DefaultFlow.milk, title: "ミルク・授乳", at: date(2, 52)),
            CheckEntry(stepID: DefaultFlow.diaper, title: "おむつ", at: date(2, 45)),
        ]
        let message = RescueText.sos(
            SOSContext(sessionStartedAt: date(2, 41), entries: entries, now: date(3, 5), timeZone: tokyo)
        )
        let lines = message.components(separatedBy: "\n")
        let bulletLines = lines.filter { $0.hasPrefix("・") }
        XCTAssertEqual(bulletLines, ["・02:45 おむつ", "・02:52 ミルク・授乳"])
    }

    func testPartnerNameLeadsTheLine() {
        let message = RescueText.sos(
            SOSContext(partnerName: "  みか ", now: date(3, 5), timeZone: tokyo)
        )
        XCTAssertTrue(message.hasPrefix("みかさん、いま限界なので、交代をお願いしたいです。"))
    }

    func testBlankPartnerNameIsIgnored() {
        let message = RescueText.sos(
            SOSContext(partnerName: "   ", now: date(3, 5), timeZone: tokyo)
        )
        XCTAssertTrue(message.hasPrefix("いま限界なので"))
    }

    func testFollowUpText() {
        XCTAssertEqual(
            RescueText.followUpBody(sentAt: date(2, 45), timeZone: tokyo),
            "02:45 に送ったSOSに、まだ返事がありません。"
        )
        XCTAssertEqual(RescueText.followUpTitle, "SOSから10分")
    }
}
