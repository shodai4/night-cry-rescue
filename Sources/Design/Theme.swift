import SwiftUI
import UIKit

/// 深夜の暗闇でひらいても眩しくない、低い明るさの配色。
/// 灯りは暖色、地は濃紺。彩度の高い色は使わない。
enum Theme {
    /// いちばん奥の地 #0B0D13
    static let background = Color(hex: 0x0B0D13)
    /// 面 #14171F
    static let surface = Color(hex: 0x14171F)
    /// 一段上の面 #1B1F29
    static let surfaceRaised = Color(hex: 0x1B1F29)
    /// 罫線 #262B36
    static let hairline = Color(hex: 0x262B36)

    /// 本文。わずかに暖色を寄せた白 #E3DCCE
    static let textPrimary = Color(hex: 0xE3DCCE)
    /// 補助の文字 #9A958A
    static let textSecondary = Color(hex: 0x9A958A)
    /// さらに薄い文字 #6B6A66
    static let textTertiary = Color(hex: 0x6B6A66)

    /// 灯りの色 #C49A63
    static let amber = Color(hex: 0xC49A63)
    /// 灯りの縁 #8A6C45
    static let amberDim = Color(hex: 0x8A6C45)
    /// 済んだ印の落ち着いた緑 #8FA08C
    static let sage = Color(hex: 0x8FA08C)
    /// 交代SOS。赤ではなく、くすんだ土色 #A96A5E
    static let clay = Color(hex: 0xA96A5E)
    /// 交代SOSの地 #6E423C
    static let clayDeep = Color(hex: 0x6E423C)

    static let cardRadius: CGFloat = 16
    static let rowHeight: CGFloat = 56

    /// 数字。等幅で、時計のように読める。
    static func number(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    /// 見出し・本文。
    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

/// 面と、ごく細い縁。
struct CardBackground: ViewModifier {
    var raised = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(raised ? Theme.surfaceRaised : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Theme.hairline.opacity(raised ? 0.9 : 0.55), lineWidth: 0.5)
            )
    }
}

extension View {
    func card(raised: Bool = false) -> some View {
        modifier(CardBackground(raised: raised))
    }
}

/// 太い一つのボタン。押したことが、少しだけ沈んで返る。
struct SolidButtonStyle: ButtonStyle {
    var fill: Color
    var textColor: Color = Theme.textPrimary
    var minHeight: CGFloat = 56

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(17, weight: .semibold))
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.78 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.995 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// フローチャートの分岐。はいは灯り、いいえは静かに。
struct BranchButtonStyle: ButtonStyle {
    var emphasis: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(emphasis ? Theme.amber : Theme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(emphasis
                          ? Theme.amber.opacity(configuration.isPressed ? 0.20 : 0.12)
                          : Theme.surface.opacity(configuration.isPressed ? 0.72 : 1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        emphasis ? Theme.amberDim.opacity(0.9) : Theme.hairline,
                        lineWidth: emphasis ? 1 : 0.6
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 文字だけの控えめなボタン。
struct QuietButtonStyle: ButtonStyle {
    var color: Color = Theme.textSecondary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(14))
            .foregroundStyle(color.opacity(configuration.isPressed ? 0.55 : 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

enum Haptics {
    static func tap() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.impactOccurred(intensity: 0.65)
    }

    static func strong() {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.impactOccurred(intensity: 0.9)
    }

    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
