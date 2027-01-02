# Changelog

All notable changes to Hopsheet. Versions follow [Semantic Versioning](https://semver.org/). Hopsheet was called FolderJump before 4.0.0.

*[繁體中文版在下方](#更新紀錄)*

## 4.23.6

- Fixed: closing a dialog right after choosing another folder could open that folder in Finder. The jump is now cancelled.
- Faster: the menus and Search Folders open sooner when several Finder windows are open.

## 4.23.5

- Fixed: in Search Folders, a folder chosen with the arrow keys was deselected when the Spotlight results arrived, so Enter could go to a different folder.
- Search Folders: inside a folder, closer matches are now listed first, as in the main search.
- A failed update no longer leaves temporary files behind.

## 4.23.4

- Fixed: when the frontmost Finder window shows no folder (Recents, AirDrop, search results), the "Jump to Finder window" shortcut and the Finder toolbar button used the folder of the window behind it.
- Fixed: the menu reported "Can't read Finder" when such windows were the only ones open.
- Fixed: a disconnected network drive could briefly freeze Hopsheet while it read Finder windows or learned a saved folder.

## 4.23.3

- Fixed: on a Mac that has been on for a long time, an Open/Save dialog could go unnoticed, or an ordinary window could be taken for one.
- Fixed: with Settings open, renaming a favorite or creating a folder from the sidebar also brought the Settings window to the front.

## 4.23.2

- Fixed: closing a dialog right after a jump could leave the sidebar on screen for up to a second.
- Search Folders reads the settings once per update instead of several times per row.

## 4.23.1

- Fixed: the sidebar no longer disappears for a moment during each jump.
- Fixed: if the dialog misses a keystroke during a jump, Hopsheet notices and presses it again instead of leaving the Go to Folder field open.
- Fixed: using the menu, search or a shortcut right after a jump no longer opens the folder in Finder instead of sending the dialog there.
- Choosing another folder while a jump is still running now goes there next instead of being ignored.

## 4.23.0

- Added: click a section's title in the sidebar to collapse or expand it. The ⌘ numbers skip collapsed sections.
- Added: in Search Folders, ⌘N creates a folder inside the selected one and goes there.

## 4.22.0

- Added: Recent can list the folders used in the current app first. Turn it on in Settings → Sidebar.
- Added: favorites that can't be found, for example on a disconnected drive, are dimmed in the sidebar and marked in the menus. Choosing one no longer sends keystrokes to the dialog.

## 4.21.0

- Added: drag a folder from the dialog's own list, or from Finder, onto the sidebar to add it to Favorites at that spot.
- Added: in Search Folders, ⌘D adds the selected folder to Favorites or removes it. The right-click menu now shows the keys for its commands.

## 4.20.0

- Added: drag favorites up or down in the sidebar to reorder them. The ⌘ numbers follow the new order. With VoiceOver, use the Move Up and Move Down actions.
- Added: right-click a folder in the sidebar and choose New Folder Inside… to create a folder there and jump to it.

## 4.19.20

- Fixed: next to a wide dialog, or one near the edge of the screen, the sidebar could cover the Save button. It now switches sides when only the other side has room, and leaves the row of buttons free when neither side does.

## 4.19.19

- Fixed: after renaming or moving a favorite folder that is also an app's start folder, that app's dialogs no longer jumped to it.

## 4.19.18

- Fixed: a very long folder name or path made the menus as wide as the screen. Long names are now shortened in the middle; point at one to see the full path.

## 4.19.17

- Fixed: in Search Folders, long or numerous aliases covered the folder name, its source and the ⌘ number. Only the aliases are shortened now.
- Fixed: in Arabic, Hebrew and Persian, shortcuts and the key hints in Search Folders and the User Guide appeared in the wrong order.

## 4.19.16

- Clicking a Finder window to jump there now checks whether the dialog is really still open, instead of guessing from timing.

## 4.19.15

- Fixed: with dialogs open in two apps, switching between them no longer jumps back to the start folder and loses the folder you had chosen.
- Fixed: turning the Accessibility permission off and on again restores instant dialog detection without restarting Hopsheet.

## 4.19.14

- Fixed: the update window shows the release notes in one language only, without cutting them off mid-sentence.

## 4.19.13

- Fixed: when the app in front stopped responding, Hopsheet's menu and shortcuts could freeze for seconds at a time.

## 4.19.12

- Fixed: opening a second copy of Hopsheet, for example from the disk image, no longer shows two sidebars and two menu bar icons. The newer copy keeps running.
- Fixed: when Hopsheet runs from a disk image, updating and opening at login now explain that it must be moved to Applications first.

## 4.19.11

- Fixed: the sidebar and menus could freeze while reading folder names and icons from a sleeping external drive.

## 4.19.10

- Fixed: pointing at a folder on a sleeping drive, or one not yet downloaded from iCloud, could freeze Hopsheet until it was read.

## 4.19.9

- Faster: Search Folders responds sooner while typing when there are many favorites and aliases.

## 4.19.8

- Fixed: after a jump to a folder name macOS doesn't accept, every later jump in that dialog failed too.
- Faster: pointing at a folder whose subfolders hold thousands of files no longer pauses Hopsheet.

## 4.19.7

- Fixed: uninstalling left two cache folders behind.
- Fixed: a damaged settings file could crash Hopsheet when jumping to a folder.

## 4.19.6

- Fixed: on small displays, the bottom of the Settings and Permissions windows could be out of reach. They now scroll when they don't fit.

## 4.19.5

- Fixed: importing a file that had been edited by hand could add folders without a full path (such as `../..`). They are now skipped.

## 4.19.4

- Fixed: pointing at a folder on a network drive that had disconnected could freeze Hopsheet. Subfolders on network drives are now read in the background.
- Fixed: opening Settings while Search Folders was open could show two Settings windows.
- Fixed: Version History appeared in English on Chinese systems when the language was System Default.
- Fixed: with several displays, the sidebar could appear on a different display than the dialog.
- Fixed: deleting your settings while uninstalling left an old copy from FolderJump, which came back after reinstalling.

## 4.19.3

- Fixed: in a downloaded copy, macOS could block the Finder toolbar button. Hopsheet now removes the "downloaded from the internet" mark from the small toolbar app it installs, and from nothing else.

## 4.19.2

- Fixed: uninstalling could leave Finder closed. Finder is also never force-quit any more, so a running copy is not interrupted.
- Fixed: in apps such as Firefox, choosing a second folder too soon could paste the wrong text and lose your clipboard. Something you copy during a jump is now kept.
- Fixed: an update could be installed without restarting Hopsheet while a prompt was open; the downloaded version is now checked too.
- Fixed: recording a second shortcut while the first was still waiting could save a shortcut you didn't mean to set.
- Fixed: the ranking of often-used folders was lost once 300 folders had been used.
- Fixed: Settings and the setup window could show old values when reopened, and a failed update check counted as checked.
- Fixed: switching back to the system language took effect only after relaunching, and Arabic, Hebrew and Persian now get a right-to-left layout.
- Fixed: the menu bar icon could stay a checkmark after dropping folders twice in a row.

## 4.19.1

- Fixed: while another app had a Save dialog open, a folder shortcut pressed in a floating window (such as a note kept on top) could replace the text there.
- Fixed: the menu's ⌘ numbers could differ from the sidebar's when a sidebar section was hidden.
- Fixed: folders on a sleeping external drive did not open in Finder.
- Fixed: the sidebar showed symbols instead of digits on French, Belgian and Czech keyboards.
- Fixed: choosing a folder from the menu did nothing while a Hopsheet window was in front.
- Fixed: after clicking the desktop, the sidebar stayed next to the dialog although it could not be used.

## 4.19.0

- Changed: folder shortcuts are numbered continuously from the top: favorites, then recent folders, then Finder windows, from ⌘1 to ⌘9 and ⌘0. With two favorites, recent folders start at ⌘3. The menu, the sidebar and the keys always show the same numbers.

## 4.18.2

- New: the sidebar shows ⌘1–⌘9 next to the folders, so you can see which key goes where.

## 4.18.1

- Fixed: ⌥Enter in Search Folders did nothing; it now opens the folder in Finder.
- Fixed: with Finder in front, choosing a folder replaced the folder in your current tab. It now opens in a new tab (or window).
- Fixed: the sidebar's Recent list could be out of date, so ⌘4–⌘6 went to a different folder than shown.
- Fixed: ⌘ number keys stayed taken when you clicked the desktop or a Hopsheet window while another app's dialog was open.
- Fixed: opening a folder that no longer exists left an empty Finder tab behind.
- Fixed: ⌃⌥ and a number did nothing while a Hopsheet window was in front, and favorites that had been moved were not followed.

## 4.18.0

- Changed: folder shortcuts are now ⌘1–⌘9 (favorites 1–3, recent 4–6, Finder windows 7–9). They work while an Open or Save dialog is in front, or while the menu bar menu is open, so other apps keep their own ⌘ number keys. ⌃⌥ and the same number still works anywhere.

## 4.17.2

- New: right-click a result in Search Folders to remove it from Recent.
- Changed: the key hint in Search Folders now lists every key (Enter, Tab or → for the next level, Delete or ← for the previous level) and wraps onto two lines in a narrow window.

## 4.17.1

- Changed: the hint in Search Folders mentions ⌥Return only when an Open/Save dialog is in front. Otherwise it says that Return opens the folder in Finder.

## 4.17.0

- Changed: menus and the sidebar now list Favorites first, then Recent, then Finder Windows. Favorites stays visible in the menus even when it is empty.
- Changed: the folder shortcuts follow the same order: ⌃⌥1–3 favorites, ⌃⌥4–6 recent folders, ⌃⌥7–9 Finder windows.

## 4.16.0

- New: when a Finder window is already open, Hopsheet opens folders there as a new tab instead of a new window. Turn it off in Settings → Advanced.

## 4.15.1

- Fixed: the menu bar menu showed "Open in Finder" for the folders with shortcuts even without holding ⌥.

## 4.15.0

- New: fixed shortcuts for folders. ⌃⌥1–⌃⌥6 jump to the open Finder windows from front to back, ⌃⌥7–⌃⌥9 to the three most recent folders. They are shown in the menu bar menu and can be turned off in Settings → General.

## 4.14.0

- New: the menu bar menu shows the shortcut next to Search Folders, Jump to Finder Window and Show Folder Menu, or None if you have not set one. The last two are new menu items.

## 4.13.4

- Fixed: when Finder is busy, the "jump to Finder window" shortcut and the Finder toolbar menu could use an older Finder window. They no longer guess.
- Fixed: importing all settings now also restores favorites that had no custom name and windows that were never resized, ignores duplicate favorites, and leaves names and order alone when the file only contains favorites.
- Fixed: a damaged shortcut in a settings file could crash Hopsheet.
- Fixed: more places that could freeze when a network drive is disconnected.

## 4.13.3

- Changed: the automatic update check is now off by default. Turn it on in Settings → General if you want it; Check for Updates… in the menu always works.
- Changed: no more pop-up after an update. Version History… in the menu shows what changed.

## 4.13.2

- Fixed: exporting and importing all settings now also covers the automatic update check, and restores the names and order of favorites you already have.
- Fixed: Reset All Settings now also resets the automatic update check and window sizes.

## 4.13.1

- Fixed: exporting and importing all settings now includes the size and position of the Search Folders, User Guide and Version History windows.

## 4.13.0

- New: export and import all settings (Settings → Advanced), to set up another Mac the same way. The file holds shortcuts, sidebar options, start folders, favorites and aliases. Recent folders are never included.

## 4.12.0

- New: VoiceOver support. Folders in the sidebar are now buttons that VoiceOver reads and can press, with their menu and subfolders as actions. Search Folders reads the selected result aloud, including its aliases and whether it is a favorite.
- Improved: with Increase Contrast turned on in System Settings, the highlighted folder in the sidebar is easier to see.

## 4.11.3

- Improved: when a dialog doesn't accept the path directly, Hopsheet now inserts it without using the keyboard before falling back to typing, so input methods can't get in the way.

## 4.11.2

- Fixed: menus, Search Folders and the Finder toolbar menu could freeze for several seconds while Finder was busy (for example copying to a network drive). Hopsheet now waits at most a moment, uses the Finder windows it read last, and picks up the new answer when Finder replies.
- Fixed: a recent or favorite folder on a network drive that had disconnected could make the sidebar and menus hang. Folders under /Volumes are now checked in the background.

## 4.11.1

- Fixed: with French, Belgian, Czech, Slovak or Lithuanian keyboard layouts, the number keys 1–9 in the shortcut menu and the Finder toolbar menu did nothing (only the numeric keypad worked), and a shortcut with a number could move to the numeric keypad.
- Fixed: in Search Folders, ⌘C, ⌘E and ⌘1–⌘9 did nothing while Caps Lock was on.
- Fixed: if an update could not be put in place, the old copy is now put back instead of staying in the Trash. Checking for updates during a download no longer starts a second download.
- Fixed: aliases now follow a favorite folder that was moved or renamed.
- Fixed: "Clear Recent History" and "Reset All Settings" now also clear how often folders were used (which Search Folders uses for sorting). Importing favorites no longer counts the same missing folder twice.
- Automatic update checks now also happen while Hopsheet keeps running for days (still at most once a day).
- ⌘W closes Settings, the User Guide and Version History. Links in Version History open on GitHub.
- User Guide corrections: dragging folders adds them to Favorites on the menu bar icon or in Settings → Favorites (not on the sidebar); start folders are in Settings → Advanced; the sidebar's right-click menu and other details now match the app. README and the privacy note now mention that installing an update downloads it from github.com.

## 4.11.0

- New: **User Guide…** in the menu bar menu lists every feature, in your language (all 20 languages). The same guide is online in [docs/manual](docs/manual/README.md).
- New: **Version History…** in the menu bar menu shows what changed in every version, right inside Hopsheet. The "updated" notice after an update opens it too.

## 4.10.3

- Fixed: in the shortcut menu and the Finder toolbar menu, pressing 1–9, ⌥1–⌥9 or F did nothing while Zhuyin or another input method was on, or with keyboard layouts whose keys type other characters (Russian, Arabic, Hebrew, Greek, Thai, French AZERTY digits, and so on). ⌘ shortcuts in Search Folders also follow "Dvorak – QWERTY ⌘".

## 4.10.2

- Fixed: ⌘C and ⌘E in Search Folders did nothing while a Chinese (e.g. Zhuyin) or other non-Latin input method was on.

## 4.10.1

- Fixed: ⌘C in Search Folders copied nothing. It now copies the selected folder's path (unless you selected part of the search text). ⌘C, ⌘V, ⌘X, ⌘A and ⌘Z also work in every Hopsheet text field now, such as the alias and rename boxes.

## 4.10.0

- Search Folders: the window can be resized and remembers its size and position; ⌘1–⌘9 pick a result directly; ⌘C (or right-click → Copy Path) copies the selected folder's path.
- Fixed: typing an apostrophe (e.g. `bob's`) stopped Spotlight results and left "Searching…" on screen.
- Fixed: two one-letter words (or `**`) could freeze the window for a second or more.
- Fixed: holding Delete inside a folder jumped back several levels and erased what you had typed.
- Fixed: opening Search Folders again while it was open left Settings hidden and forgot which app to return to.
- Fixed: the search shortcut could close the window while you were editing aliases, losing the edit.
- Faster browsing of slow or network folders, better Spotlight ranking, and "most used" folders keep learning after 300 folders.

## 4.9.0

- New: look inside folders from Search Folders. Select a result and press Tab (or → at the end of the text) to list its subfolders, keep typing to filter them, and go deeper; press ← or Delete in an empty box (or ⇧Tab) to go back up. The first row, “This folder”, jumps to the folder you are in.

## 4.8.0

- New: a global shortcut that opens Search Folders directly (Settings → General → Search Folders). Off by default; press it again to close the window.

## 4.7.2

- Search Folders closes when you click outside it, like Spotlight. The window you clicked stays in front.

## 4.7.1

- Fixed: Search Folders crashed Hopsheet as soon as you typed a single word.

## 4.7.0

- Smarter Search Folders: type several words separated by spaces (all must match, in any order), type `doc/rep` to find a folder named like "rep" inside one named like "doc", or type an abbreviation such as `dcm` to find "Documents". Abbreviation matches are listed after ordinary ones.

## 4.6.0
- New: **Search Folders**. Press F in the shortcut menu (or pick it from the menu bar), type part of a folder name and press Return. It searches Finder windows, Recent, Favorites and Spotlight; the dialog jumps there, or the folder opens in Finder when no dialog is open. ⌥Return always opens it in Finder.
- New: **folder aliases**. Give any folder one or more short aliases (e.g. `wk` for your work folder); typing an alias in Search Folders puts that folder first. Edit them with ⌘E or a right-click in the search window, or in the new Settings → Aliases tab. Exporting Favorites now includes aliases.
- Search results show a ♥ on favorites and are ordered favorites → folders with aliases → folders you use most → everything else. Right-click a result to clear its aliases or add it to (or remove it from) Favorites.

## 4.5.0
- Downloading an update shows a window with a progress bar and a Cancel button.
- After an update, Hopsheet tells you its new version and links to what changed.
- Every push and pull request is built and tested on GitHub Actions.
- Releases now include `Hopsheet.dmg`: open it and drag Hopsheet to Applications.
- `build.sh`, `Tests/run.sh` and `release.sh` check their prerequisites first; anything missing (Command Line Tools, Swift, GitHub CLI and sign-in, signing certificate, unpushed commits) opens a window that explains it and offers to install or fix it.

## 4.4.0 — 2026-12-21
- Check for updates from GitHub Releases (menu bar → Check for Updates…, or a daily automatic check). New builds install only if signed the same way as the running copy.
- About Hopsheet credits the author and links the GitHub page and every URL in the third-party notices.
- Report a Bug… in the menu bar menu; Diagnostics can copy and open the bug report form in one click.
- The language follows the system by default.

## 4.3.0
- Hopsheet's own menu-bar icon.
- About Hopsheet window with third-party notices.
- Settings → Advanced → Uninstall Hopsheet….

## 4.2.0
- Setup window on first launch, listing every permission in order with a button for each. The Finder toolbar button is offered there and only added when you click it.

## 4.0.0
- Renamed FolderJump to Hopsheet, with a new icon. Settings are moved over automatically; permissions must be granted again.

## 3.x
- Finder toolbar button (3.9, 3.10).
- Drop folders into Settings → Favorites to add them (3.8).
- Permissions window (3.7).
- Diagnostics with recent log; warning for ⌘-letter global shortcuts (3.6).
- Start folder per app (3.5).
- Browse subfolders from the sidebar (3.4).
- Learn folders from saves and opens (3.3).
- Shortcut to jump to the front Finder window (3.2).
- Copy path, remove from Recent, ⌥ to open in Finder (3.1).
- Recordable keyboard shortcut and automated tests (3.0).

## 2.x
- Rename, export and import favorites (2.9).
- Read Finder in the background; reorder favorites (2.8).
- Click a Finder window to send the dialog there (2.7).
- Firefox and Thunderbird dialogs; hide the sidebar per app (2.6).
- Event-driven dialog detection; favorites follow moved folders; no keystrokes when no dialog is open (2.5).
- Jump through the Accessibility API instead of the clipboard; any keyboard layout; 1–9 in the menu (2.4).
- First version under version control (2.3).

---

# 更新紀錄

Hopsheet 的重要變更。版本號遵循[語意化版本](https://semver.org/lang/zh-TW/)。4.0.0 以前名為 FolderJump。

## 4.23.6

- 修正：選了另一個資料夾後馬上關掉對話框，那個資料夾可能會在 Finder 打開。現在會直接取消。
- 更快：開著好幾個 Finder 視窗時，選單和搜尋資料夾會更快出現。

## 4.23.5

- 修正：搜尋資料夾時用方向鍵選好的資料夾，在 Spotlight 的結果出來時會跳回第一個，按 Enter 可能跳到別的資料夾。
- 搜尋資料夾：進到資料夾裡搜尋時，比對越準的排越前面，和一般搜尋一樣。
- 更新失敗時不再留下暫存檔。

## 4.23.4

- 修正：最前面的 Finder 視窗沒有對應的資料夾時（最近項目、AirDrop、搜尋結果），「跳到 Finder 視窗」快捷鍵和 Finder 工具列按鈕會用到後面那個視窗的資料夾。
- 修正：只開著這類視窗時，選單會顯示「讀不到 Finder」。
- 修正：讀取 Finder 視窗或記住存檔的資料夾時，斷線的網路磁碟可能讓 Hopsheet 卡一下。

## 4.23.3

- 修正：Mac 開機很久沒重開時，可能認不出存檔／開啟視窗，或把一般視窗誤認成存檔視窗。
- 修正：設定視窗開著時，從側邊欄替我的最愛改名或新增資料夾，設定視窗會一起跳到前面。

## 4.23.2

- 修正：剛跳轉完就關掉對話框時，側邊欄可能多停留最多一秒。
- 搜尋資料夾更新結果時只讀一次設定，不再每一列重讀好幾次。

## 4.23.1

- 修正：每次跳轉時，側邊欄不會再消失一下。
- 修正：跳轉時如果對話框漏收按鍵，會發現並補按一次，不會讓「前往檔案夾」停在那裡。
- 修正：剛跳轉完就馬上使用選單、搜尋或快捷鍵時，不會再改成在 Finder 打開資料夾。
- 跳轉途中又選了另一個資料夾時，會接著跳過去，不再被忽略。

## 4.23.0

- 新增：點側邊欄區塊的標題可以收合或展開，⌘ 數字會跳過收合的區塊。
- 新增：搜尋資料夾時按 ⌘N，在選取的資料夾裡新增資料夾並跳過去。

## 4.22.0

- 新增：最近使用可以先列出目前 App 用過的資料夾，到「設定 → 側邊欄」打開。
- 新增：找不到的我的最愛（例如硬碟沒接上）在側邊欄顯示成淡色，在選單裡也會標示。點了也不會再對對話框送出按鍵。

## 4.21.0

- 新增：把資料夾從對話框的清單或 Finder 拖到側邊欄，就會加入我的最愛，並排在放下的位置。
- 新增：搜尋資料夾時按 ⌘D，把選取的資料夾加入或移出我的最愛。右鍵選單也會顯示各項的快捷鍵。

## 4.20.0

- 新增：在側邊欄上下拖曳我的最愛就能調整順序，⌘ 數字會跟著變。使用旁白時，可以用「上移」和「下移」動作。
- 新增：在側邊欄的資料夾上按右鍵，選「在裡面新增資料夾…」，會在那裡建立資料夾並直接跳過去。

## 4.19.20

- 修正：存檔視窗很寬或靠近螢幕邊緣時，側邊欄可能蓋住「儲存」按鈕。現在只有另一邊放得下時會自動換邊；兩邊都放不下時，會留出最下面那排按鈕。

## 4.19.19

- 修正：我的最愛的資料夾如果也是某個 App 的起始資料夾，改名或搬走後，那個 App 的對話框就不再跳過去。

## 4.19.18

- 修正：資料夾名稱或路徑很長時，選單會撐到和螢幕一樣寬。現在會從中間截短，游標停在上面可以看到完整路徑。

## 4.19.17

- 修正：搜尋資料夾時，別名太長或太多會蓋掉資料夾名稱、來源和 ⌘ 數字。現在只會截短別名。
- 修正：阿拉伯文、希伯來文和波斯文的搜尋視窗與使用說明裡，快捷鍵和按鍵說明的順序顛倒。

## 4.19.16

- 點 Finder 視窗跳轉時，改成直接確認存檔視窗是不是還開著，不再靠時間推測。

## 4.19.15

- 修正：兩個 App 都開著存檔視窗時，來回切換不會再跳回起始資料夾、蓋掉已經選好的位置。
- 修正：關掉再重新開啟「輔助使用」權限後，不必重新啟動 Hopsheet 就能恢復即時偵測。

## 4.19.14

- 修正：更新視窗的說明只顯示一種語言（中文介面顯示中文），不會再切在句子中間。

## 4.19.13

- 修正：最前面的 App 沒有回應時，Hopsheet 的選單和快捷鍵可能跟著卡住好幾秒。

## 4.19.12

- 修正：再打開另一份 Hopsheet（例如磁碟映像檔裡的）時，不會再出現兩個側邊欄和兩個選單列圖示，只留下較新的那份。
- 修正：直接在磁碟映像檔裡執行時，更新和登入時啟動會說明要先把 App 移到「應用程式」。

## 4.19.11

- 修正：外接硬碟睡著時，側邊欄和選單可能因為讀取資料夾名稱和圖示而卡住。

## 4.19.10

- 修正：游標移到睡著的硬碟上、或 iCloud 還沒下載的資料夾時，Hopsheet 可能卡住，直到讀完為止。

## 4.19.9

- 加快：我的最愛和別名很多時，搜尋資料夾打字的反應更快。

## 4.19.8

- 修正：跳到 macOS 不接受的資料夾名稱後，同一個存檔視窗之後的跳轉也都會失敗。
- 加快：游標移到子資料夾裡有上千個檔案的資料夾時，Hopsheet 不再停頓。

## 4.19.7

- 修正：解除安裝後會留下兩個快取資料夾。
- 修正：設定檔損壞時，跳到資料夾可能讓 Hopsheet 當掉。

## 4.19.6

- 修正：螢幕較小時，設定和權限視窗的底部可能按不到。現在放不下時可以捲動。

## 4.19.5

- 修正：匯入手動改過的檔案時，可能加入不是完整路徑的資料夾（例如 `../..`）。現在會略過。

## 4.19.4

- 修正：游標移到已斷線網路磁碟上的資料夾時，Hopsheet 可能卡住。網路磁碟的子資料夾現在在背景讀取。
- 修正：搜尋資料夾開著時再打開設定，可能出現兩個設定視窗。
- 修正：語言是「系統預設」時，中文系統的版本更新紀錄會顯示成英文。
- 修正：使用多個螢幕時，側邊欄可能出現在另一個螢幕。
- 修正：解除安裝時選擇刪除設定，會留下舊名稱 FolderJump 的那一份，重新安裝後又跑回來。

## 4.19.3

- 修正：從網路下載的版本，Finder 工具列按鈕可能被 macOS 擋下。Hopsheet 安裝工具列小 App 時，現在會移除它的「從網路下載」標記，不會動到其他檔案。

## 4.19.2

- 修正：解除安裝後 Finder 可能沒有重新打開。現在也不會再強制結束 Finder，正在拷貝的檔案不會中斷。
- 修正：在 Firefox 等 App 裡太快選第二個資料夾，可能貼錯文字並弄丟剪貼簿的內容。跳轉期間你自己拷貝的東西現在也會保留。
- 修正：有詢問視窗開著時安裝更新，Hopsheet 可能沒有重新啟動。現在也會確認下載的版本正確。
- 修正：第一個快捷鍵還在等待錄製時又錄第二個，可能存下不想要的快捷鍵。
- 修正：用過 300 個資料夾之後，常用資料夾的排序會失準。
- 修正：重新打開設定和設定精靈時可能顯示舊的值；檢查更新失敗也會被當成檢查過。
- 修正：把語言改回系統預設要重新啟動才有效；阿拉伯文、希伯來文、波斯文現在會用由右到左的版面。
- 修正：連續兩次把資料夾拖到選單列圖示時，圖示可能一直停在打勾。

## 4.19.1

- 修正：別的 App 開著存檔視窗時，在浮動視窗（例如置頂的便條紙）裡按資料夾快捷鍵，可能蓋掉那裡的文字。
- 修正：隱藏側邊欄的某一區時，選單的 ⌘ 數字可能和側邊欄不一樣。
- 修正：外接硬碟睡著時，上面的資料夾無法在 Finder 打開。
- 修正：使用法文、比利時文、捷克文鍵盤時，側邊欄的快捷鍵顯示成符號而不是數字。
- 修正：Hopsheet 的視窗在前面時，從選單選資料夾沒有反應。
- 修正：點了桌面之後，側邊欄還留在對話框旁邊，但點了沒有用。

## 4.19.0

- 變更：資料夾快捷鍵改成由上到下連續編號：我的最愛、最近使用、Finder 視窗，從 ⌘1 到 ⌘9 再到 ⌘0。例如有兩個我的最愛時，最近使用從 ⌘3 開始。選單、側邊欄和按鍵用的是同一套編號。

## 4.18.2

- 新增：側邊欄會在資料夾後面顯示 ⌘1–⌘9，看得到該按哪個鍵。

## 4.18.1

- 修正：在搜尋資料夾按 ⌥Enter 沒有作用，現在會在 Finder 打開。
- 修正：Finder 在前面時選資料夾，會把目前標籤頁的資料夾換掉。現在會開成新的標籤頁（或視窗）。
- 修正：側邊欄的最近使用可能沒有更新，⌘4–⌘6 跳到的資料夾和畫面上的不一樣。
- 修正：別的 App 開著存檔視窗時，點桌面或 Hopsheet 的視窗後，⌘ 數字鍵仍然被佔用。
- 修正：打開已經不存在的資料夾時，會在 Finder 留下一個空的標籤頁。
- 修正：Hopsheet 的視窗在前面時，⌃⌥ 加數字沒有作用；搬走的我的最愛也沒有跟著過去。

## 4.18.0

- 變更：資料夾快捷鍵改成 ⌘1–⌘9（1–3 我的最愛、4–6 最近使用、7–9 Finder 視窗）。開啟或存檔視窗在前面、或選單列選單開著時有效，不會搶走其他 App 自己的 ⌘ 數字鍵。⌃⌥ 加同一個數字仍然到處都能用。

## 4.17.2

- 新增：在搜尋資料夾的結果上按右鍵，可以從最近使用中移除。
- 變更：搜尋資料夾下方的提示列出所有按鍵（Enter、Tab 或 → 到下一層、Delete 或 ← 回上一層），視窗窄時會換成兩行。

## 4.17.1

- 變更：搜尋資料夾下方的提示，只有前面有開啟／存檔視窗時才提到 ⌥Return；沒有時直接寫 Return 會在 Finder 中打開。

## 4.17.0

- 變更：選單和側邊欄的順序改成我的最愛、最近使用、Finder 視窗。我的最愛沒有東西時，選單裡也會保留這一區。
- 變更：資料夾快捷鍵照同樣的順序：⌃⌥1–3 我的最愛、⌃⌥4–6 最近使用、⌃⌥7–9 Finder 視窗。

## 4.16.0

- 新增：已經有 Finder 視窗時，Hopsheet 會在那個視窗裡用新的標籤頁打開資料夾，不再另開視窗。可以在「設定 → 進階」關閉。

## 4.15.1

- 修正：選單列選單裡有快捷鍵的資料夾，沒按住 ⌥ 也會顯示成「在 Finder 中打開」。

## 4.15.0

- 新增：資料夾的固定快捷鍵。⌃⌥1–⌃⌥6 跳到開著的 Finder 視窗（由前到後），⌃⌥7–⌃⌥9 跳到最近使用的前三個資料夾。選單列選單裡會顯示，也可以在「設定 → 一般」關閉。

## 4.14.0

- 新增：選單列選單裡的「搜尋資料夾」、「跳到 Finder 視窗」和「叫出資料夾選單」後面會顯示快捷鍵，沒設定的顯示「無」。後兩個是新的選單項目。

## 4.13.4

- 修正：Finder 很忙時，「跳到 Finder 視窗」快捷鍵和 Finder 工具列選單可能用到之前的 Finder 視窗。現在不會再用猜的。
- 修正：匯入全部設定時，原本沒有自訂名稱的我的最愛、沒調整過大小的視窗也會恢復；重複的我的最愛只留一個；檔案裡只有我的最愛時，不會改掉現有的名稱和順序。
- 修正：設定檔裡的快捷鍵壞掉時，可能讓 Hopsheet 當掉。
- 修正：網路磁碟斷線時，還有幾個地方可能卡住。

## 4.13.3

- 變更：自動檢查更新改成預設關閉。需要的話可以到「設定 → 一般」開啟；選單裡的「檢查更新…」隨時都能用。
- 變更：更新後不再跳出提示視窗。想看改了什麼，可以打開選單裡的「版本更新紀錄…」。

## 4.13.2

- 修正：匯出和匯入全部設定現在也包含自動檢查更新的開關；已經在清單裡的我的最愛，自訂名稱和順序也會照檔案恢復。
- 修正：「重設所有設定」現在也會重設自動檢查更新和視窗大小。

## 4.13.1

- 修正：匯出和匯入全部設定時，現在會包含搜尋資料夾、使用說明和版本更新紀錄視窗的大小和位置。

## 4.13.0

- 新功能：匯出和匯入全部設定（設定 → 進階），可以讓另一台 Mac 用一樣的設定。檔案裡有快捷鍵、側邊欄選項、起始資料夾、我的最愛和別名，不包含最近使用的資料夾。

## 4.12.0

- 新功能：支援旁白（VoiceOver）。側邊欄的資料夾現在是旁白可以唸出和按下的按鈕，也能叫出選單和子資料夾。搜尋資料夾會唸出目前選到的結果，包括別名和是不是我的最愛。
- 改進：系統設定開啟「增加對比」時，側邊欄裡反白的資料夾更容易看清楚。

## 4.11.3

- 改進：對話框不接受直接填入路徑時，現在會先用不經過鍵盤的方式插入，不行才模擬打字，避免受到輸入法影響。

## 4.11.2

- 修正：Finder 很忙時（例如正在拷貝到網路磁碟），選單、搜尋資料夾和 Finder 工具列選單可能卡住好幾秒。現在 Hopsheet 只會稍等一下，先用上一次讀到的 Finder 視窗，Finder 回應後再更新。
- 修正：最近使用或我的最愛裡有已斷線的網路磁碟資料夾時，側邊欄和選單可能卡住。現在 /Volumes 底下的資料夾會在背景檢查。

## 4.11.1

- 修正：使用法文、比利時文、捷克文、斯洛伐克文或立陶宛文鍵盤配置時，在快捷鍵選單和 Finder 工具列選單按上排數字鍵 1–9 沒有反應（只有數字鍵盤有用），含數字的快捷鍵也可能被搬到數字鍵盤上。
- 修正：開著 Caps Lock 時，在搜尋資料夾按 ⌘C、⌘E、⌘1–⌘9 沒有反應。
- 修正：更新時如果新版放不進去，現在會把舊版放回原位，不會留在垃圾桶裡。下載更新時再檢查更新，不會再開始第二次下載。
- 修正：我的最愛的資料夾搬走或改名後，別名也會跟著過去。
- 修正：「清除最近使用紀錄」和「重設所有設定」現在也會清掉資料夾的使用次數（搜尋資料夾用來排序）。匯入我的最愛時，同一個找不到的資料夾不會再算兩次。
- Hopsheet 連續開著好幾天時，也會自動檢查更新（一樣每天最多一次）。
- ⌘W 可以關閉設定、使用說明和版本更新紀錄視窗。版本更新紀錄裡的連結會在 GitHub 打開。
- 使用說明修正：用拖的加入我的最愛要拖到選單列圖示或「設定 → 我的最愛」（不是側邊欄）；起始資料夾在「設定 → 進階」；側邊欄的右鍵選單等細節現在都和 App 一致。README 和隱私說明補上：安裝更新時會從 github.com 下載。

## 4.11.0

- 新增：選單列選單裡的**使用說明…**，用你的語言列出所有功能（20 種語言都有）。線上版在 [docs/manual](docs/manual/README.md)。
- 新增：選單列選單裡的**版本更新紀錄…**，直接在 Hopsheet 裡看每一版改了什麼。更新完成後的提示也會打開它。

## 4.10.3

- 修正：開著注音等輸入法，或用按鍵會打出別的字的鍵盤配置（俄文、阿拉伯文、希伯來文、希臘文、泰文、法文 AZERTY 的數字鍵等）時，在快捷鍵選單和 Finder 工具列選單按 1–9、⌥1–⌥9 或 F 沒有反應。搜尋資料夾裡的 ⌘ 快捷鍵也支援「Dvorak – QWERTY ⌘」配置。

## 4.10.2

- 修正：開著注音等中文（或其他非英文字母）輸入法時，在「搜尋資料夾」按 ⌘C、⌘E 沒有反應。

## 4.10.1

- 修正：在「搜尋資料夾」按 ⌘C 什麼都沒拷貝到。現在會拷貝選取資料夾的路徑（除非你只選了搜尋框裡的一部分文字）。另外，Hopsheet 所有輸入框（例如別名、改名）的 ⌘C、⌘V、⌘X、⌘A、⌘Z 現在都能用了。

## 4.10.0

- 搜尋資料夾：視窗可以調整大小，會記住大小和位置；按 ⌘1–⌘9 直接選結果；⌘C（或右鍵 → 拷貝路徑）拷貝選取資料夾的路徑。
- 修正：輸入撇號（例如 `bob's`）時 Spotlight 會完全沒有結果，畫面一直停在「正在搜尋…」。
- 修正：輸入兩個單一字母（或 `**`）時，視窗可能卡住一秒以上。
- 修正：在資料夾裡按住 Delete 會一路退好幾層，還把原本輸入的文字刪掉。
- 修正：搜尋視窗開著時再打開一次，設定視窗會不見，也會忘記要回到哪個 App。
- 修正：正在編輯別名時按搜尋快捷鍵，視窗會被關掉，剛改的別名也沒存。
- 瀏覽很慢的資料夾或網路磁碟時更順，Spotlight 結果排序更準，「常用」的資料夾超過 300 個之後也會繼續學習。

## 4.9.0

- 新增：在「搜尋資料夾」裡看資料夾的內容。選一個結果按 Tab（或在文字最後面按 →），就會列出它的子資料夾，可以繼續輸入篩選、再往下一層；搜尋框是空的時候按 ← 或 Delete（或 ⇧Tab）回到上一層。第一列「此資料夾」會跳到目前所在的資料夾。

## 4.8.0

- 新增「搜尋資料夾」專用的全域快捷鍵（設定 → 一般 → 搜尋資料夾），按下去直接打開搜尋視窗，再按一次就關閉。預設不設定。

## 4.7.2

- 「搜尋資料夾」視窗跟 Spotlight 一樣，點一下視窗外面就會自動關閉，而且你點的那個視窗會留在前面。

## 4.7.1

- 修正：在「搜尋資料夾」只輸入一個關鍵字時，Hopsheet 會當掉關閉。

## 4.7.0

- 搜尋資料夾更聰明：可以用空格輸入多個關鍵字（全部都要符合，順序不拘）；輸入 `doc/rep` 可以在名稱有 doc 的資料夾裡找名稱有 rep 的資料夾；也可以輸入縮寫，例如 `dcm` 找到「Documents」。縮寫比對到的會排在一般比對的後面。

## 4.6.0
- 新增**搜尋資料夾**：在快捷鍵選單按 F（或從選單列選），輸入資料夾名稱的一部分再按 Return。會從 Finder 視窗、最近使用、我的最愛和 Spotlight 裡找；有存檔視窗就跳過去，沒有的話在 Finder 打開。⌥Return 一律在 Finder 打開。
- 新增**資料夾別名**：替任何資料夾取一個或多個簡短的別名（例如把工作資料夾設成 `wk`），在「搜尋資料夾」輸入別名，它就會排在最前面。在搜尋視窗按 ⌘E 或右鍵就能修改，也可以到新的「設定 → 別名」分頁管理。匯出我的最愛時會一起匯出別名。
- 搜尋結果裡的我的最愛會標上 ♥，排序是：我的最愛 → 有別名的 → 最常用的 → 其他。在結果上按右鍵可以清除別名，或加入／移除我的最愛。

## 4.5.0
- 下載更新時會顯示進度條視窗，也可以取消。
- 更新完成後，Hopsheet 會告訴你新的版本，並提供「這一版改了什麼」的連結。
- 每次推送和 pull request 都會在 GitHub Actions 上自動編譯並測試。
- 發佈的版本多了 `Hopsheet.dmg`：打開後把 Hopsheet 拖到「應用程式」就裝好了。
- `build.sh`、`Tests/run.sh`、`release.sh` 會先檢查前置條件；缺少的東西（Command Line Tools、Swift、GitHub CLI 與登入、簽名憑證、沒推送的 commit）會跳出視窗說明，並引導安裝或處理。

## 4.4.0 — 2026-12-21
- 從 GitHub Releases 檢查更新（選單列 → 檢查更新…，或每天自動檢查）。只有和目前這份簽名相同的新版才會自動安裝。
- 「關於 Hopsheet」列出製作者，GitHub 頁面和第三方授權聲明裡的網址都可以點。
- 選單列新增「回報問題…」；診斷資訊可以一鍵複製並打開回報表單。
- 語言預設跟隨系統。

## 4.3.0
- Hopsheet 專屬的選單列圖示。
- 「關於 Hopsheet」視窗與第三方授權聲明。
- 設定 → 進階 → 解除安裝 Hopsheet…。

## 4.2.0
- 第一次打開時的設定精靈，依序列出每個權限並各有按鈕。Finder 工具列按鈕也在其中，只有你按下去才會加入。

## 4.0.0
- FolderJump 改名為 Hopsheet，並換上新圖示。設定會自動搬過來，權限需要重新開啟。

## 3.x
- Finder 工具列按鈕（3.9、3.10）。
- 把資料夾拖進「設定 → 我的最愛」就能加入（3.8）。
- 權限視窗（3.7）。
- 診斷資訊附上最近記錄；⌘ 加字母的全域快捷鍵會提醒（3.6）。
- 每個 App 的起始資料夾（3.5）。
- 從側邊欄瀏覽子資料夾（3.4）。
- 從存檔和開檔記住資料夾（3.3）。
- 跳到最前面 Finder 視窗的快捷鍵（3.2）。
- 拷貝路徑、從最近使用中移除、按住 ⌥ 改在 Finder 打開（3.1）。
- 可自行錄製的快捷鍵與自動測試（3.0）。

## 2.x
- 我的最愛可以改名、匯出和匯入（2.9）。
- 在背景讀取 Finder；我的最愛可以調整順序（2.8）。
- 點一下 Finder 視窗就讓對話框跳過去（2.7）。
- 支援 Firefox 和 Thunderbird 對話框；可在特定 App 隱藏側邊欄（2.6）。
- 以事件偵測對話框；我的最愛會跟著資料夾搬移；沒有對話框時不送出按鍵（2.5）。
- 透過輔助使用 API 跳轉，不經過剪貼簿；支援各種鍵盤配置；選單可按 1–9（2.4）。
- 第一個納入版本控制的版本（2.3）。
