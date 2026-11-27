#!/usr/bin/env bash
set -euo pipefail

echo "== 1. 計算と同梱物の点検"
python3 scripts/verify-logic.py

echo "== 2. XcodeGen"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate
xcodebuild -list -project NightCryRescue.xcodeproj

echo "== 3. シミュレータ・ユニットテスト"
DEVICE=$(xcrun simctl list devices available | awk -F'(' '/iPhone/ {gsub(/[[:space:]]+$/, "", $1); print $1; exit}')
if [ -z "$DEVICE" ]; then
  echo "使える iPhone シミュレータがありません"
  exit 1
fi
echo "使うシミュレータ: $DEVICE"
xcodebuild test \
  -project NightCryRescue.xcodeproj \
  -scheme NightCryRescue \
  -destination "platform=iOS Simulator,name=$DEVICE" \
  CODE_SIGNING_ALLOWED=NO

echo "== 4. TestFlight ビルド・アップロード"
bash scripts/ci-testflight.sh
