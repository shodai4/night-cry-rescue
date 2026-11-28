import SwiftUI

/// 画面の下。片手で届くところに、音とSOSを置く。
struct BottomActionBar: View {
    @EnvironmentObject private var store: RescueStore
    @EnvironmentObject private var engine: SoundEngine

    let now: Date
    @Binding var showSound: Bool
    let onSOS: () -> Void
    let onReset: () -> Void

    private var sound: RescueSound {
        SoundCatalog.sound(store.settings.lastSoundID)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    Haptics.select()
                    store.setLastSound(sound.id)
                    engine.toggle(sound, minutes: store.settings.defaultTimerMinutes)
                } label: {
                    soundLabel
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, minHeight: 48)
                .card(raised: engine.isPlaying)

                Button {
                    Haptics.select()
                    showSound = true
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .card()
                .accessibilityLabel("サウンドを選ぶ")
            }

            Button(action: onSOS) {
                Text("限界・交代SOS")
            }
            .buttonStyle(SolidButtonStyle(fill: Theme.clayDeep, textColor: Color(hex: 0xEFE3DA), minHeight: 48))

            HStack(spacing: 12) {
                Button("リセット") {
                    onReset()
                }
                .buttonStyle(QuietButtonStyle(color: store.current == nil ? Theme.textTertiary.opacity(0.6) : Theme.textSecondary))
                .disabled(store.current == nil)

                Spacer(minLength: 8)

                if let error = engine.errorMessage {
                    Text(error)
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.clay)
                        .lineLimit(1)
                } else {
                    Text(timerPhrase)
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(height: 22)
        }
    }

    private var soundLabel: some View {
        HStack(spacing: 12) {
            Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(engine.isPlaying ? Theme.amber : Theme.textSecondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(engine.isPlaying ? sound.title : "サウンドを流す")
                    .font(Theme.text(16, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(soundStatus)
                    .font(Theme.text(11))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private var soundStatus: String {
        if engine.isPlaying {
            if let seconds = engine.remainingSeconds(now: now) {
                return "のこり \(RelativeTime.remainingText(seconds))"
            }
            return "とめるまで再生"
        }
        if engine.isPaused {
            return "一時停止中"
        }
        return "\(sound.title)・タップで流す"
    }

    private var timerPhrase: String {
        guard let minutes = store.settings.defaultTimerMinutes else {
            return "オフタイマーなし"
        }
        return "\(minutes)分でフェードアウト"
    }
}
