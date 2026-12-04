#!/usr/bin/env bash
# よるレスキュー: GitHub Actions から App Store Connect(TestFlight) へ配信する。
# 必要な Secrets: APP_STORE_CONNECT_KEY_ID / APP_STORE_CONNECT_ISSUER_ID /
#                 APP_STORE_CONNECT_PRIVATE_KEY(p8の中身) / APPLE_TEAM_ID
set -euo pipefail

APP_NAME="NightCryRescue"
SCHEME="NightCryRescue"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

: "${KEY_ID:?APP_STORE_CONNECT_KEY_ID is missing}"
: "${ISSUER_ID:?APP_STORE_CONNECT_ISSUER_ID is missing}"
: "${TEAM_ID:?APPLE_TEAM_ID is missing}"
: "${PRIVATE_KEY:?APP_STORE_CONNECT_PRIVATE_KEY is missing}"

echo "== Toolchain"
xcodebuild -version
ls -d /Applications/Xcode*.app || true

echo "== 計算と同梱物の点検"
python3 scripts/verify-logic.py

echo "== XcodeGen"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate
xcodebuild -list -project "$APP_NAME.xcodeproj"

echo "== 同梱物の申告（バックグラウンド再生・ダーク・暗号化）"
python3 - <<'PY'
import plistlib
import sys

with open("Resources/Info.plist", "rb") as f:
    info = plistlib.load(f)

problems = []
if "audio" not in (info.get("UIBackgroundModes") or []):
    problems.append("UIBackgroundModes に audio がありません")
if info.get("UIUserInterfaceStyle") != "Dark":
    problems.append("UIUserInterfaceStyle が Dark ではありません")
if info.get("ITSAppUsesNonExemptEncryption") is not False:
    problems.append("ITSAppUsesNonExemptEncryption が false ではありません")
if problems:
    print("Info.plist の問題: " + " / ".join(problems))
    sys.exit(1)
print("Info.plist OK（バックグラウンド音声・ダーク固定・暗号化なし）")
PY
test -s Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
echo "== 音源（形式・クリッピング・無音・ループの継ぎ目）"
if python3 -c "import numpy" >/dev/null 2>&1; then
  python3 scripts/verify_sounds.py
else
  echo "（numpy 未導入のため省略。verify-logic が形式・割れ・無音・継ぎ目を点検済み）"
fi

echo "== Install App Store Connect API key"
KEY_DIR="$HOME/.appstoreconnect/private_keys"
mkdir -p "$KEY_DIR"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_DIR/AuthKey_${KEY_ID}.p8"
chmod 600 "$KEY_DIR/AuthKey_${KEY_ID}.p8"
KEY_PATH="$RUNNER_TEMP/AuthKey_${KEY_ID}.p8"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_PATH"
chmod 600 "$KEY_PATH"

AUTH_ARGS=(-allowProvisioningUpdates
           -authenticationKeyPath "$KEY_PATH"
           -authenticationKeyID "$KEY_ID"
           -authenticationKeyIssuerID "$ISSUER_ID")

ARCHIVE="$RUNNER_TEMP/${APP_NAME}.xcarchive"
EXPORT_DIR="$RUNNER_TEMP/export"
EXPORT_OPTIONS="$RUNNER_TEMP/ExportOptions.plist"

write_export_options() { # $1 = destination, $2 = method
  rm -f "$EXPORT_OPTIONS"
  plutil -create xml1 "$EXPORT_OPTIONS"
  plutil -insert method -string "$2" "$EXPORT_OPTIONS"
  plutil -insert teamID -string "$TEAM_ID" "$EXPORT_OPTIONS"
  plutil -insert signingStyle -string automatic "$EXPORT_OPTIONS"
  plutil -insert destination -string "$1" "$EXPORT_OPTIONS"
  plutil -insert manageAppVersionAndBuildNumber -bool false "$EXPORT_OPTIONS"
  plutil -insert uploadSymbols -bool true "$EXPORT_OPTIONS"
  plutil -insert stripSwiftSymbols -bool true "$EXPORT_OPTIONS"
  plutil -lint "$EXPORT_OPTIONS"
}

# 端末が登録されていないチームのため、まず署名なしでアーカイブし、
# 書き出し（export）時にクラウド署名で配布用に署名する。
# それでも通らない場合は署名ありのアーカイブで再試行する。
archive_unsigned() {
  echo "== Archive (build $BUILD_NUMBER, unsigned)"
  rm -rf "$ARCHIVE"
  xcodebuild archive \
    -project "$APP_NAME.xcodeproj" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE" \
    "${AUTH_ARGS[@]}" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
}

