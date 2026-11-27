import Foundation

/// チェックした記録の一行。項目の名前も残すので、あとで項目を消しても要約は読める。
struct CheckEntry: Identifiable, Codable, Equatable {
    var id: UUID
    var stepID: UUID
    var title: String
    var at: Date

    init(id: UUID = UUID(), stepID: UUID, title: String, at: Date) {
        self.id = id
        self.stepID = stepID
        self.title = title
        self.at = at
    }
}

/// 一度の泣き対応。最初のチェックで始まり、リセットで終わる。
struct RescueSession: Identifiable, Codable, Equatable {
    var id: UUID
    var startedAt: Date
    var entries: [CheckEntry]
    var endedAt: Date?

    init(id: UUID = UUID(), startedAt: Date, entries: [CheckEntry] = [], endedAt: Date? = nil) {
        self.id = id
        self.startedAt = startedAt
        self.entries = entries
        self.endedAt = endedAt
    }

    var lastCheckedAt: Date? {
        entries.map(\.at).max()
    }

    var checkedStepIDs: Set<UUID> {
        Set(entries.map(\.stepID))
    }

    func checkedAt(stepID: UUID) -> Date? {
        entries.filter { $0.stepID == stepID }.map(\.at).max()
    }

    func doneCount(stepIDs: [UUID]) -> Int {
        let checked = checkedStepIDs
        return stepIDs.filter { checked.contains($0) }.count
    }

    /// 要約に載せる順は、チェックした時刻の順。
    var sortedEntries: [CheckEntry] {
        entries.sorted { $0.at < $1.at }
    }
}
