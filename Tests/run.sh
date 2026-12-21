#!/bin/bash
# 執行自動測試：bash Tests/run.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source Tools/preflight.sh
preflight_build
OUT="$(mktemp -d)"
NAME="hopsheet-tests"
trap 'rm -rf "$OUT"; defaults delete "$NAME" >/dev/null 2>&1 || true' EXIT
SOURCES=$(ls Sources/*.swift | grep -v '/main.swift$')
# shellcheck disable=SC2086
swiftc -target "$(uname -m)-apple-macos14" $SOURCES Tests/main.swift -o "$OUT/$NAME"
mkdir -p "$OUT/work"
# /var 是 /private/var 的捷徑，用真正的路徑才比得出改名後的位置
"$OUT/$NAME" "$(cd "$OUT/work" && pwd -P)"
