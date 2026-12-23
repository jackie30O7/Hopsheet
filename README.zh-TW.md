# Hopsheet

<img src="Design/Hopsheet.png" width="96" align="right" alt="Hopsheet 圖示">

[English](README.md) | **繁體中文**

Hopsheet 是 macOS 選單列工具，為「開啟」和「儲存」對話框加上資料夾切換功能。它會在對話框旁邊顯示側邊欄，列出我的最愛、最近使用的資料夾和 Finder 視窗，點選後對話框會切換到該資料夾。

[下載](https://github.com/jackie30O7/Hopsheet/releases/latest) | [使用說明](docs/manual/zh-Hant.md) | [更新紀錄](CHANGELOG.md#更新紀錄) | [Issues](https://github.com/jackie30O7/Hopsheet/issues)

> 本專案使用 [Claude Code](https://claude.com/claude-code) 開發與維護，詳見 [AI_DISCLOSURE.md](AI_DISCLOSURE.md)。

## 功能

- 在開啟、儲存、下載對話框旁顯示側邊欄，可瀏覽子資料夾
- 以名稱、路徑、縮寫或自訂別名搜尋資料夾（使用 Spotlight）
- 全域快捷鍵：資料夾選單、資料夾搜尋、個別資料夾
- 為每個 App 指定起始資料夾
- Finder 工具列按鈕；可選擇以 Finder 標籤頁打開資料夾
- 匯入與匯出全部設定
- 支援旁白（VoiceOver）
- 支援 20 種語言，包含由右到左的版面

適用於使用 macOS 標準對話框的 App，以及 Firefox 和 Thunderbird。

## 系統需求

- macOS 14 以上
- Apple 晶片或 Intel

## 安裝

使用 [Homebrew](https://brew.sh/zh-tw/)：

```bash
brew install --cask jackie30O7/tap/hopsheet
```

或手動安裝：從[最新版本](https://github.com/jackie30O7/Hopsheet/releases/latest)下載 `Hopsheet.dmg`，將 Hopsheet 拖到「應用程式」。

接著：

1. 打開 Hopsheet。本 App 使用自簽憑證，未經 Apple 公證，因此 macOS 會阻擋第一次啟動。請到 **系統設定 → 隱私權與安全性**，按 **強制打開**。
2. 依照設定視窗的說明授予權限。

### 權限

| 權限 | 必要 | 用途 |
|---|---|---|
| 輔助使用 | 是 | 偵測開啟和儲存對話框，並填入資料夾路徑 |
| 自動化（Finder） | 是 | 讀取 Finder 視窗顯示的資料夾 |

設定視窗另有兩個選用項目：Finder 工具列按鈕（加入時 Finder 會重新啟動一次）和登入時啟動。要再次打開設定視窗，請從選單列圖示選 **權限…**。

## 使用方式

| 快捷鍵 | 動作 |
|---|---|
| `⌃⌥F` | 在游標位置顯示資料夾選單。按 `1`–`9` 選擇資料夾，按 `F` 搜尋。 |
| `⌘1`–`⌘9`、`⌘0` | 對話框開啟時，切換到前十個資料夾之一 |
| `⌃⌥1`–`⌃⌥9`、`⌃⌥0` | 同上，可在任何 App 使用。沒有對話框時，會在 Finder 打開該資料夾。 |

資料夾依顯示順序編號：我的最愛、最近使用、Finder 視窗。`⌃⌥F` 可在設定中更改，也可以另外指定「資料夾搜尋」和「最前面的 Finder 視窗」的快捷鍵。

完整功能請見[使用說明](docs/manual/zh-Hant.md)，也可以從選單列圖示打開。

## 從原始碼編譯

```bash
git clone https://github.com/jackie30O7/Hopsheet.git
cd Hopsheet
bash build.sh        # 編譯 Hopsheet.app
bash Tests/run.sh    # 執行測試
```

需要 Xcode Command Line Tools 和 Swift 5.9 以上，沒有第三方相依套件。程式碼簽名請見 [CONTRIBUTING.md](CONTRIBUTING.md#參與貢獻)。

## 隱私

設定、我的最愛和使用紀錄都儲存在本機。Hopsheet 只有在檢查和下載更新時會連線到 GitHub，自動檢查更新預設為關閉。

## 回報問題

請建立 [issue](https://github.com/jackie30O7/Hopsheet/issues/new/choose)，並附上對話框開啟時從選單列圖示 **診斷資訊…** 取得的內容。安全性問題請依照 [SECURITY.md](SECURITY.md#安全性政策) 的方式回報。

## 解除安裝

使用 **設定 → 進階 → 解除安裝 Hopsheet…**，會移除 App、Finder 工具列按鈕和登入項目，並可選擇一併刪除設定。如果是用 Homebrew 安裝的，之後再執行 `brew uninstall --cask hopsheet`。

## 參與貢獻

請見 [CONTRIBUTING.md](CONTRIBUTING.md#參與貢獻)，歡迎協助修正翻譯，也徵求[在其他設備和 App 上協助測試](Tests/UNTESTED.md#還沒測試的功能)。

## 授權

以 [MIT 授權](LICENSE)釋出，不附帶任何形式的保證。第三方程式碼的出處列於 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

Hopsheet 與 Apple Inc.、Anthropic 沒有關係。macOS 和 Finder 是 Apple Inc. 的商標。
