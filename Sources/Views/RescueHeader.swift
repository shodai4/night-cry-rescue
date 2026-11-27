import SwiftUI

/// いま何分たったか。それだけを大きく。
struct RescueHeader: View {
    @EnvironmentObject private var store: RescueStore
    let now: Date

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.current == nil ? "まだ始まっていません" : "いまの対応")
                    .font(Theme.text(12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)

                Text(durationText)
                    .font(Theme.number(38, weight: .light))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(progressText)
                    .font(Theme.number(13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                Text(footnote)
                    .font(Theme.text(11))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .padding(.horizontal, 4)
    }

    private var durationText: String {
        guard let session = store.current else { return "0分" }
        let seconds = now.timeIntervalSince(session.startedAt)
        return RelativeTime.durationText(seconds)
    }

    private var progressText: String {
        "\(store.doneCount) / \(store.totalCount)"
    }

    private var footnote: String {
        guard let session = store.current else {
            return "項目を押すと始まります"
        }
        if let last = session.lastCheckedAt {
            return "最終 \(RelativeTime.clock(last))"
        }
        return "\(RelativeTime.clock(session.startedAt)) 開始"
    }
}
