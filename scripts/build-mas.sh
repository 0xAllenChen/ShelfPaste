#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="com.openallen.shelfpaste"
ENTITLEMENTS="Resources/ShelfPaste-MAS.entitlements"

# Build Universal binary (Apple Silicon + Intel) by default; override with MAS_ARCHS="arm64" if needed.
ARCH_FLAGS=()
for arch in ${MAS_ARCHS:-arm64 x86_64}; do
    ARCH_FLAGS+=(--arch "$arch")
done

swift build -c release "${ARCH_FLAGS[@]}" -Xswiftc -DAPP_STORE
binary="$(swift build -c release "${ARCH_FLAGS[@]}" -Xswiftc -DAPP_STORE --show-bin-path)/ShelfPaste"

bundle="dist/ShelfPaste.app"
pkg="dist/ShelfPaste-MAS.pkg"
rm -rf "$bundle" "$pkg"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"

cp Resources/Info.plist "$bundle/Contents/Info.plist"
if [[ -n "${BUILD_NUMBER:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "$bundle/Contents/Info.plist"
fi
if [[ -n "${SHORT_VERSION:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${SHORT_VERSION}" "$bundle/Contents/Info.plist"
fi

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

# Embed Mac App Store provisioning profile when available.
PROFILE="${PROVISIONING_PROFILE:-}"
if [[ -z "$PROFILE" && -f "Resources/ShelfPaste-MAS.provisionprofile" ]]; then
    PROFILE="Resources/ShelfPaste-MAS.provisionprofile"
fi
if [[ -n "$PROFILE" ]]; then
    cp "$PROFILE" "$bundle/Contents/embedded.provisionprofile"
else
    echo "Warning: PROVISIONING_PROFILE not set (and Resources/ShelfPaste-MAS.provisionprofile not found)." >&2
    echo "         Download a Mac App Store Distribution profile for $BUNDLE_ID from Apple Developer Portal before uploading." >&2
fi

# Auto-detect Mac App Store signing identities if not explicitly provided.
find_identity() {
    local pattern="$1"
    security find-identity -v 2>/dev/null | awk -F'"' -v p="$pattern" '$2 ~ p { print $2; exit }'
}

APP_SIGN_ID="${APP_SIGN_IDENTITY:-$(find_identity 'Apple Distribution:|3rd Party Mac Developer Application:')}"
INSTALLER_SIGN_ID="${INSTALLER_SIGN_IDENTITY:-$(find_identity '3rd Party Mac Developer Installer:|Mac Installer Distribution:')}"

if [[ -z "$APP_SIGN_ID" ]]; then
    echo "Error: Could not find an 'Apple Distribution' or '3rd Party Mac Developer Application' certificate in your keychain." >&2
    echo "       Pass APP_SIGN_IDENTITY=\"...\" or create/install the certificate in Xcode -> Settings -> Accounts." >&2
    exit 1
fi
if [[ -z "$INSTALLER_SIGN_ID" ]]; then
    echo "Error: Could not find a '3rd Party Mac Developer Installer' or 'Mac Installer Distribution' certificate in your keychain." >&2
    echo "       Pass INSTALLER_SIGN_IDENTITY=\"...\" or create/install it in Apple Developer Portal." >&2
    exit 1
fi

echo "Signing app with: $APP_SIGN_ID"
codesign --force --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --identifier "$BUNDLE_ID" \
    --sign "$APP_SIGN_ID" \
    "$bundle"
codesign --verify --strict --verbose=2 "$bundle"

echo "Building installer package with: $INSTALLER_SIGN_ID"
productbuild --component "$bundle" /Applications --sign "$INSTALLER_SIGN_ID" "$pkg"
pkgutil --check-signature "$pkg"

echo ""
echo "Ready for Mac App Store upload: $pkg"
echo "Upload using Apple Transporter (Mac App Store) or:"
echo "  xcrun altool --upload-app -f \"$pkg\" -t macos -u <apple-id> -p <app-specific-password>"
