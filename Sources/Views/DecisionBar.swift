import SwiftUI

/// 図の下の分岐。片手で届くところに「はい」「いいえ」を並べる。
struct DecisionBar: View {
    @EnvironmentObject private var store: RescueStore
    let now: Date
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            caption

            if let step = store.currentStep {
                HStack(spacing: 8) {
                    Button {
                        Haptics.tap()
                        withAnimation(.easeInOut(duration: 0.28)) {
                            store.markCurrentDone()
                        }
                    } label: {
                        branchLabel(title: "はい", note: "すんだ")
                    }
                    .buttonStyle(BranchButtonStyle(emphasis: true))
                    .accessibilityLabel("\(step.title) は すんだ")

                    Button {
                        Haptics.select()
                        withAnimation(.easeInOut(duration: 0.28)) {
                            store.skipCurrent()
                        }
                    } label: {
                        branchLabel(title: "いいえ", note: "あとで")
                    }
                    .buttonStyle(BranchButtonStyle(emphasis: false))
                    .accessibilityLabel("\(step.title) は あとで")
                }
            } else {
                Button(action: onFinish) {
                    branchLabel(title: "つぎの回へ", note: "記録して、はじめから")
                }
                .buttonStyle(BranchButtonStyle(emphasis: true))
            }
        }
    }

    @ViewBuilder
    private var caption: some View {
        HStack(spacing: 2) {
            if let step = store.currentStep {
                Text(step.title)
                    .foregroundStyle(Theme.amber)
                Text("は、すんだ？")
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 6)
                if let previous = store.previousAt(step) {
                    Text("前回 \(RelativeTime.elapsed(from: previous, to: now))")
                        .font(Theme.text(10))
                        .foregroundStyle(Theme.textTertiary)
                }
            } else {
                Text("ひととおり すんだ")
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 6)
            }
        }
        .font(Theme.text(12, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        .padding(.horizontal, 4)
    }

    private func branchLabel(title: String, note: String) -> some View {
        VStack(spacing: 0) {
            Text(title)
                .font(Theme.text(16, weight: .semibold))
            Text(note)
                .font(Theme.text(9))
        }
    }
}
