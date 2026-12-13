#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
binary="$(swift build -c release --show-bin-path)/ShelfPaste"
bundle="dist/ShelfPaste.app"
rm -rf "$bundle" dist/ShelfPaste-macOS.zip
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
cp Resources/AppIcon.icns "$bundle/Contents/Resources/"
cp Resources/Preview/Clipboard.png "$bundle/Contents/Resources/"
cp "$binary" "$bundle/Contents/MacOS/ShelfPaste"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --identifier io.github.0xallenchen.ShelfPaste "$bundle"
codesign --verify --strict "$bundle"
/usr/bin/ditto -c -k --norsrc --noextattr --noacl --keepParent "$bundle" dist/ShelfPaste-macOS.zip
echo "dist/ShelfPaste.app"
