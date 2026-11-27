import Foundation

/// 「さっき何したっけ」を、深夜でも一瞬で読める形にする。
enum RelativeTime {
    /// 経過。「いま」「23分前」「1時間5分前」「2日前」
    static func elapsed(from date: Date, to now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 45 { return "いま" }
        let minutes = Int(seconds / 60)
        if minutes < 60 {
            return "\(max(minutes, 1))分前"
        }
        let hours = minutes / 60
        let restMinutes = minutes % 60
        if hours < 24 {
            if restMinutes == 0 { return "\(hours)時間前" }
            return "\(hours)時間\(restMinutes)分前"
        }
        let days = hours / 24
        return "\(days)日前"
    }

    /// 時計。「02:45」
    static func clock(_ date: Date, timeZone: TimeZone = .current) -> String {
        let hour = hour(of: date, timeZone: timeZone)
        let minute = minute(of: date, timeZone: timeZone)
        return String(format: "%02d:%02d", hour, minute)
    }

    /// 経過と時刻を並べる。「23分前 · 02:45」
    static func stamp(_ date: Date, now: Date, timeZone: TimeZone = .current) -> String {
        "\(elapsed(from: date, to: now)) · \(clock(date, timeZone: timeZone))"
    }

    /// 時間の長さ。「24分」「1時間12分」。1分に満たないときは「1分」。
    static func durationText(_ seconds: TimeInterval) -> String {
        let total = max(seconds, 0)
        let minutes = max(Int(total / 60), 1)
        if minutes < 60 { return "\(minutes)分" }
        let hours = minutes / 60
        let restMinutes = minutes % 60
        if restMinutes == 0 { return "\(hours)時間" }
        return "\(hours)時間\(restMinutes)分"
    }

    /// のこり時間。「28分」「40秒」。0になったら「まもなく」。
    static func remainingText(_ seconds: TimeInterval) -> String {
        if seconds <= 0 { return "まもなく" }
        if seconds < 60 { return "\(Int(seconds.rounded(.up)))秒" }
        let minutes = Int(seconds / 60)
        if minutes < 60 { return "\(minutes)分" }
        let hours = minutes / 60
        let restMinutes = minutes % 60
        if restMinutes == 0 { return "\(hours)時間" }
        return "\(hours)時間\(restMinutes)分"
    }

    static func minute(of date: Date, timeZone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.minute, from: date)
    }

    static func hour(of date: Date, timeZone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: date)
    }
}
