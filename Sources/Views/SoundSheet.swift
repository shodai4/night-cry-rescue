import SwiftUI

/// 音をえらぶ。押した瞬間から流れる。
struct SoundSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: RescueStore
    @EnvironmentObject private var engine: SoundEngine
    @EnvironmentObject private var pro: ProStore

    @State private var showPaywall = false

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    timerSection
                    soundList
                    volumeSection
                    nowPlayingSection
                    footnote
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.background)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .sheet(isPresented: $showPaywall) {
            PaywallSheet()
        }
    }

    private var header: some View {
        HStack {
            Text("サウンド")
                .font(Theme.text(20, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Button("とじる") { dismiss() }
                .buttonStyle(QuietButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 10)
    }

    private var soundList: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(SoundCategory.allCases) { category in
                let sounds = SoundCatalog.sounds(in: category)
                if !sounds.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(category.title)
                            .font(Theme.text(11, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(sounds) { sound in
                            soundRow(sound)
                        }
                    }
                }
            }
        }
    }

    private func soundRow(_ sound: RescueSound) -> some View {
        Button {
            select(sound)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: sound.symbol)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(isLocked(sound) ? Theme.textTertiary : Theme.amberDim)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sound.title)
                        .font(Theme.text(16, weight: .medium))
                        .foregroundStyle(isLocked(sound) ? Theme.textSecondary : Theme.textPrimary)
                        .lineLimit(1)
                    Text(sound.caption)
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                trailing(sound)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(raised: engine.isPlayingSound(sound.id))
        .accessibilityLabel(isLocked(sound) ? "\(sound.title) Pro" : sound.title)
    }

    @ViewBuilder
    private func trailing(_ sound: RescueSound) -> some View {
        if engine.isPlayingSound(sound.id) {
            Text("再生中")
                .font(Theme.text(11, weight: .medium))
                .foregroundStyle(Theme.amber)
        } else if isLocked(sound) {
            HStack(spacing: 4) {
                Image(systemName: "lock")
                    .font(.system(size: 9, weight: .semibold))
                Text("Pro")
                    .font(Theme.text(11, weight: .medium))
            }
            .foregroundStyle(Theme.amberDim)
        } else {
            Text("無料")
                .font(Theme.text(11))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var timerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("止まるまでの時間")
                .font(Theme.text(11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)

            HStack(spacing: 8) {
                ForEach(Array(OffTimer.options.enumerated()), id: \.offset) { _, minutes in
                    Button(OffTimer.label(minutes)) {
                        Haptics.select()
                        store.setDefaultTimer(minutes)
                        if engine.isPlaying {
                            // 流したまま、新しく数え直す
                            engine.play(SoundCatalog.sound(store.settings.lastSoundID), minutes: minutes)
                        }
                    }
                    .buttonStyle(ChipStyle(selected: store.settings.defaultTimerMinutes == minutes))
                }
            }
        }
    }

    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("音量")
                .font(Theme.text(11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            HStack(spacing: 12) {
                Image(systemName: "speaker")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                Slider(value: $engine.volume, in: 0...1)
                    .tint(Theme.amberDim)
                Image(systemName: "speaker.wave.2")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
            }
            .frame(height: 32)
        }
    }

    @ViewBuilder
    private var nowPlayingSection: some View {
        if engine.isPlaying || engine.isPaused {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(SoundCatalog.sound(engine.soundID ?? .rain).title)
                            .font(Theme.text(15, weight: .medium))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(statusText(now: context.date))
                            .font(Theme.text(11))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Button("停止") {
                        Haptics.select()
                        engine.stop()
                    }
                    .font(Theme.text(13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .card(raised: true)
            }
        }
    }

    private var footnote: some View {
        Text("音はアプリの中に入っています。再生に通信は使いません。イヤホンを外すと止まります。")
            .font(Theme.text(11))
            .foregroundStyle(Theme.textTertiary)
            .lineSpacing(3)
    }

    private func statusText(now: Date) -> String {
        if engine.isPaused { return "一時停止中" }
        if let seconds = engine.remainingSeconds(now: now) {
            return "のこり \(RelativeTime.remainingText(seconds))"
        }
        return "とめるまで再生"
    }

    private func isLocked(_ sound: RescueSound) -> Bool {
        !SoundCatalog.isUnlocked(sound.id, isPro: pro.isPro)
    }

    private func select(_ sound: RescueSound) {
        guard !isLocked(sound) else {
            Haptics.select()
            showPaywall = true
            return
        }
        Haptics.select()
        store.setLastSound(sound.id)
        engine.play(sound, minutes: store.settings.defaultTimerMinutes)
    }
}
