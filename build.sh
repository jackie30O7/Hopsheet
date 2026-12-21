#!/bin/bash
# Build FolderJump.app as a universal app (Apple Silicon + Intel).
#
#   bash build.sh             → builds FolderJump.app
#   bash build.sh --release   → also creates FolderJump.zip for GitHub Releases
#
# Requires the Xcode Command Line Tools (xcode-select --install).
set -e
cd "$(dirname "$0")"

APP="FolderJump.app"
VERSION="3.7.0"
MIN_MACOS="14.0"
BUILD_DIR=".build"

rm -rf "$APP" "$BUILD_DIR"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD_DIR"

echo "Compiling for Apple Silicon…"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/FolderJump-arm64"
echo "Compiling for Intel…"
swiftc -O -target "x86_64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/FolderJump-x86_64"
lipo -create "$BUILD_DIR/FolderJump-arm64" "$BUILD_DIR/FolderJump-x86_64" \
     -output "$APP/Contents/MacOS/FolderJump"

# Translations: every Resources/<lang>.lproj folder is included automatically
cp -R Resources/*.lproj "$APP/Contents/Resources/"
LOCALIZATIONS=""
for dir in Resources/*.lproj; do
    LOCALIZATIONS+="        <string>$(basename "$dir" .lproj)</string>"$'\n'
done

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.folderjump</string>
    <key>CFBundleName</key><string>FolderJump</string>
    <key>CFBundleExecutable</key><string>FolderJump</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
${LOCALIZATIONS}    </array>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>FolderJump needs to read which folders are open in Finder.</string>
</dict>
</plist>
EOF

# Signing: if a code-signing certificate named "$SIGN_IDENTITY" is in your keychain, use it.
# The app then keeps the same identity on every build, so macOS keeps its Accessibility permission.
# Otherwise fall back to ad-hoc signing (the permission must be granted again after each build).
SIGN_IDENTITY="${FOLDERJUMP_SIGN_IDENTITY:-Local Code Signing}"
if security find-certificate -c "$SIGN_IDENTITY" >/dev/null 2>&1; then
    echo "Signing with \"$SIGN_IDENTITY\"…"
    codesign --force --deep -s "$SIGN_IDENTITY" "$APP"
else
    echo "No \"$SIGN_IDENTITY\" certificate found; signing ad-hoc."
    codesign --force --deep -s - "$APP"
fi
rm -rf "$BUILD_DIR"
echo "Done: $APP (version $VERSION)"

if [ "$1" = "--release" ]; then
    rm -f FolderJump.zip
    ditto -c -k --keepParent "$APP" FolderJump.zip
    echo "Release package: FolderJump.zip"
fi
