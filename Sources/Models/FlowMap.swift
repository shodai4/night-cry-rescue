import Foundation

/// フローチャートの、一つのノードの状態。
enum FlowNodeState: String, Equatable {
    /// すんだ（チェック済み）
    case done
    /// いま、ここ
    case current
    /// あとで（いいえで先に送った）
    case skipped
    /// これから
    case pending
}

/// いまの回の、ノードの並びと現在地。保存はせず、記録から毎回導く。
struct FlowProgress: Equatable {
    var states: [FlowNodeState]
    var currentIndex: Int?
    var doneCount: Int
    var skippedCount: Int

    var isFinished: Bool { currentIndex == nil }
    var resolvedCount: Int { doneCount + skippedCount }

    static let empty = FlowProgress(states: [], currentIndex: nil, doneCount: 0, skippedCount: 0)
}

/// 「次の候補」は、まだ「すんだ」でも「あとで」でもない、いちばん上のノード。
/// 並び替えても、記録を消しても、現在地はここで決まるので保存が要らない。
enum FlowMap {
    static func progress(steps: [CheckStep], session: RescueSession?) -> FlowProgress {
        let done = session?.checkedStepIDs ?? []
        let skipped = session?.skippedSet ?? []

        var states: [FlowNodeState] = []
        states.reserveCapacity(steps.count)
        var current: Int?

        for (index, step) in steps.enumerated() {
            if done.contains(step.id) {
                states.append(.done)
            } else if skipped.contains(step.id) {
                states.append(.skipped)
            } else if current == nil {
                states.append(.current)
                current = index
            } else {
                states.append(.pending)
            }
        }

        return FlowProgress(
            states: states,
            currentIndex: current,
            doneCount: states.filter { $0 == .done }.count,
            skippedCount: states.filter { $0 == .skipped }.count
        )
    }
}
