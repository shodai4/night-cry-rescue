# よるレスキュー

深夜の泣き対応を、片手ひとつで。
夜中に泣き出したときの「次に何をするか」と「さっき何をしたか」だけを、画面の下に集めたアプリ。

- iOS 17 以降 / iPhone / 縦向き / 日本語
- Bundle ID: `com.shodai4.nightcryrescue`
- 買い切り Pro: `com.shodai4.nightcryrescue.pro`（¥600 予定）
- 通信しません。音源はすべてアプリに同梱（合成した WAV）

## できること

1. **泣き対応のフローチャート（1画面）** — はじまり → おむつ → ミルク・授乳 → ゲップ → 室温・服装 → 抱っこ → 見守り待機 → おわり。ノードは矢印でつながり、いまのノードだけが灯る。下の「はい（すんだ）／いいえ（あとで）」で分岐をたどると、図が現在地を追いかける。すんだ時刻はノードに、前回の時刻は次の候補と図の下（例: `前回 23分前`）に残る。リセットはひと押し、押し間違いはその場で戻せる。
2. **泣き止み音（完全オフライン）** — ホワイトノイズ / 雨音 / ビニール袋 / ドライヤー / 掃除機 / 換気扇 / 波の音 / 小川 / 電車 / 車 / 焚き火 / 心音 / シーシー音の13本。シームレスループ、15・30・60分のオフタイマー（12秒フェードアウト）、画面ロック中も再生。
3. **限界・交代SOS** — 送信前に文面を確認。開始時刻とチェック履歴をまとめて共有シート（LINE・メッセージ等）へ。送信の10分後に、返事がなければ通知。
4. **Pro** — 全サウンド、並びの入れかえ、項目の追加（4つまで）。買い切り。広告なし。

## 構成

```
project.yml                  XcodeGen の定義（アプリ + ユニットテスト）
NightCryRescue.storekit      ローカル課金テスト用の設定
Sources/
  NightCryRescueApp.swift    起動
  Design/Theme.swift         配色・書体・ボタン（'暗い部屋で眩しくない' の一元化）
  Models/                    計算だけを持つ（テスト対象）
    CheckStep / FlowRules / FlowMap / RelativeTime / CheckRecord / RescueText
    SoundCatalog / OffTimer
  Store/
    RescueStore              記録とフローの保存（UserDefaults）
    SoundEngine              AVAudioPlayer / バックグラウンド再生 / オフタイマー
    ProStore                 StoreKit 2
    NotificationScheduler    SOSの10分後の通知
  Views/                     画面
    FlowChartView            フローチャート（ノード・矢印・はい／いいえの分岐）
    DecisionBar              図の下の「はい」「いいえ」
Resources/
  Info.plist                 UIBackgroundModes: audio / UIUserInterfaceStyle: Dark
  PrivacyInfo.xcprivacy      UserDefaults（CA92.1）のみ
  Assets.xcassets/AppIcon    1024×1024 RGB
  Sounds/*.wav               13本（44.1kHz / 16bit / モノラル）
Tests/                       XCTest（計算・保存・文面）
scripts/
  generate_sounds.py         音源の合成（再生成できる）
  generate_icon.py           アイコンの生成
  verify-logic.py            計算の写し・同梱物の点検（Xcode不要）
  verify_sounds.py           音源の点検（形式・クリッピング・無音・ループの継ぎ目）
  check-syntax.py            Swift の構文点検（tree-sitter）
  ci-ios.sh                  手元の点検（計算 + 構文）
  ci-testflight.sh           TestFlight 配信
docs/                        GitHub Pages（index / privacy / support / terms）と申請情報
.github/workflows/ios.yml    CI（点検 → ビルド → ユニットテスト → TestFlight）
```

## 開発

```bash
# プロジェクトを作る
brew install xcodegen
xcodegen generate

# 署名なしでビルド
xcodebuild build -project NightCryRescue.xcodeproj -scheme NightCryRescue \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO

# ユニットテスト
xcodebuild test -project NightCryRescue.xcodeproj -scheme NightCryRescue \
  -destination 'platform=iOS Simulator,name=iPhone 16'

# Xcode が無い環境でも
python3 scripts/verify-logic.py     # 計算の写し + 同梱物（numpy 不要）
python3 scripts/verify_sounds.py    # 音源の点検（numpy）
python3 scripts/check-syntax.py     # tree-sitter（pip install tree-sitter tree-sitter-swift）
```

課金の確認は、Xcode の Scheme → Edit Scheme → Run → Options で
`NightCryRescue.storekit` を選ぶか、設定の「Proプレビュー（確認用）」をオンにする。

## 音源

`scripts/generate_sounds.py` が合成する（numpy のみ）。外部の音源は使っていない。
ループの継ぎ目は、先頭を末尾へクロスフェードして作る（環のつなぎ目が、元の音で
隣り合っていた2つのサンプルになる）。どの音にも 7.8kHz のゆるいローパスをかけ、
音量は音ごとに RMS をそろえ、山が高いものは丸めて抑える。
再生成しても同じ音になるよう乱数の種を固定している。

```bash
python3 scripts/generate_sounds.py
python3 scripts/verify_sounds.py   # 割れ・無音・継ぎ目の段差・高域を点検
```

## 判断したこと（意図的な差分）

- **広告は入れていない。** 当初案の「Proで広告非表示」は、このアプリでは意味を持たせなかった。理由は二つ。夜中に開く画面に広告の明るさが乗らないこと、そして「通信しない」と言い切れることが夜の道具として強いこと。収益は買い切りのみ。広告を足す場合は `SoundSheet` の下部と `Resources/PrivacyInfo.xcprivacy` の追記が必要になる。
- **音の解錠は4本無料 / 9本Pro。** 無料でもホワイトノイズ・雨音・ドライヤー・心音で足りることが多い。夜に効く残り（掃除機・換気扇・水の音・のりもの・焚き火・シーシー音）をProに置いた。
- **Proは買い切り。** サブスクは使わない（深夜の道具に、毎月の請求を重ねない）。
- **記録は端末内のみ。** 夫婦間の同期は、姉妹アプリ『よるバトン』の役目にした。
- **フローチャートの現在地は保存しない。** ノードの状態と「いま」は、記録（すんだ・あとで）と並び順から毎回導く（`FlowMap`）。並び替えや取り消しのあとも、図と記録が食い違わない。
- **「いいえ」は「あとで」。** すんだ記録とは分けて持ち、図には点線で残す。あとで押したノードをタップすれば、すんだに変えられる。夜のうちに順番を飛ばしても、記録が嘘にならない。

## 未了（次の段）

- GitHub リポジトリ作成 / push（`shodai4/night-cry-rescue`）
- App Store Connect のアプリ登録、商品 `...pro` の作成、GitHub Secrets 登録
- TestFlight 配信と実機確認（音・ロック中の再生・SOS共有・通知・Proプレビュー）
- スクリーンショット5枚の撮影
