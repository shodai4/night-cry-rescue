import Foundation

/// 並び替えと項目の追加の決まり。無料のうちは、既定の並びのまま使う。
enum FlowRules {
    /// 追加できる項目の数
    static let maxCustomSteps = 4
    /// 項目名の長さの上限（1〜2文字の孤立改行を避けるため、短く保つ）
    static let maxTitleLength = 8

    /// 並び替え・追加ができるか
    static func canEdit(isPro: Bool) -> Bool {
        isPro
    }

    static func canAddCustom(isPro: Bool, customCount: Int) -> Bool {
        isPro && customCount < maxCustomSteps
    }

    /// 前後の空白を落とし、間の空白をひとつにまとめ、長さを切る。
    static func normalizedTitle(_ raw: String) -> String {
        let squashed = raw
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return String(squashed.prefix(maxTitleLength))
    }

    static func isValidTitle(_ raw: String) -> Bool {
        !normalizedTitle(raw).isEmpty
    }

    /// 並び替え。SwiftUI の onMove と同じ数え方で、動かす。
    static func move<T>(_ items: [T], from offsets: IndexSet, to destination: Int) -> [T] {
        guard !offsets.isEmpty else { return items }
        let moving = offsets.sorted().compactMap { index in
            items.indices.contains(index) ? items[index] : nil
        }
        var rest = items
        for index in offsets.sorted(by: >) where rest.indices.contains(index) {
            rest.remove(at: index)
        }
        var target = destination
        for offset in offsets.sorted() where offset < destination {
            target -= 1
        }
        target = min(max(target, 0), rest.count)
        rest.insert(contentsOf: moving, at: target)
        return rest
    }

    /// 既定の項目は消せない。追加した項目だけ消せる。
    static func canRemove(_ step: CheckStep) -> Bool {
        step.isCustom
    }

    static func removing(_ steps: [CheckStep], id: UUID) -> [CheckStep] {
        steps.filter { $0.id != id }
    }

    static func customCount(_ steps: [CheckStep]) -> Int {
        steps.filter(\.isCustom).count
    }
}
