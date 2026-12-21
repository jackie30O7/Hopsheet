# Hopsheet User Guide

Hopsheet makes it fast to reach any folder in Open, Save and Download dialogs. It lives in the menu bar.

## The sidebar
- Whenever an Open, Save or Download dialog appears, a sidebar shows up next to it and follows it when it moves.
- **Finder Windows**: every folder open in Finder right now.
- **Recent**: folders you jumped to or saved into, plus Finder's recent folders.
- **Favorites**: folders you pinned yourself.
- Click a folder to send the dialog there.
- Move the pointer over the **›** next to a folder to browse its subfolders, level by level, and click one to jump there.
- Right-click a folder to add it to or remove it from Favorites, rename a favorite, remove it from Recent, set it as this app's start folder, or hide the sidebar in this app.
- Drag folders from Finder onto the sidebar to add them to Favorites.

## The shortcut menu
- Press the shortcut (⌃⌥F by default) to show the same folder list at the pointer, in any app.
- Press 1–9 to pick one of the first nine folders. Hold ⌥ (⌥1–⌥9) to open it in Finder instead.
- Press F to open Search Folders.
- If no dialog is open, the folder opens in Finder.

## Search Folders
- Press F in the shortcut menu, choose Search Folders… from the menu bar, or set its own shortcut in Settings → General.
- Type part of a folder's name. Hopsheet looks in Finder windows, Recent, Favorites and Spotlight.
- Several words work in any order (`proj 2026`). Use `/` to name a parent folder (`doc/rep`). Abbreviations also match (`dcm` finds Documents).
- Results are sorted: favorites (♥) → folders with aliases → most used → everything else.
- ↑ ↓ choose a result. Return jumps there. ⌥Return opens it in Finder. ⌘1–⌘9 pick a result directly.
- Tab or → looks inside the selected folder; keep typing to filter its subfolders. ← or Delete (in an empty box) goes back one level.
- ⌘C copies the selected folder's path. ⌘E edits its aliases.
- Right-click a result to edit or clear its aliases, add it to or remove it from Favorites, copy its path or show it in Finder.
- Click outside the window or press Esc to close it. Drag its edges to resize; the size and position are remembered.

## Aliases
- Give any folder one or more short names (for example `wk` for your work folder). Type an alias in Search Folders and that folder comes first.
- Edit aliases with ⌘E in Search Folders, or in Settings → Aliases. Separate several aliases with commas.

## Jump to Finder window
- Set a second shortcut in Settings → General. It sends the dialog in front straight to the frontmost Finder window, with no menu.
- Optional: turn on "Click a Finder window to send the dialog there" and simply click any Finder window while a dialog is open.

## Finder toolbar button
- Add it from the setup assistant or Settings → General. Finder restarts once to show it.
- Click it in any Finder window to add the current folder to Favorites, copy its path, or go to a recent or favorite folder (1–9 work here too).

## Menu bar icon
- Lists your folders, and opens Search Folders, Settings, Permissions, Diagnostics, User Guide, Report a Bug, Check for Updates, About, Version History and Quit.
- Drop folders on the icon to add them to Favorites.

## Settings
- **General**: keyboard shortcuts (click, then press the new combination; Esc cancels, Delete turns it off), language, launch at login, Finder toolbar button, update checks.
- **Sidebar**: show or hide the sidebar, position (left or right), width, which sections to show, how many recent folders to show, apps where the sidebar is hidden, start folders per app.
- **Favorites**: add, rename, reorder and remove favorites; drag folders in from Finder; export and import them (aliases included) to move them to another Mac.
- **Aliases**: add, edit and remove folder aliases.
- **Advanced**: jump speed (choose Slow if dialogs sometimes don't jump), click a Finder window to jump, remember folders you save into, restore the clipboard after jumping, clear recent history, show removed recent folders again, reset all settings, uninstall Hopsheet.

## Start folders
- Make an app's dialog always open in a folder you choose, such as Safari's downloads. Right-click a folder in the sidebar while that app's dialog is open. Manage them in Settings → Sidebar.

## Permissions
- **Accessibility** (required): to see Open/Save dialogs and type the folder path into them.
- **Automation → Finder** (required): to read which folders Finder windows show.
- **Finder toolbar button** and **launch at login** are optional.
- Menu bar icon → Permissions… opens the setup assistant again at any time.

## Updates
- Check for Updates… looks for a new version on GitHub. Hopsheet can also check once a day (Settings → General). Updates download, check the signature, replace the app and relaunch.
- Version History lists the changes in every version.

## Problems
- Open a Save dialog, then menu bar icon → Diagnostics… → Copy, and paste it into a bug report (menu bar icon → Report a Bug…).
- Works with any input method or keyboard layout, including Zhuyin, Japanese, Russian and Arabic.
- Uninstall: Settings → Advanced → Uninstall Hopsheet… removes the toolbar button, login item and helper files, then moves Hopsheet to the Trash.
