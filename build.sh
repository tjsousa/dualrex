#!/bin/sh
# Builds an unsigned local DualRex.app. Distribution signing is a separate step.
set -e
cd "$(dirname "$0")"
flags="-debug-info-format none -c release --arch arm64 --arch x86_64"
swift build --disable-sandbox $flags -Xlinker -rpath -Xlinker @executable_path/../Frameworks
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
mkdir -p "$app/Contents/Frameworks"
framework=$(find .build/artifacts -name Sparkle.framework -type d -print -quit)
[ -n "$framework" ] || { echo "Sparkle.framework missing" >&2; exit 1; }
ditto "$framework" "$app/Contents/Frameworks/Sparkle.framework"
cp .build/artifacts/sparkle/Sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE.txt"
if [ -n "${SPARKLE_PUBLIC_KEY:-}" ]; then
    /usr/libexec/PlistBuddy -c "Add :SUFeedURL string https://tjsousa.github.io/dualrex/appcast.xml" "$app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :SUPublicEDKey string $SPARKLE_PUBLIC_KEY" "$app/Contents/Info.plist"
fi
cp Resources/AppIcon.icns "$app/Contents/Resources/"
echo "built $app (unsigned local build)"
