#!/bin/sh
# Builds an unsigned local DualRex.app. Distribution signing is a separate step.
set -e
cd "$(dirname "$0")"
flags="-debug-info-format none -c release --arch arm64 --arch x86_64"
swift build --disable-sandbox $flags
app=build/DualRex.app
rm -rf "$app" && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build --disable-sandbox $flags --show-bin-path)/DualRex" "$app/Contents/MacOS/"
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
  <key>CFBundleIconFile</key><string>AppIcon</string>
</dict></plist>
EOF
for bundle in "$(swift build --disable-sandbox $flags --show-bin-path)"/*.bundle; do
    [ ! -d "$bundle" ] || cp -R "$bundle" "$app/Contents/Resources/"
done
cp Resources/AppIcon.icns "$app/Contents/Resources/"
echo "built $app (unsigned local build)"
