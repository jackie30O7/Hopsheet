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
gh release create "v$VERSION" Hopsheet.dmg Hopsheet.zip --title "Hopsheet $VERSION" --notes "$NOTES"
echo "Released v$VERSION"
