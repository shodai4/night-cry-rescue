import Foundation

/// 交代SOSの文面をつくるための材料。
struct SOSContext {
    var partnerName: String
    var sessionStartedAt: Date?
    var entries: [CheckEntry]
    var now: Date
    var timeZone: TimeZone

    init(
        partnerName: String = "",
        sessionStartedAt: Date? = nil,
        entries: [CheckEntry] = [],
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) {
        self.partnerName = partnerName
        self.sessionStartedAt = sessionStartedAt
        self.entries = entries
        self.now = now
        self.timeZone = timeZone
    }
}

/// 送る文面。定型の一行と、ここまでの記録だけ。飾らない。
enum RescueText {
    static let openingLine = "いま限界なので、交代をお願いしたいです。"

    static func sos(_ context: SOSContext) -> String {
        var lines: [String] = []

        let name = context.partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            lines.append(openingLine)
        } else {
            lines.append("\(name)さん、\(openingLine)")
        }

        lines.append("")

        if let startedAt = context.sessionStartedAt {
            let clock = RelativeTime.clock(startedAt, timeZone: context.timeZone)
            let duration = RelativeTime.durationText(context.now.timeIntervalSince(startedAt))
            lines.append("\(clock) から \(duration)。")
        } else {
            lines.append("泣き止まなくて、ひとりでは難しくなりました。")
        }

        let entries = context.entries.sorted { $0.at < $1.at }
        if !entries.isEmpty {
            for entry in entries {
                let clock = RelativeTime.clock(entry.at, timeZone: context.timeZone)
                lines.append("・\(clock) \(entry.title)")
            }
            lines.append("")
            lines.append("まだ泣き止みません。")
        }

        return lines.joined(separator: "\n")
    }

    static let followUpTitle = "SOSから10分"

    static func followUpBody(sentAt: Date, timeZone: TimeZone = .current) -> String {
        let clock = RelativeTime.clock(sentAt, timeZone: timeZone)
        return "\(clock) に送ったSOSに、まだ返事がありません。"
    }
}
