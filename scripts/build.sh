#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
binary="$(swift build -c release --show-bin-path)/ShelfPaste"
bundle="dist/ShelfPaste.app"
rm -rf "$bundle" dist/ShelfPaste-macOS.zip
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
# Keep the original GitHub release identity so upgrades retain user preferences.
BUNDLE_ID="io.github.0xallenchen.ShelfPaste"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$bundle/Contents/Info.plist"
if command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1 && [[ -f Resources/AppIcon.png ]]; then
    iconset="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$iconset"
    sips -z 16 16     Resources/AppIcon.png --out "$iconset/icon_16x16.png" >/dev/null
    sips -z 32 32     Resources/AppIcon.png --out "$iconset/icon_16x16@2x.png" >/dev/null
    sips -z 32 32     Resources/AppIcon.png --out "$iconset/icon_32x32.png" >/dev/null
    sips -z 64 64     Resources/AppIcon.png --out "$iconset/icon_32x32@2x.png" >/dev/null
    sips -z 128 128   Resources/AppIcon.png --out "$iconset/icon_128x128.png" >/dev/null
    sips -z 256 256   Resources/AppIcon.png --out "$iconset/icon_128x128@2x.png" >/dev/null
    sips -z 256 256   Resources/AppIcon.png --out "$iconset/icon_256x256.png" >/dev/null
    sips -z 512 512   Resources/AppIcon.png --out "$iconset/icon_256x256@2x.png" >/dev/null
    sips -z 512 512   Resources/AppIcon.png --out "$iconset/icon_512x512.png" >/dev/null
    cp Resources/AppIcon.png "$iconset/icon_512x512@2x.png"
    iconutil -c icns "$iconset" -o "$bundle/Contents/Resources/AppIcon.icns"
    rm -rf "$(dirname "$iconset")"
else
    cp Resources/AppIcon.icns "$bundle/Contents/Resources/"
fi
for lproj in Resources/*.lproj; do
    [[ -d "$lproj" ]] && cp -R "$lproj" "$bundle/Contents/Resources/"
done
cp Resources/Preview/Clipboard.png "$bundle/Contents/Resources/"
cp "$binary" "$bundle/Contents/MacOS/ShelfPaste"
if [[ -n "${BUILD_NUMBER:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "$bundle/Contents/Info.plist"
fi
SIGN_ID="${CODE_SIGN_IDENTITY:--}"
if [[ "$SIGN_ID" == "-" ]]; then
    codesign --force --sign - --identifier "$BUNDLE_ID" "$bundle"
else
    codesign --force --options runtime --timestamp --sign "$SIGN_ID" --identifier "$BUNDLE_ID" "$bundle"
fi
codesign --verify --strict "$bundle"
/usr/bin/ditto -c -k --norsrc --noextattr --noacl --keepParent "$bundle" dist/ShelfPaste-macOS.zip
echo "dist/ShelfPaste.app"
