#!/bin/bash
# Build Hopsheet.app as a universal app (Apple Silicon + Intel).
#
#   bash build.sh             → builds Hopsheet.app
#   bash build.sh --release   → also creates Hopsheet.zip (for the in-app updater) and Hopsheet.dmg (for people)
#
# Requires the Xcode Command Line Tools (xcode-select --install).
set -e
cd "$(dirname "$0")"

# Check for macOS 14+, the Command Line Tools and Swift; offers to install what is missing
source Tools/preflight.sh
preflight_build

APP="Hopsheet.app"
VERSION="4.19.12"
MIN_MACOS="14.0"
BUILD_DIR=".build"

rm -rf "$APP" "$BUILD_DIR"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD_DIR"

echo "Compiling for Apple Silicon…"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/Hopsheet-arm64"
echo "Compiling for Intel…"
swiftc -O -target "x86_64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/Hopsheet-x86_64"
lipo -create "$BUILD_DIR/Hopsheet-arm64" "$BUILD_DIR/Hopsheet-x86_64" \
     -output "$APP/Contents/MacOS/Hopsheet"

# Finder toolbar helper: a tiny app the user ⌘-drags into the Finder toolbar.
# Clicking it opens hopsheet://finder-toolbar, so Hopsheet shows its Finder menu.
HELPER="$APP/Contents/Library/Hopsheet Toolbar.app"
mkdir -p "$HELPER/Contents/MacOS" "$HELPER/Contents/Resources"
echo "Compiling the Finder toolbar helper…"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" ToolbarHelper/main.swift -o "$BUILD_DIR/Toolbar-arm64"
swiftc -O -target "x86_64-apple-macos$MIN_MACOS" ToolbarHelper/main.swift -o "$BUILD_DIR/Toolbar-x86_64"
lipo -create "$BUILD_DIR/Toolbar-arm64" "$BUILD_DIR/Toolbar-x86_64" -output "$HELPER/Contents/MacOS/Hopsheet Toolbar"
swift Tools/make_icon.swift "$BUILD_DIR/AppIcon.iconset"
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$HELPER/Contents/Resources/AppIcon.icns"
cp "$HELPER/Contents/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cat > "$HELPER/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>app.hopsheet.toolbar</string>
    <key>CFBundleName</key><string>Hopsheet</string>
    <key>CFBundleExecutable</key><string>Hopsheet Toolbar</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>NSHumanReadableCopyright</key><string>© 2026 Jackie30O7 · MIT License</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

# Translations: every Resources/<lang>.lproj folder is included automatically
cp -R Resources/*.lproj "$APP/Contents/Resources/"
cp THIRD_PARTY_NOTICES.md "$APP/Contents/Resources/"   # shown in About Hopsheet
cp CHANGELOG.md "$APP/Contents/Resources/"             # shown in Version History
bash Tools/make_manual.sh                               # docs/manual/: the same guide for GitHub
LOCALIZATIONS=""
for dir in Resources/*.lproj; do
    LOCALIZATIONS+="        <string>$(basename "$dir" .lproj)</string>"$'\n'
done

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>app.hopsheet</string>
    <key>CFBundleName</key><string>Hopsheet</string>
    <key>CFBundleExecutable</key><string>Hopsheet</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>NSHumanReadableCopyright</key><string>© 2026 Jackie30O7 · MIT License</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
${LOCALIZATIONS}    </array>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>app.hopsheet</string>
            <key>CFBundleURLSchemes</key><array><string>hopsheet</string></array>
        </dict>
    </array>
    <key>NSAppleEventsUsageDescription</key>
    <string>Hopsheet needs to read which folders are open in Finder.</string>
</dict>
</plist>
EOF

# Signing: if a code-signing certificate named "$SIGN_IDENTITY" is in your keychain, use it.
# The app then keeps the same identity on every build, so macOS keeps its Accessibility permission.
# Otherwise fall back to ad-hoc signing (the permission must be granted again after each build).
SIGN_IDENTITY="${HOPSHEET_SIGN_IDENTITY:-Local Code Signing}"
if security find-certificate -c "$SIGN_IDENTITY" >/dev/null 2>&1; then
    echo "Signing with \"$SIGN_IDENTITY\"…"
    codesign --force -s "$SIGN_IDENTITY" -i app.hopsheet.toolbar "$HELPER"
    codesign --force --deep -s "$SIGN_IDENTITY" "$APP"
else
    echo "No \"$SIGN_IDENTITY\" certificate found; signing ad-hoc."
    codesign --force -s - -i app.hopsheet.toolbar "$HELPER"
    codesign --force --deep -s - "$APP"
fi
rm -rf "$BUILD_DIR"
echo "Done: $APP (version $VERSION)"

if [ "$1" = "--release" ]; then
    rm -f Hopsheet.zip
    # --norsrc --noextattr: no AppleDouble "._" files or extended attributes in the zip
    ditto -c -k --norsrc --noextattr --noqtn --keepParent "$APP" Hopsheet.zip
    echo "Release package: Hopsheet.zip"

    # Disk image: the app plus a shortcut to Applications, so installing is one drag
    # 磁碟映像檔：App 加上「應用程式」的捷徑，拖一下就裝好
    rm -f Hopsheet.dmg
    STAGE=$(mktemp -d)
    ditto --norsrc --noextattr --noqtn "$APP" "$STAGE/Hopsheet.app"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -quiet -volname "Hopsheet $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov Hopsheet.dmg
    rm -rf "$STAGE"
    codesign --force --sign "$SIGN_IDENTITY" Hopsheet.dmg 2>/dev/null || true
    echo "Release package: Hopsheet.dmg"
fi
