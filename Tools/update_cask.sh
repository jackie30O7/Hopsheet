#!/bin/bash
# Tools/update_cask.sh — points the Homebrew cask at the version just released.
# release.sh runs it. Usage: bash Tools/update_cask.sh VERSION Hopsheet.dmg
# Tools/update_cask.sh — 把 Homebrew 的 cask 更新成剛發佈的版本，由 release.sh 執行。
#
# The cask is in the repository homebrew-tap of the same GitHub account. It holds other apps
# too, so this works in a fresh clone and pushes one commit that changes only Casks/hopsheet.rb.
# 那個專案也放其他 App，所以每次都重新取一份、只改這一個檔案，不會推送到別人還沒公開的內容。
set -euo pipefail
VERSION="$1"
SHA=$(shasum -a 256 "$2" | cut -d' ' -f1)
cd "$(dirname "$0")/.."
ORIGIN=$(git remote get-url origin)
URL="${HOPSHEET_TAP_URL:-$(echo "$ORIGIN" | sed -E 's#/[^/]+$#/homebrew-tap.git#')}"
CASK="Casks/hopsheet.rb"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git clone -q --depth 1 "$URL" "$WORK/tap"
/usr/bin/sed -i '' -E "s/^  version \".*\"/  version \"$VERSION\"/; s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$WORK/tap/$CASK"
grep -q "version \"$VERSION\"" "$WORK/tap/$CASK" && grep -q "sha256 \"$SHA\"" "$WORK/tap/$CASK" || {
    echo "✗ Homebrew: could not update $CASK" >&2
    exit 1
}
if git -C "$WORK/tap" diff --quiet; then
    echo "Homebrew: the cask is already at $VERSION"
    exit 0
fi
# Same author as this project's commits / 和這個專案的 commit 用同一個作者
git -C "$WORK/tap" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" \
    commit -q -m "Hopsheet $VERSION" -- "$CASK"
git -C "$WORK/tap" push -q
echo "Homebrew: cask updated to $VERSION"
