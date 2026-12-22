<p align="center"><img src="Design/Hopsheet.png" width="128" alt="Hopsheet 圖示"></p>

# Hopsheet

[English](README.md) · **繁體中文**

> **本軟體由 [Claude Code](https://claude.com/claude-code)（Anthropic 的 AI 程式開發工具）建立並維護**：所有程式碼、圖示、翻譯與文件都由 Claude Code 撰寫，[Jackie30O7](https://github.com/jackie30O7) 負責構想、指示方向，並在自己的 Mac 上測試每一個版本。詳見 [AI_DISCLOSURE.md](AI_DISCLOSURE.md)。

**在 macOS 的開啟／儲存視窗裡，一鍵跳到任何資料夾。** Hopsheet 是免費、開源的選單列小工具：在每個「開啟」「儲存」「下載」視窗旁邊加上側邊欄，點一下 Finder 視窗、最近使用或我的最愛裡的資料夾，對話框就直接跳過去，不用再一層層找。它是 Default Folder X 切換資料夾功能的免費替代方案。*（舊名 FolderJump。）*

[網站](https://jackie30o7.github.io/Hopsheet/zh-TW/) · [下載](https://github.com/jackie30O7/Hopsheet/releases/latest) · [回報問題](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml) · [更新紀錄](CHANGELOG.md)

## 功能

- **搜尋資料夾**：輸入資料夾名稱的一部分，從 Finder 視窗、最近使用、我的最愛和 Spotlight 裡找，按 Enter 就跳過去（在快捷鍵選單按 F）。也可以替資料夾取**別名**（在搜尋視窗按 ⌘E，或到「設定 → 別名」），輸入別名就能讓它排在很前面（僅次於我的最愛）。
- **跟著對話框走的側邊欄**：出現在任何開啟／儲存／下載視窗旁邊，視窗移動時跟著移動。
  - **我的最愛**：自己釘選的資料夾（把資料夾拖到選單列圖示或設定裡的我的最愛清單就能加入；可以改名、調整順序）
  - **最近使用**：跳過去、存過檔或開過檔案的資料夾，加上 Finder 的最近使用資料夾
  - **Finder 視窗**：Finder 目前開著的所有資料夾
- **瀏覽子資料夾**：游標移到資料夾旁的 **›** 就會展開。
- **快捷鍵**（預設 ⌃⌥F）在游標位置叫出同一份清單；按 1–9 選資料夾，按住 ⌥ 改成在 Finder 打開。⌘1–⌘3 直接跳到我的最愛的前三個，⌘4–⌘6 是最近使用的前三個，⌘7–⌘9 是最前面的三個 Finder 視窗。⌘ 加數字在開啟或存檔視窗在前面時有效。其他時候請用 ⌃⌥ 加同一個數字。
- **用 Finder 標籤頁打開**：已經有 Finder 視窗時，在那個視窗裡用新的標籤頁打開資料夾（選用）。
- **每個 App 的起始資料夾**：例如讓 Safari 的下載一律從某個資料夾開始。
- **點一下 Finder 視窗**，就讓開著的對話框跳到那裡（選用）。
- **Finder 工具列按鈕**：把目前資料夾加入我的最愛、拷貝路徑，或跳到最近使用、我的最愛的資料夾。
- **支援 Firefox 和 Thunderbird** 的對話框。
- **第一次打開時的設定精靈**，逐項帶你開好權限。
- **從 GitHub Releases 更新**：選單裡的「檢查更新…」，也可以開啟自動檢查（預設關閉，每天最多一次）。
- **搬到另一台 Mac**：全部設定、我的最愛和別名可以匯出成一個檔案，再到另一台匯入。
- **支援旁白（VoiceOver）**：側邊欄的資料夾是旁白可以唸出和按下的按鈕，搜尋資料夾會唸出目前選到的結果。
- **20 種語言**，阿拉伯文、希伯來文和波斯文使用由右到左的版面。
- 選單列選單裡有**使用說明**和**版本更新紀錄**：用你的語言說明所有功能（[線上閱讀](docs/manual/zh-Hant.md)），以及每一版改了什麼。
- 純 Swift 撰寫，沒有任何相依套件。

## 適合誰

在 Mac 上常常要把檔案存到、上傳自或打開不同資料夾的人：下載、截圖、專案資料夾、報告……每個存檔視窗都要一層層點進資料夾，很煩。如果想要的資料夾已經在 Finder 裡開著，Hopsheet 點一下就能讓對話框跳過去。

## 和其他做法比較

| | Hopsheet | macOS 內建 | Default Folder X |
|---|---|---|---|
| 價格 | 免費、開源（MIT） | 內建 | 付費商業軟體 |
| 讓對話框跳到 Finder 開著的資料夾 | ✅ 點一下 | 把資料夾拖進對話框 | ✅ |
| 每個對話框旁邊都有最近使用和我的最愛 | ✅ | 只有側邊欄的喜好項目 | ✅ |
| 用名稱、別名、Spotlight 搜尋資料夾 | ✅ | ⌘⇧G 要輸入完整路徑 | ✅ |
| 每個 App 的起始資料夾 | ✅ | — | ✅ |
| 檔案預覽、標籤等其他檔案工具 | — | — | ✅ |

Hopsheet 專注在「快速到達正確的資料夾」。如果你還需要檔案預覽、標籤這些 Default Folder X 的其他功能，它會比較適合。

## 常見問題

**怎麼讓 macOS 的存檔視窗直接跳到 Finder 開著的資料夾？**
安裝 Hopsheet。存檔視窗旁邊會出現側邊欄，列出你開著的 Finder 視窗，點一下對話框就跳過去。也可以按快捷鍵，或直接點那個 Finder 視窗。

**有沒有免費的 Default Folder X 替代軟體？**
Hopsheet 是它切換資料夾功能的免費開源替代方案：在每個開啟、儲存視窗提供 Finder 視窗、最近使用、我的最愛、資料夾搜尋，以及每個 App 的起始資料夾。

**Mac 的開啟或存檔視窗怎麼快速切換資料夾？**
用 Hopsheet：點側邊欄裡的資料夾、按 ⌃⌥F 再用 1–9 選，或按 F 輸入資料夾名稱的一部分。

**哪些 App 可以用？**
使用 macOS 標準開啟／儲存視窗的 App（Safari、Chrome、郵件、預覽程式、Pages、Xcode 和大部分其他 App），以及 Firefox 和 Thunderbird。

**Apple 晶片和 Intel 的 Mac 都能用嗎？**
可以。同一個 App 在兩種 Mac 上都原生執行，需要 macOS 14 Sonoma 以上。每次修改都會在兩種 Mac 上編譯和測試。

**安全嗎？它會存取什麼？**
需要「輔助使用」（看得到對話框並填入資料夾）和「自動化 → Finder」（讀取 Finder 顯示的資料夾）。所有資料都留在你的 Mac 上，只有檢查更新時才會連到 GitHub，自動檢查預設關閉。原始碼完全公開。

**中文、日文等輸入法和其他鍵盤配置能用嗎？**
可以。快捷鍵和選單按鍵在任何輸入法和鍵盤配置下都能用，App 和使用說明也有 20 種語言。

## 系統需求

macOS 14 Sonoma 以上，Apple 晶片或 Intel 都可以。

## 安裝

### 下載

1. 從 [Releases](https://github.com/jackie30O7/Hopsheet/releases/latest) 下載 `Hopsheet.dmg`，打開後把 `Hopsheet` 拖到「應用程式」捷徑上。（`Hopsheet.zip` 是同一個 App，給 Hopsheet 內建的自動更新使用。）
2. Hopsheet 沒有經過 Apple 公證（用的是自簽憑證），所以 macOS 第一次會擋下來。先打開一次，再到 **系統設定 → 隱私權與安全性** 按「**仍要打開**」。
3. 螢幕中央會出現設定精靈，由上到下依序完成就好。

### 從原始碼編譯

```bash
git clone https://github.com/jackie30O7/Hopsheet.git
cd Hopsheet
bash build.sh
```

不需要先安裝任何東西。`build.sh` 會先檢查需要的一切（macOS 14 以上、Apple 的 Command Line Tools、Swift 5.9 以上）；缺少的話會跳出視窗說明並引導安裝，裝好後自動繼續編譯。（如果連 `git` 都還沒有，執行 `git clone` 時 macOS 就會提示安裝 Command Line Tools；也可以直接[下載原始碼 zip](https://github.com/jackie30O7/Hopsheet/archive/refs/heads/main.zip)。）

`bash Tests/run.sh` 會執行自動測試。維護者用 `bash release.sh "英文說明" "繁體中文說明"` 發佈新版，它還會檢查簽名憑證、GitHub CLI 與登入狀態，以及所有 commit 是否都已推上 GitHub。

## 權限

| # | 項目 | | 用途 |
|---|---|---|---|
| 1 | **輔助使用** | 必要 | 看得到開啟／儲存視窗，並把資料夾路徑填進去 |
| 2 | **自動化 → Finder** | 必要 | 讀取 Finder 視窗目前顯示的資料夾 |
| 3 | **Finder 工具列按鈕** | 選用 | 加入工具列按鈕；只有你按下去時，Finder 才會重新啟動一次 |
| 4 | **登入時啟動** | 選用 | 登入時自動在選單列啟動 Hopsheet |

隨時可以從選單列圖示 → **權限…** 再打開設定精靈。

如果自己編譯，macOS 會把每次編譯出來的 App 當成新的 App，除非都用同一張憑證簽名。在登入鑰匙圈放一張名為 `Local Code Signing` 的程式碼簽名憑證（自簽的就可以），`build.sh` 就會用它簽名，重新編譯後權限也會保留。要用其他名稱：`HOPSHEET_SIGN_IDENTITY="我的憑證" bash build.sh`。

## 隱私

- 設定、我的最愛和使用紀錄都只存在你的 Mac 上。
- 唯一的網路連線都和更新有關：向 `api.github.com` 詢問 Hopsheet 的最新版本（開啟自動檢查時每天最多一次，或你按「立即檢查」時）；只有你按下「安裝並重新啟動」時，才會從 `github.com` 下載新版本。不會傳送任何關於你或你檔案的資料。可以在 **設定… → 一般 → 更新** 關掉自動檢查。
- 記錄裡不會寫入資料夾路徑。

## 回報問題

1. 打開一個存檔視窗，點選單列圖示 → **診斷資訊…** → **複製**。
2. 點選單列圖示 → **回報問題…**（或直接[開一個 issue](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml)），把內容貼上。

也歡迎提出想法：[建議新功能](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml)。安全性問題請看 [SECURITY.md](SECURITY.md)。

## 解除安裝

**設定… → 進階 → 解除安裝 Hopsheet…** 會移除 Finder 工具列按鈕、登入項目和輔助檔案（勾選的話也會刪除設定），最後把 Hopsheet 丟到垃圾桶。

## 參與貢獻

請看 [CONTRIBUTING.md](CONTRIBUTING.md)。翻譯都由 AI 撰寫，特別歡迎母語人士協助修正。

## 免責聲明

- Hopsheet 依 [MIT 授權](LICENSE)以**「現狀」提供，不附帶任何形式的保證**。使用風險由你自行承擔，作者不對任何損害或資料遺失負責。
- Hopsheet 由 AI 工具撰寫，雖然經過人工測試，仍可能有沒被發現的 bug。請參閱 [AI_DISCLOSURE.md](AI_DISCLOSURE.md)。
- Hopsheet 會向最前面的 App 送出按鍵，加入工具列按鈕時也會重新啟動 Finder。請先存好工作，並等 Finder 完成拷貝。
- Hopsheet 是獨立專案，與 Apple、Anthropic、St. Clair Software 沒有任何關係，也未獲得其背書或贊助。macOS 和 Finder 是 Apple Inc. 的商標；Claude 和 Claude Code 是 Anthropic 的商標；Default Folder X 是 St. Clair Software 的產品。

## 授權

[MIT](LICENSE)。部分程式碼改寫自 MIT 授權的專案，詳見 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
