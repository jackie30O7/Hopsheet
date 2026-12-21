# FolderJump

[English](README.md) · **繁體中文**

免費、開源的 macOS 選單列小工具。它會在每個「開啟」、「儲存」、「下載」視窗旁邊加一條側邊欄，點一下資料夾，對話框就直接跳過去，不用再一層一層找。

很多人買 [Default Folder X](https://www.stclairsoft.com/DefaultFolderX/) 主要就是為了這個功能。FolderJump 是獨立專案，與 St. Clair Software 沒有任何關係。

<!-- 在這裡放截圖：把圖片拖進 GitHub 編輯器，再把連結貼到下面 -->
<!-- ![FolderJump 側邊欄](screenshot.png) -->

## 功能

- **跟著對話框走的側邊欄**：開啟、儲存、下載視窗出現時自動出現，視窗移動時跟著移動；右邊放不下就貼在左邊。
- **三個區塊，點一下就跳**
  - **Finder 視窗**：Finder 目前開著的所有資料夾
  - **最近使用**：你跳過的資料夾，加上 Finder 的「最近使用的檔案夾」
  - **我的最愛**：自己釘選的資料夾
- **在任何資料夾按右鍵**：加入或移除我的最愛、在 Finder 中打開。
- **快捷鍵**（預設 ⌃⌥F）：在滑鼠位置跳出同樣的清單。
- **跳到 Finder 視窗的快捷鍵**（預設關閉，到 **設定… → 一般** 設定）：不必打開選單，讓前面的存檔／開啟視窗直接跳到最前面的 Finder 視窗。
- **設定視窗**：從選單列圖示 → **設定…**（⌘,）打開，或再打開一次 App 也會出現：
  - **一般**：語言、登入時啟動、快捷鍵（按一下按鈕，再按下任何含 ⌃、⌥ 或 ⌘ 的組合，或單獨一個 F 鍵；按 Delete 關閉）
  - **側邊欄**：開關、位置（自動／右邊／左邊）、寬度、要顯示哪些區塊、最近使用顯示幾個、是否包含 Finder 的最近資料夾
  - **我的最愛**：新增、移除常用資料夾
  - **進階**：跳轉速度（偶爾跳不過去時選「慢」）、跳轉後還原剪貼簿、清除紀錄、重設設定
- **20 種語言**，可在設定中自己選（也可以跟隨系統）。阿拉伯文、希伯來文、波斯文會使用由右到左的版面：
  English · 繁體中文 · 简体中文 · 日本語 · 한국어 · ไทย · Filipino · Tiếng Việt · Bahasa Indonesia · Deutsch · Français · Italiano · Español · Português · Русский · हिन्दी · العربية · עברית · فارسی · Türkçe
- 原生小程式：純 Swift、沒有任何外部套件、不會連網。

## 系統需求

- macOS 14 Sonoma 以上
- Apple Silicon 或 Intel Mac

## 安裝

### 方法 A：直接下載

1. 到 [Releases](../../releases) 頁面下載 `FolderJump.zip`，解壓縮。
2. 把 `FolderJump.app` 移到「應用程式」資料夾，打開它。
3. 因為這個 App 沒有經過 Apple 公證，第一次打開會被擋下。請到 **系統設定 → 隱私權與安全性**，往下捲，按 **強制打開**。
   或在終端機執行：
   ```
   xattr -dr com.apple.quarantine /Applications/FolderJump.app
   ```

### 方法 B：自己編譯

需要先安裝 Xcode 指令列工具（`xcode-select --install`）。

```
git clone https://github.com/<你的帳號>/FolderJump.git
cd FolderJump
bash build.sh
```

完成後把 `FolderJump.app` 移到「應用程式」並打開。

## 權限

FolderJump 需要兩個權限，缺一不可：

| 權限 | 位置 | 用途 |
|---|---|---|
| **輔助使用** | 系統設定 → 隱私權與安全性 → 輔助使用 | 幫你在對話框裡輸入資料夾路徑 |
| **自動化 → Finder** | 第一次開啟時會詢問，按「允許」 | 讀取 Finder 開著哪些資料夾（新版 macOS 的輔助使用 API 讀不到） |

**更新或重新編譯 App 之後**，要到「輔助使用」用「−」把 FolderJump 刪掉再重新加入，不然舊的權限會失效。

**自己編譯、不想每次都重開權限？** 在登入鑰匙圈放一張名為 `Local Code Signing` 的程式碼簽名憑證（自簽的就可以，不需要設成信任）。有這張憑證時，`build.sh` 會用它簽名，每次編譯出來的 App 身分都一樣，權限就會保留。想用別的名稱：`FOLDERJUMP_SIGN_IDENTITY="我的憑證" bash build.sh`。

想開機自動啟動，打開 **設定… → 一般 → 登入時啟動**。

## 運作原理

- 透過輔助使用 API 接收最前面 App 的視窗事件，對話框一打開側邊欄就會出現；另外每 0.5 秒做一次輕量的保險檢查，側邊欄顯示時改成每 0.2 秒，好跟著對話框移動。檢查的是最前面的視窗是不是檔案對話框。新版 macOS 的對話框跑在系統程序 `openAndSavePanelService` 裡；舊版系統則改用輔助使用 API 判斷。
- Finder 的資料夾清單是用一小段 AppleScript 讀取的。FolderJump 會先試輔助使用 API，但新版 Finder 的視窗不會在那裡提供資料夾位置。這段 AppleScript 在背景執行，Finder 反應慢時側邊欄也不會卡住。
- 跳轉時，它會按 ⇧⌘G（前往資料夾），等那個欄位拿到焦點，用輔助使用 API 直接填入路徑、確認無誤後才按 Enter，完全不動剪貼簿。按鍵會跟著你的鍵盤配置（Dvorak、AZERTY 等）。少數輔助使用 API 看不到對話框的 App，會改用貼上路徑的方式，之後自動還原剪貼簿（可在設定中關閉）。
- 快捷鍵跳出的選單裡，可以直接按 1–9 選前九個資料夾。按住 ⌥ 會改成在 Finder 中打開（⌥1–⌥9 也可以）。
- **最近使用**也會記住你手動選的資料夾：存檔或開檔後，如果那個 App 前面的視窗換成了別的檔案（文字編輯、Pages、預覽程式這類文件型 App 都會），就把那個檔案所在的資料夾加進來。暫存、快取資料夾不算。可以在 **設定… → 進階** 關掉。
- 在側邊欄的資料夾上按右鍵，可以拷貝路徑，或把它從「最近使用」中移除。移除的資料夾，下次再跳過去就會重新出現；也可以用 **設定… → 進階 → 讓移除的最近使用資料夾重新出現** 一次全部恢復。
- 前面沒有存檔／開啟視窗時選了資料夾，會改成在 Finder 打開它，不會把按鍵送進你正在編輯的文件。
- 我的最愛的資料夾改名或搬走時會自動跟著更新（限本機磁碟）。可以在 **設定… → 我的最愛** 用 ▲▼ 按鈕調整順序。
- 可以幫我的最愛取一個比較短的名字：設定裡的 ✏️ 按鈕，或側邊欄右鍵選單的 **重新命名…**。只會改 FolderJump 裡顯示的名稱，不會改真正的資料夾。
- **匯出我的最愛…**／**匯入我的最愛…** 可以把我的最愛（連同自訂名稱）用一個 JSON 檔搬到另一台 Mac。家目錄裡的資料夾會自動換成那台 Mac 的家目錄；那台 Mac 上沒有的資料夾會略過，並告訴你有幾個。
- Firefox、Thunderbird 的對話框輔助使用 API 看不到，FolderJump 會比對視窗伺服器和輔助使用 API 列出的視窗來認出它，跳轉時改用貼上路徑的方式。
- 想在某個 App 隱藏側邊欄：在那個 App 位於最前面時打開選單列選單，選 **在「App」中隱藏側邊欄**；再選一次就會恢復顯示。**設定… → 側邊欄** 會列出這些 App，也可以在那裡移除。
- **點一下 Finder 視窗，就讓對話框跳到那裡**（設定… → 進階，預設關閉）：對話框開著時點後面的 Finder 視窗，對話框就會跳到那個資料夾。判斷方式是 Finder 被叫到前面時，滑鼠剛好在那個 Finder 視窗上，所以用 ⌘Tab 切到 Finder、而滑鼠又剛好停在 Finder 視窗上時，也會被當成點擊。

程式結構：`Sources/main.swift`（App 主體、選單列、快捷鍵選單）、`Sources/Sidebar.swift`（側邊欄）、`Sources/DialogFinder.swift`（找出存檔／開啟視窗）、`Sources/Folders.swift`（Finder 視窗、最近使用）、`Sources/FinderScript.swift`（背景執行 AppleScript）、`Sources/Jumper.swift`（跳轉、鍵盤）、`Sources/Watcher.swift`（視窗事件）、`Sources/Shortcut.swift`（可錄製的快捷鍵）、`Sources/Settings.swift`（設定值、我的最愛、語言、登入項目）、`Sources/SettingsWindow.swift`（設定視窗）、`Sources/Log.swift`、`Resources/<語言>.lproj`（翻譯）。

自動測試：`bash Tests/run.sh` 會檢查我的最愛（名稱、改名、匯出／匯入）、快捷鍵的儲存和文字切段。它使用獨立的設定，不會動到你正在用的 FolderJump 設定。

## 疑難排解

打開一個存檔視窗，點選單列圖示 → **診斷資訊…** → **複製**。回報問題時請附上這段文字。

## 限制

- Finder 視窗有多個分頁時，只會列出目前顯示的那個分頁。

## 參與貢獻

歡迎開 Issue 或 Pull Request。翻譯是在 AI 協助下完成的，特別歡迎母語使用者幫忙修正。

想新增語言：把 `Resources/en.lproj` 複製成以語言代碼命名的新資料夾（例如烏克蘭文是 `Resources/uk.lproj`），翻譯兩個 `.strings` 檔裡每一行等號右邊的文字即可，`build.sh` 會自動把新語言包進去。

## 授權

[MIT](LICENSE)。部分程式碼改寫自 MIT 授權的專案，詳見 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
