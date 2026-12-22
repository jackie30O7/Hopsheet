#!/bin/bash
# Tools/preflight.sh — checks what build.sh, Tests/run.sh and release.sh need before they start.
# If something is missing it opens a window that explains it and offers to install it, waits
# until it's ready, and only then lets the script continue.
# Tools/preflight.sh — 在 build.sh、Tests/run.sh、release.sh 開始前檢查需要的工具；
# 缺少時跳出視窗說明並引導安裝，裝好後才繼續。
#
# Used with: source Tools/preflight.sh; preflight_build | preflight_release
# On CI or without a screen (HOPSHEET_NO_DIALOGS=1) it prints the instructions instead.

MIN_MACOS_MAJOR=14
MIN_SWIFT="5.9"

# ---- 視窗與訊息 ---------------------------------------------------------------

_hs_gui() {
    [ -z "${CI:-}" ] && [ -z "${HOPSHEET_NO_DIALOGS:-}" ] && [ "$(launchctl managername 2>/dev/null)" = "Aqua" ]
}

# _hs_ask "message" "Button 1" ["Button 2"] → prints the clicked button ("" if cancelled)
_hs_ask() {
    local message="$1"; shift
    if ! _hs_gui; then
        printf '\n%s\n\n' "$message" >&2
        echo ""
        return
    fi
    local buttons="" b cancel=""
    for b in "$@"; do
        buttons+="\"$b\", "
        case "$b" in Cancel*) cancel=" cancel button \"$b\"" ;; esac
    done
    buttons="${buttons%, }"
    /usr/bin/osascript - "$message" <<OSA 2>/dev/null || echo ""
on run argv
    try
        set r to display dialog (item 1 of argv) with title "Hopsheet" buttons {$buttons} default button 1$cancel with icon caution
        return button returned of r
    on error
        return ""
    end try
end run
OSA
}

_hs_fail() {
    printf '\n✗ %s\n' "$1" >&2
    exit 1
}

_hs_version_ge() {   # _hs_version_ge 5.10 5.9 → true
    [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]
}

# ---- 各項檢查 -----------------------------------------------------------------

_hs_check_macos() {
    local v major
    v=$(sw_vers -productVersion)
    major=${v%%.*}
    [ "$major" -ge "$MIN_MACOS_MAJOR" ] && return
    local answer
    answer=$(_hs_ask "Hopsheet needs macOS $MIN_MACOS_MAJOR Sonoma or later. This Mac has macOS $v.

Hopsheet 需要 macOS $MIN_MACOS_MAJOR Sonoma 以上，這台 Mac 是 macOS $v。" "Open Software Update / 打開軟體更新" "Cancel / 取消")
    case "$answer" in Open*) open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension" ;; esac
    _hs_fail "macOS $MIN_MACOS_MAJOR or later is required (this Mac: $v)."
}

_hs_has_clt() {
    local dir
    dir=$(xcode-select -p 2>/dev/null) || return 1
    [ -d "$dir" ] || return 1
    # /usr/bin/swiftc always exists; it only works once the tools are installed
    xcrun --find swiftc >/dev/null 2>&1 && xcrun --find lipo >/dev/null 2>&1 \
        && xcrun --find iconutil >/dev/null 2>&1 && xcrun --find codesign >/dev/null 2>&1
}

_hs_check_clt() {
    _hs_has_clt && return
    local answer
    answer=$(_hs_ask "Building Hopsheet needs Apple's Command Line Tools (Swift compiler and build tools, about 1 GB, free).

Click Install, then click Install again in the window macOS opens. This script waits and continues by itself when they're installed.

編譯 Hopsheet 需要 Apple 的 Command Line Tools（Swift 編譯器與編譯工具，約 1 GB，免費）。

按「安裝」，再在 macOS 跳出的視窗按「安裝」。安裝完成後，這個腳本會自己繼續。" "Install / 安裝" "Cancel / 取消")
    case "$answer" in
        Install*) ;;
        *) _hs_fail "Install the Command Line Tools with: xcode-select --install" ;;
    esac
    xcode-select --install >/dev/null 2>&1 || true
    echo "Waiting for the Command Line Tools to finish installing… / 等待 Command Line Tools 安裝完成…"
    local waited=0
    until _hs_has_clt; do
        sleep 10
        waited=$((waited + 10))
        if [ $((waited % 60)) -eq 0 ]; then echo "  still waiting ($((waited / 60)) min)… / 仍在等待（$((waited / 60)) 分鐘）…"; fi
        [ "$waited" -ge 5400 ] && _hs_fail "The Command Line Tools still aren't installed after 90 minutes. Run bash build.sh again when they are."
    done
    echo "✓ Command Line Tools installed / 已安裝"
}

