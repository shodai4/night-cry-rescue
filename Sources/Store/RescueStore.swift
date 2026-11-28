import SwiftUI

/// 設定は音に関わるものだけ音の側に置く。二重に持たない。
struct RescueSettings: Codable, Equatable {
    var partnerName: String = ""
    var defaultTimerMinutes: Int? = OffTimer.defaultValue
    var lastSoundID: SoundID = SoundCatalog.defaultID
    var lastSOSAt: Date?
}

enum FlowEditResult: Equatable {
    case done
    case needsPro
    case limitReached
    case invalidTitle
    case notAllowed
}

/// 泣き対応の記録と、フローの並び。UserDefaults ひとつに、まとめて残す。
@MainActor
final class RescueStore: ObservableObject {
    /// これ以上あいた対応は、前の夜のものとみなして閉じる。
    static let staleAfter: TimeInterval = 6 * 60 * 60

    @Published private(set) var steps: [CheckStep]
    @Published private(set) var current: RescueSession?
    @Published private(set) var past: [RescueSession]
    @Published private(set) var settings: RescueSettings
    @Published private(set) var canUndoReset = false

    private let defaults: UserDefaults
    private var undoState: (current: RescueSession?, past: [RescueSession])?

    private static let storageKey = "ncr.state.v1"
    private static let maxPastSessions = 40

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let snapshot = Self.load(from: defaults)
        steps = snapshot?.steps ?? DefaultFlow.steps
        current = snapshot?.current
        past = snapshot?.past ?? []
        settings = snapshot?.settings ?? RescueSettings()
    }

    // MARK: - 読み取り

    var doneCount: Int {
        current?.doneCount(stepIDs: steps.map(\.id)) ?? 0
    }

    var totalCount: Int {
        steps.count
    }

    /// この回でチェックした時刻
    func checkedAt(_ step: CheckStep) -> Date? {
        current?.checkedAt(stepID: step.id)
    }

    /// フローチャートの現在地。記録から導くので、状態を二重に持たない。
    var flowProgress: FlowProgress {
        FlowMap.progress(steps: steps, session: current)
    }

    /// いま進める候補。ぜんぶ すんだら nil。
    var currentStep: CheckStep? {
        guard let index = flowProgress.currentIndex, steps.indices.contains(index) else { return nil }
        return steps[index]
    }

    /// 前の回にチェックした時刻。深夜の「さっき何したっけ」はこれで解く。
    func previousAt(_ step: CheckStep) -> Date? {
        for session in past {
            if let at = session.checkedAt(stepID: step.id) {
                return at
            }
        }
        return nil
    }

    var customStepCount: Int {
        FlowRules.customCount(steps)
    }

    // MARK: - 記録

    func toggle(_ step: CheckStep, at date: Date = Date()) {
        var session = current ?? RescueSession(startedAt: date)
        if let index = session.entries.lastIndex(where: { $0.stepID == step.id }) {
            session.entries.remove(at: index)
        } else {
            session.entries.append(CheckEntry(stepID: step.id, title: step.title, at: date))
            session.skippedStepIDs.removeAll { $0 == step.id }
        }
        current = session
        canUndoReset = false
        undoState = nil
        save()
    }

    /// 「はい」。いまの候補を すんだことにして、次へ進む。
    @discardableResult
    func markCurrentDone(at date: Date = Date()) -> Bool {
        guard let step = currentStep else { return false }
        var session = current ?? RescueSession(startedAt: date)
        session.skippedStepIDs.removeAll { $0 == step.id }
        if !session.entries.contains(where: { $0.stepID == step.id }) {
            session.entries.append(CheckEntry(stepID: step.id, title: step.title, at: date))
        }
        current = session
        canUndoReset = false
        undoState = nil
        save()
        return true
    }

    /// 「いいえ」。まだなので記録はせず、あとで の側へ送って次へ進む。
    @discardableResult
    func skipCurrent(at date: Date = Date()) -> Bool {
        guard let step = currentStep else { return false }
        var session = current ?? RescueSession(startedAt: date)
        if !session.skippedStepIDs.contains(step.id) {
            session.skippedStepIDs.append(step.id)
        }
        current = session
        canUndoReset = false
        undoState = nil
        save()
        return true
    }

    /// 次の泣き対応へ。ひと押しで切り替える。
    func reset(at date: Date = Date()) {
        guard let session = current else { return }
        var finished = session
        finished.endedAt = date
        undoState = (session, past)
        past.insert(finished, at: 0)
        if past.count > Self.maxPastSessions {
            past.removeLast(past.count - Self.maxPastSessions)
        }
        current = nil
        canUndoReset = true
        save()
    }

    @discardableResult
    func undoReset() -> Bool {
        guard let state = undoState else { return false }
        current = state.current
        past = state.past
        undoState = nil
        canUndoReset = false
        save()
        return true
    }

    func markSOS(at date: Date = Date()) {
        settings.lastSOSAt = date
        save()
    }

    /// 前の夜の対応が残ったままなら、静かに閉じる。
    @discardableResult
    func closeStaleSession(now: Date = Date()) -> Bool {
        guard let session = current else { return false }
        let last = session.lastCheckedAt ?? session.startedAt
        guard now.timeIntervalSince(last) > Self.staleAfter else { return false }
        var finished = session
        finished.endedAt = last
        past.insert(finished, at: 0)
        if past.count > Self.maxPastSessions {
            past.removeLast(past.count - Self.maxPastSessions)
        }
        current = nil
        undoState = nil
        canUndoReset = false
        save()
        return true
    }

    // MARK: - フローの編集

    @discardableResult
    func addCustomStep(_ raw: String, isPro: Bool) -> FlowEditResult {
        guard FlowRules.canEdit(isPro: isPro) else { return .needsPro }
        guard FlowRules.canAddCustom(isPro: isPro, customCount: customStepCount) else { return .limitReached }
        let title = FlowRules.normalizedTitle(raw)
        guard !title.isEmpty else { return .invalidTitle }
        steps.append(CheckStep(title: title, isCustom: true))
        save()
        return .done
    }

    @discardableResult
    func removeStep(id: UUID, isPro: Bool) -> FlowEditResult {
        guard FlowRules.canEdit(isPro: isPro) else { return .needsPro }
        guard let step = steps.first(where: { $0.id == id }) else { return .notAllowed }
        guard FlowRules.canRemove(step) else { return .notAllowed }
        steps = FlowRules.removing(steps, id: id)
        save()
        return .done
    }

    @discardableResult
    func moveSteps(from offsets: IndexSet, to destination: Int, isPro: Bool) -> FlowEditResult {
        guard FlowRules.canEdit(isPro: isPro) else { return .needsPro }
        steps = FlowRules.move(steps, from: offsets, to: destination)
        save()
        return .done
    }

    // MARK: - 設定

    func setPartnerName(_ name: String) {
        settings.partnerName = name
        save()
    }

    func setDefaultTimer(_ minutes: Int?) {
        settings.defaultTimerMinutes = minutes
        save()
    }

    func setLastSound(_ id: SoundID) {
        settings.lastSoundID = id
        save()
    }

    // MARK: - 保存

    private struct Snapshot: Codable {
        var steps: [CheckStep]
        var current: RescueSession?
        var past: [RescueSession]
        var settings: RescueSettings
    }

    private func save() {
        let snapshot = Snapshot(steps: steps, current: current, past: past, settings: settings)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private static func load(from defaults: UserDefaults) -> Snapshot? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(Snapshot.self, from: data)
    }
}
