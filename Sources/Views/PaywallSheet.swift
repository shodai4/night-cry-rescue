import SwiftUI

/// 買い切り。押しつけない。何がひらくかだけを書く。
struct PaywallSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var pro: ProStore

    private let benefits: [(String, String)] = [
        ("掃除機・換気扇・波の音ほか", "夜に効く音を、すべて使えます"),
        ("並びの入れかえ", "この家の順に、朝でも直せます"),
        ("項目の追加", "4つまで、自分の言葉で足せます"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Pro")
                    .font(Theme.text(20, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Button("とじる") { dismiss() }
                    .buttonStyle(QuietButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("買い切りです。毎月の支払いはありません。")
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.textSecondary)

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(benefits.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Theme.amber)
                                    .frame(width: 16, height: 18)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.0)
                                        .font(Theme.text(15, weight: .medium))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(item.1)
                                        .font(Theme.text(12))
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }
                        }
                    }

                    Text("無料のままでも、ホワイトノイズ・雨音・ドライヤー・心音と、おむつ・ミルク・交代SOSは使えます。")
                        .font(Theme.text(12))
                        .foregroundStyle(Theme.textTertiary)
                        .lineSpacing(3)

                    VStack(spacing: 10) {
                        Button {
                            Task { await pro.purchase() }
                        } label: {
                            Text(purchaseLabel)
                        }
                        .buttonStyle(SolidButtonStyle(fill: Theme.amberDim, textColor: Theme.background))
                        .disabled(pro.isLoading || pro.product == nil)

                        Button("購入を復元") {
                            Task { await pro.restore() }
                        }
                        .buttonStyle(QuietButtonStyle())
                    }

                    if let message = pro.message {
                        Text(message)
                            .font(Theme.text(12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .task { await pro.loadProduct() }
    }

    private var purchaseLabel: String {
        if pro.hasPurchased { return "購入済み" }
        if pro.isLoading { return "読み込み中" }
        if let price = pro.priceText { return "Proを買う　\(price)" }
        return "Proを買う"
    }
}
