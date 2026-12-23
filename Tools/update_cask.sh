#!/bin/bash
# Tools/update_cask.sh — points the Homebrew cask at the version just released.
# release.sh runs it. Usage: bash Tools/update_cask.sh VERSION Hopsheet.dmg
# Tools/update_cask.sh — 把 Homebrew 的 cask 更新成剛發佈的版本，由 release.sh 執行。
#
# The cask is in the repository jackie30O7/homebrew-tap, checked out next to this one
# (set HOPSHEET_TAP to use another folder). Only Casks/hopsheet.rb is changed and committed.
set -euo pipefail
VERSION="$1"
DMG="$2"
TAP="${HOPSHEET_TAP:-$(cd "$(dirname "$0")/../.." && pwd)/homebrew-tap}"
CASK="Casks/hopsheet.rb"
if [ ! -f "$TAP/$CASK" ]; then
    echo "Homebrew: $CASK not found next to this project; the cask was not updated."
    exit 0
fi
SHA=$(shasum -a 256 "$DMG" | cut -d' ' -f1)
/usr/bin/sed -i '' -E "s/^  version \".*\"/  version \"$VERSION\"/; s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$TAP/$CASK"
grep -q "version \"$VERSION\"" "$TAP/$CASK" && grep -q "sha256 \"$SHA\"" "$TAP/$CASK" || {
    echo "✗ Homebrew: could not update $CASK" >&2
    exit 1
}
if git -C "$TAP" diff --quiet HEAD -- "$CASK"; then
    echo "Homebrew: the cask is already at $VERSION"
else
    git -C "$TAP" commit -q -m "Hopsheet $VERSION" -- "$CASK"
fi
if git -C "$TAP" remote get-url origin >/dev/null 2>&1; then
    git -C "$TAP" pull -q --rebase --autostash
    git -C "$TAP" push -q
    echo "Homebrew: cask updated to $VERSION"
else
    echo "Homebrew: cask updated to $VERSION locally (the tap has no remote yet)"
fi
