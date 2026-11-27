import SwiftUI
import UIKit

/// 設定。夜に開くものなので、並べるのは必要なものだけ。
struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var store: RescueStore
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var notifications: NotificationScheduler

    @State private var nameDraft = ""
    @State private var showPaywall = false

    private let siteURL = "https://shodai4.github.io/night-cry-rescue/"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    partnerSection
                    timerSection
                    flowSection
                    proSection
                    notificationSection
                    aboutSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(Theme.background)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("とじる") { dismiss() }
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .background(Theme.background)
        .onAppear { nameDraft = store.settings.partnerName }
        .sheet(isPresented: $showPaywall) { PaywallSheet() }
    }

    // MARK: - 各節

    private var partnerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "パートナー")
            TextField("呼び名（なくても送れます）", text: $nameDraft)
                .textFieldStyle(.plain)
                .font(Theme.text(15))
                .foregroundStyle(Theme.textPrimary)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .card()
                .onChange(of: nameDraft) { _, newValue in
                    store.setPartnerName(newValue)
                }
            Text("SOSの文面の頭に付きます。")
                .font(Theme.text(11))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var timerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "サウンド")
            HStack(spacing: 8) {
                ForEach(Array(OffTimer.options.enumerated()), id: \.offset) { _, minutes in
                    Button(OffTimer.label(minutes)) {
                        Haptics.select()
                        store.setDefaultTimer(minutes)
                    }
                    .buttonStyle(ChipStyle(selected: store.settings.defaultTimerMinutes == minutes))
                }
            }
            Text("止まるときは、12秒かけて静かになります。")
                .font(Theme.text(11))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var flowSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "フロー")
            NavigationLink {
                FlowEditorView()
            } label: {
                HStack(spacing: 12) {
                    Text("並びと項目")
                        .font(Theme.text(15))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 8)
                    Text("\(store.steps.count)項目")
                        .font(Theme.text(12))
                        .foregroundStyle(Theme.textTertiary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .card()
            }
            .buttonStyle(.plain)
        }
    }

    private var proSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Pro")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(pro.isPro ? "ひらいてあります" : "まだです")
                        .font(Theme.text(15, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                    Text("全サウンド・並びの編集")
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer(minLength: 8)
                if !pro.hasPurchased {
                    Button("見る") { showPaywall = true }
                        .buttonStyle(ChipStyle(selected: false))
                } else {
                    Text("購入済み")
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.amberDim)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 58)
            .card()

            Toggle(isOn: $pro.previewEnabled) {
                Text("Proプレビュー（確認用）")
                    .font(Theme.text(13))
                    .foregroundStyle(Theme.textSecondary)
            }
            .tint(Theme.amberDim)
        }
    }

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "通知")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(notificationStatusText)
                        .font(Theme.text(15, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                    Text("SOSの10分後の知らせに使います。")
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer(minLength: 8)
                if !notifications.isAuthorized {
                    Button("設定を開く") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .buttonStyle(ChipStyle(selected: false))
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 58)
            .card()
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "このアプリ")
            VStack(alignment: .leading, spacing: 12) {
                row("バージョン", value: versionText)
                row("作った人", value: "shodai4")
                HStack(spacing: 16) {
                    if let url = URL(string: siteURL + "privacy.html") {
                        Link("プライバシー", destination: url)
                    }
                    if let url = URL(string: siteURL + "support.html") {
                        Link("サポート", destination: url)
                    }
                    if let url = URL(string: siteURL + "terms.html") {
                        Link("利用規約", destination: url)
                    }
                }
                .font(Theme.text(12))
                .foregroundStyle(Theme.amberDim)
                .tint(Theme.amberDim)

                Text("記録も設定も、この端末の中だけに残ります。音は合成したもので、通信はしません。")
                    .font(Theme.text(11))
                    .foregroundStyle(Theme.textTertiary)
                    .lineSpacing(3)
            }
            .padding(14)
            .card()
        }
    }

    // MARK: - 小物

    private func row(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(Theme.text(13))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(Theme.text(13))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var notificationStatusText: String {
        switch notifications.status {
        case .authorized, .provisional, .ephemeral:
            return "許可されています"
        case .denied:
            return "許可されていません"
        default:
            return "まだ許可していません"
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
