#!/bin/bash
# 用法：./setup.sh ~/Downloads/GoogleService-Info.plist
# 將 Firebase 俾你嘅設定檔放入 project，同埋寫好 Google 登入要用嘅 URL scheme。可以重複行。
set -euo pipefail
cd "$(dirname "$0")"
BUNDLE_ID="dev.ayeung.juniorchinese"
SRC="${1:-}"
if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then
  echo "用法：./setup.sh <GoogleService-Info.plist 嘅路徑>"
  echo "喺 Firebase console → Project settings → Your apps → Add app → iOS（Bundle ID：$BUNDLE_ID）下載。"
  exit 1
fi
PB=/usr/libexec/PlistBuddy
if ! REVERSED=$($PB -c "Print :REVERSED_CLIENT_ID" "$SRC" 2>/dev/null); then
  echo "呢個 plist 入面冇 REVERSED_CLIENT_ID。"
  echo "要先喺 Firebase console → Authentication → Sign-in method 開啟 Google，再重新下載 GoogleService-Info.plist。"
  exit 1
fi
FOUND=$($PB -c "Print :BUNDLE_ID" "$SRC" 2>/dev/null || true)
if [ "$FOUND" != "$BUNDLE_ID" ]; then
  echo "Bundle ID 唔夾：plist 係「$FOUND」，個 app 係「$BUNDLE_ID」。Firebase 嗰個 iOS app 要用 $BUNDLE_ID。"
  exit 1
fi
cp "$SRC" LearnHanzi/GoogleService-Info.plist
cat > Config/Google.xcconfig <<XC
// 由 setup.sh 由 GoogleService-Info.plist 讀出嚟寫入（REVERSED_CLIENT_ID）。
GOOGLE_REVERSED_CLIENT_ID = $REVERSED
XC
echo "✔ 設定好。而家可以開 LearnHanzi.xcodeproj："
echo "    open LearnHanzi.xcodeproj"
