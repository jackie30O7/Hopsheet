# Contributing

[繁體中文](#參與貢獻)

## Issues

- **Bugs:** use the [bug report form](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml). Open a Save dialog, choose **Diagnostics…** from the menu bar icon, click **Copy**, and paste the result. It contains no folder paths.
- **Features:** use the [feature request form](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml).
- **Security issues:** follow the [security policy](SECURITY.md). Do not open a public issue.

## Pull requests

1. Build with `bash build.sh` and run `bash Tests/run.sh`. Both check their prerequisites first and offer to install anything missing. [Tests/UNTESTED.md](Tests/UNTESTED.md) lists what still needs testing by hand.
2. Keep each pull request to one change, and describe how it was tested.
3. Do not add third-party dependencies.
4. Do not copy code from GPL-licensed or unlicensed projects. Code under a permissive license must be credited in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Contributions are licensed under the [MIT License](LICENSE). Participants are expected to follow the [code of conduct](CODE_OF_CONDUCT.md).

## Translations

Translations are in `Resources/<code>.lproj/`. To correct a string, edit the text to the right of `=`.

To add a language:

1. Copy `Resources/en.lproj` to a folder named after the language code.
2. Translate both `.strings` files and `Help.md` (the User Guide).
3. Add the language to `Localization.languages` in `Sources/Settings.swift`.

`build.sh` adds the folder to the app and regenerates `docs/manual/`. Do not edit the files in `docs/manual/` directly.

## Code signing

macOS ties permissions to the code signature. An ad-hoc build must be granted permissions again after every rebuild. To avoid this, create a code signing certificate named `Local Code Signing` in the login keychain. A self-signed certificate is sufficient, and `build.sh` uses it automatically. To use another certificate:

```bash
HOPSHEET_SIGN_IDENTITY="My Cert" bash build.sh
```

## Releases

Maintainers publish with `bash release.sh "English notes" "Traditional Chinese notes"`. The script checks the signing certificate, the GitHub CLI login and that all commits are pushed. Afterwards it updates the Homebrew cask in the `homebrew-tap` repository.

---

# 參與貢獻

## 回報問題

- **錯誤**：使用[錯誤回報表單](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml)。請先打開儲存對話框，從選單列圖示選 **診斷資訊…**，按 **複製** 後貼上。內容不含資料夾路徑。
- **功能**：使用[功能建議表單](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml)。
- **安全性問題**：請依照[安全性政策](SECURITY.md#安全性政策)回報，不要建立公開的 issue。

## Pull request

1. 以 `bash build.sh` 編譯，並執行 `bash Tests/run.sh`。兩者都會先檢查必要工具，缺少時會引導安裝。還需要手動測試的項目列在 [Tests/UNTESTED.md](Tests/UNTESTED.md)。
2. 每個 pull request 只包含一項修改，並說明測試方式。
3. 不加入第三方相依套件。
4. 不複製 GPL 授權或未授權專案的程式碼。採用寬鬆授權的程式碼時，須在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 註明出處。

貢獻內容採用 [MIT 授權](LICENSE)。參與者須遵守[行為準則](CODE_OF_CONDUCT.md#行為準則)。

## 翻譯

譯文位於 `Resources/<語言代碼>.lproj/`。若要修正字串，請修改 `=` 右側的文字。

新增語言：

1. 將 `Resources/en.lproj` 複製為以語言代碼命名的資料夾。
2. 翻譯兩個 `.strings` 檔與 `Help.md`（使用說明）。
3. 在 `Sources/Settings.swift` 的 `Localization.languages` 加入該語言。

`build.sh` 會將資料夾加入 App，並重新產生 `docs/manual/`。請勿直接修改 `docs/manual/` 中的檔案。

## 程式碼簽名

macOS 的權限與程式碼簽名綁定，使用臨時簽名時，每次重新編譯後都必須重新授權。若要避免此情況，請在登入鑰匙圈建立名為 `Local Code Signing` 的程式碼簽名憑證，自簽憑證即可，`build.sh` 會自動使用。若要使用其他憑證：

```bash
HOPSHEET_SIGN_IDENTITY="My Cert" bash build.sh
```

## 發布

維護者使用 `bash release.sh "英文說明" "繁體中文說明"` 發布。腳本會檢查簽名憑證、GitHub CLI 登入狀態，以及所有 commit 是否已推送。發布後會更新 `homebrew-tap` 專案裡的 Homebrew cask。
