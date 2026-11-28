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
    /// 「いいえ（あとで）」で先に送った項目。やった記録ではないので、entries とは分けて持つ。
    var skippedStepIDs: [UUID]

    init(
        id: UUID = UUID(),
        startedAt: Date,
        entries: [CheckEntry] = [],
        endedAt: Date? = nil,
        skippedStepIDs: [UUID] = []
    ) {
        self.id = id
        self.startedAt = startedAt
        self.entries = entries
        self.endedAt = endedAt
        self.skippedStepIDs = skippedStepIDs
    }

    private enum CodingKeys: String, CodingKey {
        case id, startedAt, entries, endedAt, skippedStepIDs
    }

    /// 前の版で保存した記録（skippedStepIDs なし）も、そのまま読めるようにする。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        entries = try container.decode([CheckEntry].self, forKey: .entries)
        endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        skippedStepIDs = try container.decodeIfPresent([UUID].self, forKey: .skippedStepIDs) ?? []
    }

    var lastCheckedAt: Date? {
        entries.map(\.at).max()
    }

    var checkedStepIDs: Set<UUID> {
        Set(entries.map(\.stepID))
    }

    var skippedSet: Set<UUID> {
        Set(skippedStepIDs)
    }

    func isSkipped(stepID: UUID) -> Bool {
        skippedStepIDs.contains(stepID)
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