archive_signed() {
  echo "== Archive (build $BUILD_NUMBER, cloud signing)"
  rm -rf "$ARCHIVE"
  xcodebuild archive \
    -project "$APP_NAME.xcodeproj" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE" \
    "${AUTH_ARGS[@]}" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER"
}

export_ipa() {
  local method
  for method in app-store-connect app-store; do
    echo "== Export IPA (method=$method)"
    write_export_options export "$method"
    rm -rf "$EXPORT_DIR"
    mkdir -p "$EXPORT_DIR"
    if xcodebuild -exportArchive \
        -archivePath "$ARCHIVE" \
        -exportOptionsPlist "$EXPORT_OPTIONS" \
        -exportPath "$EXPORT_DIR" \
        "${AUTH_ARGS[@]}"; then
      return 0
    fi
    echo "method=$method での書き出しに失敗。次の方法を試す"
  done
  return 1
}

sign_embedded_frameworks() {
  local APP_PATH="$ARCHIVE/Products/Applications/${APP_NAME}.app"
  echo "== 埋め込みフレームワークに仮署名（あれば）"
  if [ -d "$APP_PATH/Frameworks" ]; then
    local item
    for item in "$APP_PATH"/Frameworks/*; do
      [ -e "$item" ] || continue
      /usr/bin/codesign --force --sign - --timestamp=none "$item" >/dev/null 2>&1 || true
      if /usr/bin/codesign --verify --strict "$item" >/dev/null 2>&1; then
        echo "ad-hoc signed: $(basename "$item")"
      else
        echo "WARNING: 仮署名に失敗: $(basename "$item")"
      fi
    done
  else
    echo "（埋め込みフレームワークなし）"
  fi
}

pipelines() {
  if archive_unsigned; then
    sign_embedded_frameworks
    if export_ipa; then
      return 0
    fi
    echo "署名なしアーカイブからの書き出しに失敗した。署名ありで作り直す"
  fi
  archive_signed
  export_ipa
}

if ! pipelines; then
  echo "IPA を書き出せませんでした"
  exit 1
fi

IPA=$(ls -1 "$EXPORT_DIR"/*.ipa | head -n 1)
test -n "$IPA"
echo "IPA: $IPA"
unzip -p "$IPA" "Payload/*.app/Info.plist" > "$RUNNER_TEMP/ipa-info.plist"
echo "== IPA の申告"
plutil -extract CFBundleIdentifier raw -o - "$RUNNER_TEMP/ipa-info.plist"
plutil -extract CFBundleShortVersionString raw -o - "$RUNNER_TEMP/ipa-info.plist"
IPA_BUILD=$(plutil -extract CFBundleVersion raw -o - "$RUNNER_TEMP/ipa-info.plist")
echo "build: $IPA_BUILD"
if [ "$IPA_BUILD" != "$BUILD_NUMBER" ]; then
  echo "想定と違うビルド番号: $IPA_BUILD（期待 $BUILD_NUMBER）"
  exit 1
fi

echo "== Upload to TestFlight"
UPLOAD_OK=0
if xcrun --find altool >/dev/null 2>&1; then
  echo "altool で送信"
  if xcrun altool --upload-app -f "$IPA" -t ios \
      --apiKey "$KEY_ID" --apiIssuer "$ISSUER_ID" --output-format json; then
    UPLOAD_OK=1
  fi
else
  echo "altool が見つからない"
fi

if [ "$UPLOAD_OK" -eq 0 ]; then
  echo "== xcodebuild（destination=upload）で送信"
  UPLOAD_OPTIONS="$RUNNER_TEMP/ExportOptions-upload.plist"
  rm -f "$UPLOAD_OPTIONS"
  plutil -create xml1 "$UPLOAD_OPTIONS"
  plutil -insert method -string app-store-connect "$UPLOAD_OPTIONS"
  plutil -insert teamID -string "$TEAM_ID" "$UPLOAD_OPTIONS"
  plutil -insert signingStyle -string automatic "$UPLOAD_OPTIONS"
  plutil -insert destination -string upload "$UPLOAD_OPTIONS"
  plutil -insert manageAppVersionAndBuildNumber -bool false "$UPLOAD_OPTIONS"
  plutil -insert uploadSymbols -bool true "$UPLOAD_OPTIONS"
  plutil -insert stripSwiftSymbols -bool true "$UPLOAD_OPTIONS"
  plutil -lint "$UPLOAD_OPTIONS"
  UPLOAD_DIR="$RUNNER_TEMP/upload"
  rm -rf "$UPLOAD_DIR"
  mkdir -p "$UPLOAD_DIR"
  xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$UPLOAD_OPTIONS" \
    -exportPath "$UPLOAD_DIR" \
    "${AUTH_ARGS[@]}"
fi

echo "== Done: build $BUILD_NUMBER uploaded"
