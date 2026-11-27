import SwiftUI
import UIKit

/// 送る前に、一度だけ見せる。指の滑りで送ってしまわないように。
struct SOSConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var notifications: NotificationScheduler

    let message: String
    let onFinish: (Bool) -> Void

    @State private var copied = false
    @State private var showShare = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("交代をお願いする")
                        .font(Theme.text(20, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("いまの様子と一緒に送ります。")
                        .font(Theme.text(12))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                Button("とじる") { dismiss() }
                    .buttonStyle(QuietButtonStyle())
            }

            ScrollView {
                Text(message)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Theme.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .card()
            }
            .frame(maxHeight: 240)
            .scrollIndicators(.hidden)

            VStack(spacing: 10) {
                Button {
                    send()
                } label: {
                    Text("送る")
                        .font(Theme.text(17, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xEFE3DA))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Theme.clayDeep)
                        )
                }
                .buttonStyle(.plain)

                HStack(spacing: 16) {
                    Button(copied ? "コピーしました" : "文面をコピー") {
                        UIPasteboard.general.string = message
                        copied = true
                        Haptics.select()
                    }
                    .buttonStyle(QuietButtonStyle(color: copied ? Theme.amber : Theme.textSecondary))

                    Spacer(minLength: 8)

                    Button("やめる") { dismiss() }
                        .buttonStyle(QuietButtonStyle())
                }
            }

            Text("送ったあと10分で、返事がなければ知らせます（通知を許可した場合）。")
                .font(Theme.text(11))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(2)
        }
        .padding(20)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [message])
        }
    }

    private func send() {
        Haptics.strong()
        onFinish(true)
        Task { await notifications.scheduleSOSFollowUp() }
        showShare = true
    }
}
