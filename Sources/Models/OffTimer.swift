import Foundation

/// オフタイマー。なし・15分・30分・60分。
enum OffTimer {
    static let options: [Int?] = [nil, 15, 30, 60]
    static let defaultValue: Int? = 30

    /// 止まるときの余韻。急に消さず、ゆっくり下げる。
    static let fadeDuration: TimeInterval = 12

    static func label(_ minutes: Int?) -> String {
        guard let minutes else { return "なし" }
        return "\(minutes)分"
    }

    static func endDate(start: Date, minutes: Int?) -> Date? {
        guard let minutes else { return nil }
        return start.addingTimeInterval(TimeInterval(minutes) * 60)
    }

    static func fadeStartDate(end: Date) -> Date {
        end.addingTimeInterval(-fadeDuration)
    }

    /// 残りが少なくなったら、消える前から知らせる。
    static func isFading(endDate: Date?, now: Date) -> Bool {
        guard let endDate else { return false }
        return now >= fadeStartDate(end: endDate)
    }

    static func remaining(endDate: Date?, now: Date) -> TimeInterval? {
        guard let endDate else { return nil }
        return max(endDate.timeIntervalSince(now), 0)
    }
}
