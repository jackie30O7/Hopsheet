#!/bin/bash
# Copies each language's in-app help (Resources/<lang>.lproj/Help.md) to docs/manual/<lang>.md
# and writes docs/manual/README.md, an index that names each guide by its own title.
# 把 App 內的使用說明複製到 docs/manual/，並產生用各語言標題列出的目錄。build.sh 每次都會執行。
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=docs/manual
mkdir -p "$OUT"
rm -f "$OUT"/*.md
ORDER="en zh-Hant zh-Hans ja ko th fil vi id de fr it es pt ru hi ar he fa tr"
{
    echo "# Hopsheet User Guide · 使用說明"
    echo
    echo "The same guide that opens from the menu bar menu (User Guide…), in every language Hopsheet supports."
    echo
    echo "和選單列選單裡「使用說明…」相同的內容，提供 Hopsheet 支援的所有語言。"
    echo
} > "$OUT/README.md"
for lang in $ORDER; do
    src="Resources/$lang.lproj/Help.md"
    [ -f "$src" ] || continue
    cp "$src" "$OUT/$lang.md"
    title=$(head -1 "$src" | sed 's/^# //')
    echo "- [$title]($lang.md) — \`$lang\`" >> "$OUT/README.md"
done
