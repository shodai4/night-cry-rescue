#!/usr/bin/env bash
set -euo pipefail

echo "== 1. 計算と同梱物の点検"
python3 scripts/verify-logic.py

echo "== 1b. 音源の点検（形式・クリッピング・無音・ループの継ぎ目）"
if python3 -c "import numpy" >/dev/null 2>&1; then
  python3 scripts/verify_sounds.py
else
  echo "（numpy 未導入のため省略。verify-logic が形式・割れ・無音・継ぎ目を点検済み）"
fi

echo "== 2. XcodeGen"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate
xcodebuild -list -project NightCryRescue.xcodeproj

echo "== 3. シミュレータ・ユニットテスト"
# 端末は名前ではなく UDID で指定する（名前だけだと先頭の空白や OS 違いで取り違える）。
DEVICE_JSON=$(xcrun simctl list devices available --json)
DEVICE_ID=$(printf '%s' "$DEVICE_JSON" | python3 -c '
import json, sys
runtime_devices = json.load(sys.stdin).get("devices", {})
for runtime in sorted(runtime_devices, reverse=True):
    if "SimRuntime.iOS-" not in runtime:
        continue
    for device in runtime_devices[runtime]:
        if device.get("isAvailable") and device.get("name", "").startswith("iPhone"):
            print(device["udid"])
            sys.exit(0)
')
if [ -z "$DEVICE_ID" ]; then
  echo "使える iPhone シミュレータがありません"
  exit 1
fi
echo "使うシミュレータ: $DEVICE_ID"
xcodebuild test \
  -project NightCryRescue.xcodeproj \
  -scheme NightCryRescue \
  -destination "id=$DEVICE_ID" \
  CODE_SIGNING_ALLOWED=NO

echo "== 4. TestFlight ビルド・アップロード"
bash scripts/ci-testflight.sh
