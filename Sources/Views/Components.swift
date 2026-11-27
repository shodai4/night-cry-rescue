import SwiftUI

/// 小さな知らせ。数秒で消える。
struct ToastBanner: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.text(13))
            .foregroundStyle(Theme.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.surfaceRaised)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
            )
    }
}

/// リセットの取り消し。押し間違いを、その場で戻せる。
struct UndoBanner: View {
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("リセットしました")
                .font(Theme.text(13))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            Button("元に戻す", action: action)
                .font(Theme.text(13, weight: .semibold))
                .foregroundStyle(Theme.amber)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.surfaceRaised)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        )
    }
}

/// 選ぶ・選ばないの小さなボタン。
struct ChipStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(13, weight: selected ? .semibold : .regular))
            .foregroundStyle(selected ? Theme.amber : Theme.textSecondary)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? Theme.amber.opacity(0.12) : Theme.surface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(selected ? Theme.amberDim.opacity(0.8) : Theme.hairline, lineWidth: 0.6)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// 設定の中の、小さな見出し。
struct SectionLabel: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(Theme.text(11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.5)
        }
    }
}
