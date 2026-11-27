import SwiftUI

/// 並びの一行。押せばチェック、もう一度押せば戻る。
struct StepRow: View {
    let step: CheckStep
    let currentAt: Date?
    let previousAt: Date?
    let now: Date
    let action: () -> Void

    private var isDone: Bool { currentAt != nil }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                mark
                VStack(alignment: .leading, spacing: 3) {
                    Text(step.title)
                        .font(Theme.text(17, weight: .medium))
                        .foregroundStyle(isDone ? Theme.amber : Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(subtitle)
                        .font(Theme.text(12))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 8)
                if let currentAt {
                    Text(RelativeTime.clock(currentAt))
                        .font(Theme.number(15))
                        .foregroundStyle(Theme.amber)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: Theme.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(raised: isDone)
        .accessibilityLabel(accessibilityText)
        .accessibilityValue(isDone ? "済み" : "未チェック")
    }

    private var mark: some View {
        ZStack {
            Circle()
                .fill(isDone ? Theme.amber.opacity(0.14) : Color.clear)
                .frame(width: 26, height: 26)
            Circle()
                .strokeBorder(isDone ? Theme.amberDim : Theme.hairline, lineWidth: 1.2)
                .frame(width: 26, height: 26)
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.amber)
            }
        }
    }

    private var subtitle: String {
        if let previousAt {
            return "前回 \(RelativeTime.stamp(previousAt, now: now))"
        }
        return isDone ? "はじめて" : "まだ"
    }

    private var accessibilityText: String {
        if let previousAt {
            return "\(step.title) 前回 \(RelativeTime.elapsed(from: previousAt, to: now))"
        }
        return step.title
    }
}
