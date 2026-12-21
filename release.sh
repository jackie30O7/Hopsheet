#!/bin/bash
# 發佈新版到 GitHub Releases：bash release.sh "這一版改了什麼"
# Publishes a GitHub release that Hopsheet's "Check for Updates…" will find.
# Build it on the Mac that holds the "Local Code Signing" certificate, so the
# in-app updater accepts it (it only installs builds signed like the running copy).
set -euo pipefail
cd "$(dirname "$0")"
VERSION=$(sed -n 's/^VERSION="\(.*\)"/\1/p' build.sh)
NOTES="${1:-Hopsheet $VERSION}"
bash build.sh --release
gh release create "v$VERSION" Hopsheet.zip --title "Hopsheet $VERSION" --notes "$NOTES"
echo "Released v$VERSION"
