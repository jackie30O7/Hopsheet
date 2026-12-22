# Contributing to Hopsheet

Thanks for helping! Hopsheet is written by Claude Code and maintained by [Jackie30O7](https://github.com/jackie30O7) (see [AI_DISCLOSURE.md](AI_DISCLOSURE.md)).

*[繁體中文版在下方](#參與貢獻)*

## Reporting bugs
Use the [bug report form](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml) and paste the text from the menu-bar icon → **Diagnostics…** → **Copy** (open a Save dialog first). It contains no folder paths.

## Suggesting features
Use the [feature request form](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml). Say what you are trying to do, not only the button you want.

## Translations
Each language lives in `Resources/<code>.lproj/`. Fix a line by changing the text on the right of `=`. To add a language, copy `Resources/en.lproj` to a new folder named after the language code, translate both `.strings` files and `Help.md` (the User Guide), and add the language to `Localization.languages` in `Sources/Settings.swift` so it appears in the language menu. `build.sh` includes the folder in the app and in `docs/manual/` automatically.

## Code
1. `bash build.sh` builds `Hopsheet.app`; `bash Tests/run.sh` runs the tests. Both check their prerequisites first and offer to install anything missing.
2. Keep changes small and focused, with a short description of what you tested.
3. Don't add dependencies. Don't copy code from GPL-licensed or unlicensed projects; code from permissive licenses (MIT, BSD, Apache) needs a credit in `THIRD_PARTY_NOTICES.md`.
4. By contributing you agree your work is released under the [MIT License](LICENSE).

## Code signing
macOS ties permissions to the app's signature, so an ad-hoc build has to be granted permissions again after every rebuild. To avoid this, create a code-signing certificate named `Local Code Signing` in your login keychain (self-signed is fine). `build.sh` uses it automatically. To use another certificate, run `HOPSHEET_SIGN_IDENTITY="My Cert" bash build.sh`.

## Releases
Maintainers publish with `bash release.sh "English notes" "Traditional Chinese notes"`. The script checks the signing certificate, the GitHub CLI login and that all commits are pushed.

Please be kind; see [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

---

# 參與貢獻

感謝你的幫忙！Hopsheet 由 Claude Code 撰寫，由 [Jackie30O7](https://github.com/jackie30O7) 維護（見 [AI_DISCLOSURE.md](AI_DISCLOSURE.md)）。

## 回報問題
請使用[回報表單](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml)，並貼上選單列圖示 → **診斷資訊…** → **複製** 的內容（先打開一個存檔視窗）。裡面不含資料夾路徑。

## 建議新功能
請使用[建議表單](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml)。請描述你想做到的事，而不只是想要的按鈕。

## 翻譯
每種語言放在 `Resources/<語言代碼>.lproj/`。要修正某一行，改 `=` 右邊的文字即可。要新增語言，把 `Resources/en.lproj` 複製成以語言代碼命名的新資料夾，翻譯裡面兩個 `.strings` 檔和 `Help.md`（使用說明），再把這個語言加到 `Sources/Settings.swift` 的 `Localization.languages`，語言選單裡才會出現。`build.sh` 會自動把這個資料夾放進 App 和 `docs/manual/`。

## 程式碼
1. `bash build.sh` 會編譯出 `Hopsheet.app`，`bash Tests/run.sh` 會執行測試。兩者都會先檢查需要的工具，缺少的話會引導安裝。
2. 每次修改盡量小而集中，並簡短說明你測了什麼。
3. 不要加入相依套件。不要複製 GPL 授權或沒有授權的專案程式碼；寬鬆授權（MIT、BSD、Apache）的程式碼要在 `THIRD_PARTY_NOTICES.md` 註明出處。
4. 提交貢獻即表示你同意以 [MIT 授權](LICENSE)釋出。

## 程式碼簽名
macOS 會依 App 的簽名記住權限，因此沒有固定簽名的版本每次重新編譯後都要重新授權。要避免這個情況，請在登入鑰匙圈建立名為 `Local Code Signing` 的程式碼簽名憑證（自簽即可），`build.sh` 會自動使用。要使用其他憑證，請執行 `HOPSHEET_SIGN_IDENTITY="我的憑證" bash build.sh`。

## 發佈
維護者使用 `bash release.sh "英文說明" "繁體中文說明"` 發佈。腳本會檢查簽名憑證、GitHub CLI 登入狀態，以及所有 commit 是否都已推送。

請友善待人，見 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。
