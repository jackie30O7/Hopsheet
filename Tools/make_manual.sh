#!/bin/bash
# Copies each language's in-app help (Resources/<lang>.lproj/Help.md) to docs/manual/<lang>.md
# and writes docs/manual/README.md, an index that names each guide by its own title.
# 把 App 內的使用說明複製到 docs/manual/，並產生用各語言標題列出的目錄。build.sh 每次都會執行。
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=docs/manual
mkdir -p "$OUT"
rm -f "$OUT"/*.md
# en first, zh-Hant second, then every other language folder that has a Help.md
ORDER="en zh-Hant $(ls -d Resources/*.lproj | sed 's#Resources/##; s#\.lproj##' | grep -v -x -e en -e zh-Hant | tr '\n' ' ')"
{
    echo "# Hopsheet User Guide · 使用說明"
    echo
    echo "This is the guide included in the app, available in 20 languages. To open it in the app, choose **User Guide…** from the menu bar icon."
    echo
    echo "此為 App 內建的使用說明，提供 20 種語言。若要在 App 中開啟，請從選單列圖示選 **使用說明…**。"
    echo
} > "$OUT/README.md"
for lang in $ORDER; do
    src="Resources/$lang.lproj/Help.md"
    [ -f "$src" ] || continue
    cp "$src" "$OUT/$lang.md"
    title=$(head -1 "$src" | sed 's/^# //')
    echo "- [$title]($lang.md) — \`$lang\`" >> "$OUT/README.md"
done

# 網站也放一份 llms.txt，讓 AI 從網站根目錄就讀得到
cp llms.txt docs/llms.txt

# 網站結構化資料裡的版本號跟著 build.sh 的 VERSION
VERSION=$(sed -n 's/^VERSION="\(.*\)"/\1/p' build.sh)
sed -i '' "s/\"softwareVersion\": \"[^\"]*\"/\"softwareVersion\": \"$VERSION\"/" docs/index.html docs/zh-TW/index.html
