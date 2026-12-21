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
VERSION="3.10.0"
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

# Finder toolbar helper: a tiny app the user ⌘-drags into the Finder toolbar.
# Clicking it opens folderjump://finder-toolbar, so FolderJump shows its Finder menu.
HELPER="$APP/Contents/Library/FolderJump Toolbar.app"
mkdir -p "$HELPER/Contents/MacOS" "$HELPER/Contents/Resources"
echo "Compiling the Finder toolbar helper…"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" ToolbarHelper/main.swift -o "$BUILD_DIR/Toolbar-arm64"
swiftc -O -target "x86_64-apple-macos$MIN_MACOS" ToolbarHelper/main.swift -o "$BUILD_DIR/Toolbar-x86_64"
lipo -create "$BUILD_DIR/Toolbar-arm64" "$BUILD_DIR/Toolbar-x86_64" -output "$HELPER/Contents/MacOS/FolderJump Toolbar"
swift Tools/make_icon.swift "$BUILD_DIR/AppIcon.iconset"
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$HELPER/Contents/Resources/AppIcon.icns"
cat > "$HELPER/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.folderjump.toolbar</string>
    <key>CFBundleName</key><string>FolderJump</string>
    <key>CFBundleExecutable</key><string>FolderJump Toolbar</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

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
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>local.folderjump</string>
            <key>CFBundleURLSchemes</key><array><string>folderjump</string></array>
        </dict>
    </array>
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
    codesign --force -s "$SIGN_IDENTITY" -i local.folderjump.toolbar "$HELPER"
    codesign --force --deep -s "$SIGN_IDENTITY" "$APP"
else
    echo "No \"$SIGN_IDENTITY\" certificate found; signing ad-hoc."
    codesign --force -s - -i local.folderjump.toolbar "$HELPER"
    codesign --force --deep -s - "$APP"
fi
rm -rf "$BUILD_DIR"
echo "Done: $APP (version $VERSION)"

if [ "$1" = "--release" ]; then
    rm -f FolderJump.zip
    ditto -c -k --keepParent "$APP" FolderJump.zip
    echo "Release package: FolderJump.zip"
fi
