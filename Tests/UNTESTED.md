# Untested features

Features that have not been tried under real conditions yet. The code has been reviewed, and parts are covered by automated or simulated tests, as noted. Results are updated here as they come in.

**Help wanted:** these items need hardware, apps or setups the maintainer does not have. If you can try one, please submit a [test report](https://github.com/jackie30O7/Hopsheet/issues/new?template=test_report.yml), whether it worked or not. One item is enough, and no programming is needed.

Last updated for version 4.23.1. *[繁體中文版在下方](#還沒測試的功能)*

## Needs another Mac or other hardware

| Feature | How to test | Expected result | Covered so far |
|---|---|---|---|
| Finder toolbar button in a downloaded copy | Download the DMG from GitHub on another Mac, add the button in the setup window, then click it | The Hopsheet menu opens; macOS does not block it | Quarantine removal is tested with a marked file |
| Moving settings to another Mac | Export all settings, import them on the other Mac | Same shortcuts, Favorites and options; folders in the home folder point to the new user | Export and import on one Mac |
| Multiple displays | Move a Save dialog between displays, and across the edge of two | The sidebar appears next to the dialog, on the display showing most of it | Calculation only |
| Small display | Use 1280×800 or a "Larger Text" setting, open Settings and Permissions | Both fit the screen and scroll to the last row | Simulated heights of 560–700 points |
| Disconnected network drive | Add a folder on a file server to Favorites, disconnect the server, open a Save dialog and point at it | Hopsheet stays responsive | Simulated slow reads |
| Sleeping external drive | Point at, then open, a folder on a drive that has spun down | Hopsheet stays responsive; the folder opens once the drive is awake | Simulated slow reads |
| Folder in iCloud Drive that has not been downloaded | Point at the folder in the sidebar while offline | Hopsheet stays responsive | Simulated slow reads |
| Everyday use on Intel, and on macOS 14 to 26 | Use the sidebar, menu and search | Same as on Apple silicon and macOS 27 | CI builds and runs the automated tests on both processor types |

## Changes something on the Mac in use

| Feature | How to test | Expected result | Covered so far |
|---|---|---|---|
| Uninstalling with the toolbar button installed | Export the settings first, then choose Uninstall Hopsheet… | The button disappears, Finder reopens, Hopsheet is in the Trash | Everything except the Finder step, in an isolated copy |
| Restarting Finder during a file copy | Start a long copy, then add the toolbar button | Finder is not forced to quit and the copy finishes | Code review only |
| Updating from GitHub with the current updater | With an older version installed, choose Check for Updates… | It downloads, replaces itself and reopens | Everything after the download, in an isolated copy |

## Needs a particular app or keyboard

| Feature | How to test | Expected result | Covered so far |
|---|---|---|---|
| Clicking two folders quickly in Firefox | Open a Save dialog in Firefox and click two folders in a row | It goes to the first one, then the second; the clipboard is unchanged | Simulated key presses |
| French, Belgian and Czech keyboards | Switch the keyboard layout and use ⌘1 to ⌘0 | The hints show digits and the keys work | Key lookup only |
| Right-to-left languages | Switch to Arabic, Hebrew or Persian and relaunch | Windows and the sidebar are mirrored correctly | Every window checked in Arabic from rendered images; menus and everyday use not checked |

## Known limitations

- macOS's own Go to Folder field does not accept folder names that begin with `~` or contain a tab or line break. Hopsheet cannot jump to those folders. The next jump works normally.
- If another app's floating panel (such as a launcher) holds the keyboard focus, the jump does not happen. Click the dialog and try again.

---

# 還沒測試的功能

這裡列出還沒有在真實情況下試過的功能。程式都檢查過，部分也有自動測試或模擬測試，寫在「目前測到哪裡」。收到結果後會更新這份清單。

**徵求協助測試：** 這些項目需要維護者沒有的設備、App 或環境。如果你能測其中一項，不論成功或失敗，都歡迎填寫[測試回報](https://github.com/jackie30O7/Hopsheet/issues/new?template=test_report.yml)。只測一項也可以，不需要會寫程式。

對應版本：4.23.1

## 需要另一台 Mac 或其他設備

| 功能 | 怎麼測 | 應該的結果 | 目前測到哪裡 |
|---|---|---|---|
| 下載版的 Finder 工具列按鈕 | 在另一台 Mac 從 GitHub 下載 DMG，在權限視窗加入按鈕，再點它 | 跳出 Hopsheet 選單，沒有被 macOS 擋下 | 用帶標記的檔案測過移除「來自網路」標記 |
| 把設定搬到另一台 Mac | 匯出全部設定，在另一台匯入 | 快捷鍵、我的最愛和選項都一樣；個人資料夾裡的路徑會換成新的使用者 | 在同一台 Mac 匯出、匯入 |
| 多螢幕 | 把存檔視窗移到不同螢幕，也試試跨在兩個螢幕中間 | 側邊欄在存檔視窗旁邊，並出現在佔最多的那個螢幕 | 只測過位置計算 |
| 小螢幕 | 用 1280×800 或「放大文字」，打開設定和權限視窗 | 視窗放得下，可以捲到最後一列 | 模擬 560–700 點的高度 |
| 斷線的網路磁碟 | 把檔案伺服器上的資料夾加入我的最愛，中斷連線，打開存檔視窗並把游標移到它上面 | Hopsheet 不會卡住 | 模擬讀取很慢的情況 |
| 睡著的外接硬碟 | 游標移到已停轉硬碟上的資料夾，再打開它 | Hopsheet 不會卡住，硬碟醒來後會打開 | 模擬讀取很慢的情況 |
| iCloud Drive 上還沒下載的資料夾 | 離線時把游標移到側邊欄裡的那個資料夾 | Hopsheet 不會卡住 | 模擬讀取很慢的情況 |
| 在 Intel 和 macOS 14 到 26 上日常使用 | 使用側邊欄、選單和搜尋 | 和 Apple 晶片、macOS 27 上一樣 | CI 在兩種處理器上編譯並跑自動測試 |

## 會動到正在使用的 Mac

| 功能 | 怎麼測 | 應該的結果 | 目前測到哪裡 |
|---|---|---|---|
| 已加入工具列按鈕時解除安裝 | 先匯出設定，再選「解除安裝 Hopsheet…」 | 按鈕消失、Finder 重新打開、Hopsheet 在垃圾桶裡 | 在隔離的複本測過，但略過 Finder 那一步 |
| 拷貝檔案時重新啟動 Finder | 開始一個很久的拷貝，再加入工具列按鈕 | Finder 不會被強制結束，拷貝會完成 | 只檢查過程式 |
| 用目前的更新程式從 GitHub 更新 | 安裝舊版後選「檢查更新…」 | 下載、替換並重新打開 | 在隔離的複本測過下載之後的步驟 |

## 需要特定的 App 或鍵盤

| 功能 | 怎麼測 | 應該的結果 | 目前測到哪裡 |
|---|---|---|---|
| 在 Firefox 快速連點兩個資料夾 | 在 Firefox 打開存檔視窗，連續點兩個資料夾 | 先跳到第一個，再跳到第二個；剪貼簿內容不變 | 模擬按鍵 |
| 法文、比利時文、捷克文鍵盤 | 切換鍵盤配置，使用 ⌘1 到 ⌘0 | 提示顯示數字，按鍵有效 | 只測過按鍵對應 |
| 由右到左的語言 | 切換成阿拉伯文、希伯來文或波斯文並重新啟動 | 視窗和側邊欄左右相反，排版正確 | 用產生的畫面看過阿拉伯文的每個視窗；選單和平常使用還沒看過 |

## 已知限制

- macOS 內建的「前往資料夾」不接受以 `~` 開頭，或含有 Tab、換行的資料夾名稱，所以 Hopsheet 沒辦法跳到這些資料夾。下一次跳轉會正常。
- 其他 App 的浮動面板（例如快速啟動工具）正在接收鍵盤輸入時，不會跳轉。點一下對話框再試一次即可。
