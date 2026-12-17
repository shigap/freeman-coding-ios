#!/bin/bash
# Сборка FreemanCoding.ipa из Xcode-проекта (только macOS + Xcode).
# Использование:
#   TEAM_ID=XXXXXXXXXX ./build_ipa.sh                 # авторазработческая подпись (dev certificate)
#   TEAM_ID=XXXXXXXXXX METHOD=ad-hoc ./build_ipa.sh   # ad-hoc подпись
#   TEAM_ID=XXXXXXXXXX ./build_ipa.sh sign             # подписать готовые .app предварительно
set -euo pipefail

cd "$(dirname "$0")"

PROJECT="FreemanCoding/FreemanCoding.xcodeproj"
SCHEME="FreemanCoding"
BUILD_DIR="build"
ARCHIVE="$BUILD_DIR/FreemanCoding.xcarchive"
IPA_DIR="$BUILD_DIR/ipa"
EXPORT_OPTS="$BUILD_DIR/ExportOptions.plist"

TEAM_ID="${TEAM_ID:-YOUR_TEAM_ID}"
METHOD="${METHOD:-development}"

if [ "$TEAM_ID" = "YOUR_TEAM_ID" ]; then
  echo "Укажите TEAM_ID: TEAM_ID=XXXXXXXXXX ./build_ipa.sh"
  echo "(Team ID виден в Xcode → Signing & Capabilities → Team или в developer.apple.com)"
  exit 1
fi

mkdir -p "$BUILD_DIR"

cat > "$EXPORT_OPTS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>$METHOD</string>
    <key>teamID</key><string>$TEAM_ID</string>
    <key>signingStyle</key><string>automatic</string>
    <key>compileBitcode</key><false/>
    <key>stripSwiftSymbols</key><true/>
    <key>thinning</key><string>&lt;none&gt;</string>
</dict>
</plist>
EOF

xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -archivePath "$ARCHIVE" \
  DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates archive

xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$IPA_DIR" \
  -exportOptionsPlist "$EXPORT_OPTS" \
  -allowProvisioningUpdates

echo "Готово: $IPA_DIR/FreemanCoding.ipa"
ls -l "$IPA_DIR"
