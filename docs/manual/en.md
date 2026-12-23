# Hopsheet User Guide

Hopsheet makes it fast to reach any folder in Open, Save and Download dialogs. It lives in the menu bar.

## The sidebar
- Whenever an Open, Save or Download dialog appears, a sidebar shows up next to it and follows it when it moves.
- **Favorites**: folders you pinned yourself.
- **Recent**: folders you jumped to, saved to or opened from, plus Finder's recent folders (optional).
- **Finder Windows**: every folder open in Finder right now.
- Turn on **List folders used in the current app first** in Settings → Sidebar to see the folders you used in that app at the top of Recent. Favorites that can't be found, for example on a drive that isn't connected, are dimmed.
- Click a folder to send the dialog there.
- Click a section's title to collapse it, and again to expand it. Folders in a collapsed section have no ⌘ number.
- Move the pointer over the **›** next to a folder to browse its subfolders, level by level, and click one to jump there.
- Right-click a folder to browse its subfolders, add it to or remove it from Favorites, rename a favorite, remove it from Recent, always start this app's dialogs there, show it in Finder, or copy its path.
- Right-click → **Enclosing Folders** jumps to any folder further up.
- Right-click → **New Folder Inside…** creates a folder there and takes the dialog to it.
- Drag a favorite up or down to change its place. The ⌘ numbers follow the new order.
- Drag a folder from the dialog's own list, or from Finder, onto the sidebar to add it to Favorites. It goes where you drop it.
- To add folders to Favorites by dragging, drop them on the menu bar icon or on the list in Settings → Favorites.
- **VoiceOver**: each folder in the sidebar is a button that VoiceOver reads and can press, with its menu and subfolders as actions. In Search Folders, the selected result is read aloud.

## The shortcut menu
- Press the shortcut (⌃⌥F by default) to show the same folder list at the pointer, in any app. Without the menu: ⌘1–⌘9 and ⌘0 jump to the first ten folders: favorites first, then recent folders, then Finder windows. With two favorites, for example, recent folders start at ⌘3. You can turn them off in Settings. ⌘ and a number works while an Open or Save dialog is in front. Anywhere else, use ⌃⌥ and the same number. The sidebar shows these keys next to the folders.
- Press 1–9 to pick one of the first nine folders. Hold ⌥ (⌥1–⌥9) to open it in Finder instead.
- Press F to open Search Folders.
- If no dialog is open, the folder opens in Finder. If a Finder window is already open, it opens as a new tab there; you can change this in Settings.

## Search Folders
- Press F in the shortcut menu, choose Search Folders… from the menu bar, or set its own shortcut in Settings → General.
- Type part of a folder's name. Hopsheet looks in Finder windows, Recent, Favorites and Spotlight.
- Several words work in any order (`proj 2026`). Use `/` to name a parent folder (`doc/rep`). Abbreviations also match (`dcm` finds Documents).
- Results are sorted: favorites (♥) → folders with aliases → most used → everything else.
- ↑ ↓ choose a result. Enter (or a double-click) jumps there. ⌥Enter opens it in Finder. ⌘1–⌘9 pick a result directly.
- Tab or → looks inside the selected folder; keep typing to filter its subfolders. The first row, This folder, jumps to the folder you are in. ←, Delete (in an empty box) or ⇧Tab goes back one level. ⌘↑ lists the folder that contains the selected one.
- ⌘C copies the selected folder's path. ⌘E edits its aliases. ⌘D adds it to Favorites, or removes it. ⌘N creates a folder inside it and goes there.
- Right-click a result to edit or clear its aliases, add it to or remove it from Favorites, copy its path or open it in Finder. You can also remove a folder from Recent there.
- Click outside the window or press Esc to close it. Drag its edges to resize; the size and position are remembered.

## Aliases
- Give any folder one or more short names (for example `wk` for your work folder). Type an alias in Search Folders and that folder is listed near the top (only favorites come before it).
- Edit aliases with ⌘E in Search Folders, or in Settings → Aliases. Separate several aliases with commas.

## Jump to Finder window
- Set a second shortcut in Settings → General. It sends the dialog in front straight to the frontmost Finder window, with no menu.
- Optional: turn on "Click a Finder window to send the dialog there" (Settings → Advanced) and simply click any Finder window while a dialog is open.

## Finder toolbar button
- Add it from the setup assistant or Settings → General. Finder restarts once to show it.
- Click it in any Finder window to add the current folder to Favorites, copy its path, or go to a recent or favorite folder (1–9 work here too).

## Menu bar icon
- Lists your folders, and opens Search Folders, Settings (⌘,), Diagnostics, Permissions, User Guide, Report a Bug, Check for Updates, About, Version History and Quit. The three shortcuts you can set are shown next to their items, or None if not set.
- Turns the sidebar on or off, or hides it only in the app in front (Hide Sidebar in …).
- Drop folders on the icon to add them to Favorites.
- Opening Hopsheet again (for example from the Applications folder) while it is running opens Settings.

## Settings
- **General**: keyboard shortcuts (click, then press the new combination; Esc cancels, Delete turns it off, Reset restores the default), language (Relaunch Now applies it everywhere), launch at login, Finder toolbar button, update checks.
- **Sidebar**: show or hide the sidebar, position (automatic, right or left), width, which sections to show, how many recent folders to show, whether to include Finder's recent folders, apps where the sidebar is hidden.
- **Favorites**: add, rename, reorder and remove favorites; drag folders in from Finder; export and import them (aliases included) to move them to another Mac.
- **Aliases**: add, edit and remove folder aliases.
- **Advanced**: jump speed (choose Slow if dialogs sometimes don't jump), click a Finder window to jump, add folders you save to or open from to Recent, restore the clipboard after jumping, start folders per app, clear recent history, show removed recent folders again, reset all settings (favorites are kept), uninstall Hopsheet.
- **Export All Settings** and **Import All Settings** (in Advanced): take your shortcuts, sidebar options, start folders, favorites and aliases to another Mac. Recent folders are not included; permissions and launch at login are set up on each Mac.

## Start folders
- Make an app's dialog always open in a folder you choose, such as Safari's downloads. Right-click a folder in the sidebar while that app's dialog is open and choose Always Start Here. Manage them in Settings → Advanced.

## Permissions
- **Accessibility** (required): to see Open/Save dialogs and type the folder path into them.
- **Automation → Finder** (required): to read which folders Finder windows show.
- **Finder toolbar button** and **launch at login** are optional.
- Menu bar icon → Permissions… opens the setup assistant again at any time.

## Updates
- Check for Updates… looks for a new version on GitHub. Hopsheet can also check by itself, at most once a day (Settings → General; off by default). Updates download, check the signature, replace the app and relaunch.
- Version History lists the changes in every version.

## Problems
- Open a Save dialog, then menu bar icon → Diagnostics… → Copy and Report a Bug…, and paste it into the bug report.
- Works with any input method or keyboard layout, including Zhuyin, Japanese, Russian and Arabic.
- If Finder windows don't show up, the menu offers Open Automation Settings…
- Uninstall: Settings → Advanced → Uninstall Hopsheet… removes the toolbar button, login item, helper files and Hopsheet's permission entries (and, if you tick the box, your settings and favorites), then moves Hopsheet to the Trash.