_hs_check_swift() {
    local v
    v=$(xcrun swiftc --version 2>/dev/null | sed -n 's/.*Swift version \([0-9.]*\).*/\1/p' | head -1)
    [ -n "$v" ] && _hs_version_ge "$v" "$MIN_SWIFT" && return
    local answer
    answer=$(_hs_ask "Hopsheet needs Swift $MIN_SWIFT or later, but these Command Line Tools have Swift ${v:-unknown}. Update them in Software Update (look for \"Command Line Tools for Xcode\").

Hopsheet 需要 Swift $MIN_SWIFT 以上，目前的 Command Line Tools 是 Swift ${v:-未知}。請到「軟體更新」更新（項目名稱是「Command Line Tools for Xcode」）。" "Open Software Update / 打開軟體更新" "Cancel / 取消")
    case "$answer" in Open*) open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension" ;; esac
    _hs_fail "Swift $MIN_SWIFT or later is required (found: ${v:-none})."
}

_hs_check_gh() {
    if ! command -v gh >/dev/null 2>&1; then
        local answer
        if command -v brew >/dev/null 2>&1; then
            answer=$(_hs_ask "Publishing a release needs the GitHub CLI (gh). Install it with Homebrew now?

發佈新版需要 GitHub CLI（gh）。要現在用 Homebrew 安裝嗎？" "Install / 安裝" "Cancel / 取消")
            case "$answer" in
                Install*) brew install gh || _hs_fail "brew install gh failed." ;;
                *) _hs_fail "Install the GitHub CLI: brew install gh" ;;
            esac
        else
            answer=$(_hs_ask "Publishing a release needs the GitHub CLI (gh). Download and install it from cli.github.com, then run release.sh again.

發佈新版需要 GitHub CLI（gh）。請到 cli.github.com 下載安裝後，再執行一次 release.sh。" "Open cli.github.com / 打開網站" "Cancel / 取消")
            case "$answer" in Open*) open "https://cli.github.com" ;; esac
            _hs_fail "Install the GitHub CLI from https://cli.github.com"
        fi
    fi
    gh auth status >/dev/null 2>&1 && return
    local answer
    answer=$(_hs_ask "The GitHub CLI isn't signed in. Sign in now? It continues in Terminal and your browser.

GitHub CLI 還沒登入。要現在登入嗎？接下來會在終端機和瀏覽器裡進行。" "Sign In / 登入" "Cancel / 取消")
    case "$answer" in
        Sign*) gh auth login --hostname github.com --git-protocol https --web || _hs_fail "gh auth login failed." ;;
        *) _hs_fail "Sign in with: gh auth login" ;;
    esac
}

_hs_check_certificate() {
    local identity="${HOPSHEET_SIGN_IDENTITY:-Local Code Signing}"
    security find-certificate -c "$identity" >/dev/null 2>&1 && return
    _hs_ask "No code-signing certificate named \"$identity\" is in this Mac's keychain.

Releases must be signed with the same certificate as earlier releases, otherwise Hopsheet's \"Check for Updates\" refuses to install them. Run release.sh on the Mac that has that certificate.

這台 Mac 的鑰匙圈裡沒有名為「$identity」的簽名憑證。

新版必須和之前的版本用同一張憑證簽名，否則 Hopsheet 的「檢查更新」會拒絕安裝。請在有這張憑證的 Mac 上執行 release.sh。" "OK / 好" >/dev/null
    _hs_fail "Signing certificate \"$identity\" not found."
}

_hs_check_pushed() {
    command -v git >/dev/null 2>&1 || _hs_fail "git is missing."
    if [ -n "$(git status --porcelain)" ]; then
        _hs_ask "There are uncommitted changes. Commit them first, so the release matches the code on GitHub.

還有沒 commit 的修改。請先 commit，讓發佈的版本和 GitHub 上的程式碼一致。" "OK / 好" >/dev/null
        _hs_fail "Commit your changes first."
    fi
    git fetch -q origin 2>/dev/null || true
    git rev-parse -q --verify '@{u}' >/dev/null 2>&1 || _hs_fail "This branch isn't on GitHub yet: git push -u origin HEAD"
    [ "$(git rev-list --count 'HEAD..@{u}')" -eq 0 ] || _hs_fail "GitHub has newer commits. Run git pull first."
    local ahead
    ahead=$(git rev-list --count '@{u}..HEAD')
    [ "$ahead" -eq 0 ] && return
    local answer
    answer=$(_hs_ask "$ahead commit(s) aren't on GitHub yet. Push them now, so the release matches the code on GitHub?

還有 $ahead 個 commit 沒推上 GitHub。要現在推上去，讓發佈的版本和 GitHub 上的程式碼一致嗎？" "Push / 推送" "Cancel / 取消")
    case "$answer" in
        Push*) git push || _hs_fail "git push failed." ;;
        *) _hs_fail "Push your commits first: git push" ;;
    esac
}

# ---- 給各腳本用的組合 ---------------------------------------------------------

preflight_build() {
    _hs_check_macos
    _hs_check_clt
    _hs_check_swift
}

preflight_release() {
    preflight_build
    _hs_check_certificate
    _hs_check_gh
    _hs_check_pushed
}
