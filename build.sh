#!/bin/sh
# Builds DualRex.app. Signs with your Apple Development identity if you have one
# (keeps Accessibility access across rebuilds), otherwise ad hoc.
set -e
cd "$(dirname "$0")"
flags="-c release --arch arm64 --arch x86_64"
swift build $flags
app=build/DualRex.app
rm -rf "$app" && mkdir -p "$app/Contents/MacOS"
cp "$(swift build $flags --show-bin-path)/DualRex" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.tjsousa.dualrex</string>
  <key>CFBundleName</key><string>DualRex</string>
  <key>CFBundleExecutable</key><string>DualRex</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION:-0.1.0}</string>
  <key>CFBundleVersion</key><string>${VERSION:-0.1.0}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
EOF
identity=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')
codesign --force --options runtime --sign "${identity:--}" "$app"
echo "built $app (signed: ${identity:-ad hoc})"
