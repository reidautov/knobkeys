#!/bin/zsh
# Builds build/KnobKeys.app. Usage: scripts/build_app.sh [--install]
# --install also copies it to /Applications, replacing an older copy.
#
# macOS ties the two permissions to the app's signature. If you have a signing certificate, pass its
# name in SIGN_ID and they survive rebuilds. Without one, allow them again after each build.
set -euo pipefail
cd "${0:A:h}/.."

VERSION="0.1.0"
APP="build/KnobKeys.app"

swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/KnobKeys" "$APP/Contents/MacOS/KnobKeys"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>KnobKeys</string>
  <key>CFBundleIdentifier</key><string>app.knobkeys.KnobKeys</string>
  <key>CFBundleExecutable</key><string>KnobKeys</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.4</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAudioCaptureUsageDescription</key><string>KnobKeys turns the sound going to your headset or speakers up and down before it gets there. Nothing is recorded, saved or sent anywhere.</string>
</dict></plist>
PLIST

codesign --force --sign "${SIGN_ID:--}" "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x KnobKeys || true
  rm -rf "/Applications/KnobKeys.app"
  cp -R "$APP" /Applications/
  echo "Installed /Applications/KnobKeys.app"
fi
