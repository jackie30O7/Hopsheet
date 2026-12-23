#!/bin/bash
# Publishes a new GitHub release: bash release.sh "English notes" "繁體中文說明"
# 發佈新版到 GitHub Releases：bash release.sh "英文說明" "繁體中文說明"
# Publishes a GitHub release that Hopsheet's "Check for Updates…" will find.
# Build it on the Mac that holds the "Local Code Signing" certificate, so the
# in-app updater accepts it (it only installs builds signed like the running copy).
set -euo pipefail
cd "$(dirname "$0")"
# Also checks the signing certificate, the GitHub CLI and its sign-in, and that everything is pushed
source Tools/preflight.sh
preflight_release
VERSION=$(sed -n 's/^VERSION="\(.*\)"/\1/p' build.sh)
EN="${1:-Hopsheet $VERSION}"
ZH="${2:-}"
NOTES="$EN"
[ -n "$ZH" ] && NOTES="$EN"$'\n\n---\n\n'"$ZH"
bash build.sh --release
# --target: the tag must point at the commit that was just built / 標籤要指向剛編譯的這個 commit
gh release create "v$VERSION" --target "$(git rev-parse HEAD)" Hopsheet.dmg Hopsheet.zip --title "Hopsheet $VERSION" --notes "$NOTES"
echo "Released v$VERSION"
# The release is out by now, so a problem here must not look like a failed release
# 這時已經發佈完成，Homebrew 更新失敗只提醒，不算發佈失敗
bash Tools/update_cask.sh "$VERSION" Hopsheet.dmg || echo "✗ The Homebrew cask was not updated; run: bash Tools/update_cask.sh $VERSION Hopsheet.dmg" >&2
