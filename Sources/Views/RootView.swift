import SwiftUI

/// ひとつの画面。上に経過、中に並び、下に手。
struct RootView: View {
    @EnvironmentObject private var store: RescueStore
    @EnvironmentObject private var engine: SoundEngine
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var notifications: NotificationScheduler
    @Environment(\.scenePhase) private var scenePhase

    @State private var showSound = false
    @State private var showSOS = false
    @State private var showSettings = false
    @State private var toast: String?

    private var sosMessage: String {
        RescueText.sos(
            SOSContext(
                partnerName: store.settings.partnerName,
                sessionStartedAt: store.current?.startedAt,
                entries: store.current?.entries ?? []
            )
        )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 10) {
                    topBar
                    RescueHeader(now: context.date)
                    stepList(now: context.date)
                    Spacer(minLength: 0)
                    BottomActionBar(
                        now: context.date,
                        showSound: $showSound,
                        onSOS: { showSOS = true },
                        onReset: handleReset
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            banners
        }
        .sheet(isPresented: $showSound) {
            SoundSheet()
        }
        .sheet(isPresented: $showSOS) {
            SOSConfirmSheet(message: sosMessage) { sent in
                if sent {
                    store.markSOS()
                    showToast("SOSを送りました。")
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
        }
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            store.closeStaleSession()
            Task { await notifications.refreshAuthorization() }
        }
    }

    // MARK: - 部品

    private var topBar: some View {
        HStack(spacing: 8) {
            Text("よるレスキュー")
                .font(Theme.text(13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button {
                Haptics.select()
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 44, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("設定")
        }
    }

    private func stepList(now: Date) -> some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(store.steps) { step in
                    StepRow(
                        step: step,
                        currentAt: store.checkedAt(step),
                        previousAt: store.previousAt(step),
                        now: now
                    ) {
                        Haptics.tap()
                        store.toggle(step)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var banners: some View {
        VStack(spacing: 8) {
            if let toast {
                ToastBanner(text: toast)
            } else if store.canUndoReset {
                UndoBanner {
                    Haptics.select()
                    store.undoReset()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 166)
        .allowsHitTesting(true)
        .transition(.opacity)
    }

    // MARK: - 操作

    private func handleReset() {
        guard store.current != nil else { return }
        Haptics.select()
        withAnimation(.easeOut(duration: 0.2)) {
            store.reset()
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) { toast = text }
    }
}

#Preview {
    RootView()
        .environmentObject(RescueStore(defaults: UserDefaults(suiteName: "preview")!))
        .environmentObject(SoundEngine(defaults: UserDefaults(suiteName: "preview")!))
        .environmentObject(ProStore(defaults: UserDefaults(suiteName: "preview")!))
        .environmentObject(NotificationScheduler())
        .preferredColorScheme(.dark)
}
