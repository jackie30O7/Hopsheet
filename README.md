# Hopsheet

*Formerly FolderJump.*

**English** · [繁體中文](README.zh-TW.md)

A free, open-source menu-bar app for macOS that adds a sidebar next to every Open, Save and Download dialog. Click a folder in the sidebar and the dialog jumps straight there — no more digging through folders.

It covers the one feature many people bought [Default Folder X](https://www.stclairsoft.com/DefaultFolderX/) for. Hopsheet is an independent project and is not affiliated with St. Clair Software.

<!-- Add a screenshot here: drag an image into the GitHub editor and paste the link below -->
<!-- ![Hopsheet sidebar](screenshot.png) -->

## Features

- **Sidebar that follows the dialog** — appears beside any Open/Save/Download dialog and moves with it. If there is no room on the right, it docks on the left.
- **Three sections, one click each**
  - **Finder Windows** — every folder currently open in Finder
  - **Recent** — folders you jumped to, plus Finder's own recent folders
  - **Favorites** — folders you pin yourself
- **Right-click any folder** to add it to or remove it from Favorites, or show it in Finder.
- **Finder toolbar button:** offered in the setup window that opens the first time Hopsheet starts; adding it restarts Finder once, so you choose when. Later, use **Settings… → General → Add to Finder Toolbar**, or use **Show in Finder…** and ⌘-drag “Hopsheet” into the toolbar yourself. Clicking it shows a menu next to the pointer: add the current folder to Favorites (or remove it), copy its path, or make that Finder window go to a favorite or recent folder (1–9 pick the first nine). The button is a tiny helper app that Hopsheet keeps in `~/Library/Application Support/Hopsheet/`, so it keeps working after Hopsheet is updated.
- **About and uninstall:** the menu bar icon has **About Hopsheet** (version and third-party notices). **Settings… → Advanced → Uninstall Hopsheet…** removes the Finder toolbar button, the login item and helper files, optionally your settings, and moves Hopsheet to the Trash.
- **Updates:** menu bar icon → **Check for Updates…**, or **Settings… → General → Updates** (checks GitHub Releases daily by default). A new build is installed only if it is signed the same way as the running copy; otherwise you get a link to the release page. Maintainers publish with `bash release.sh "notes"`.
- **Drag folders from Finder into the list in Settings… → Favorites** to add them. You can also drop them on the menu bar icon (it shows a checkmark when they're added, a star if they already were), but stop on the icon itself: pushing against the top edge of the screen opens Mission Control.
- **Keyboard shortcut** (default ⌃⌥F) pops up the same list at the mouse pointer.
- **Jump to Finder window shortcut** (off by default, set it in **Settings… → General**): sends the Open/Save dialog in front straight to the frontmost Finder window, with no menu.
- **Settings window** — open it from the menu-bar icon → **Settings…** (⌘,), or by opening the app again:
  - **General:** language, launch at login, keyboard shortcut (click the button and press any combination with ⌃, ⌥ or ⌘, or an F key; Delete turns it off)
  - **Sidebar:** on/off, position (automatic / right / left), width, which sections to show, how many recent folders, whether to include Finder's recent folders
  - **Favorites:** add and remove favorite folders
  - **Advanced:** jump speed (choose *Slow* if a dialog sometimes doesn't jump), restore clipboard after jumping, clear history, reset settings
- **20 languages**, chosen in Settings (or follow the system). Arabic, Hebrew and Persian use a right-to-left layout:
  English · 繁體中文 · 简体中文 · 日本語 · 한국어 · ไทย · Filipino · Tiếng Việt · Bahasa Indonesia · Deutsch · Français · Italiano · Español · Português · Русский · हिन्दी · العربية · עברית · فارسی · Türkçe
- Small native app: plain Swift, no dependencies, nothing sent over the network.

## Requirements

- macOS 14 Sonoma or later
- Apple Silicon or Intel Mac

## Install

### Option A — Download

1. Download `Hopsheet.zip` from the [Releases](../../releases) page and unzip it.
2. Move `Hopsheet.app` to your Applications folder and open it.
3. The app is not notarized by Apple, so macOS will block it the first time. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
   Alternatively, run this in Terminal:
   ```
   xattr -dr com.apple.quarantine /Applications/Hopsheet.app
   ```

### Option B — Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```
git clone https://github.com/<your-username>/Hopsheet.git
cd Hopsheet
bash build.sh
```

Then move `Hopsheet.app` to Applications and open it.

## Permissions

Hopsheet asks for two permissions. Both are needed. When one is missing (for example the first launch on a new Mac), a **Permissions** window opens and shows each one with a button that asks for it or opens the right page of System Settings; it updates by itself as you allow them. You can open it again from the menu bar icon → **Permissions…** (marked ⚠️ while something is missing).

| Permission | Where | Why |
|---|---|---|
| **Accessibility** | System Settings → Privacy & Security → Accessibility | To type the folder path into the dialog for you |
| **Automation → Finder** | Asked on first launch (click Allow) | To read which folders are open in Finder (current macOS doesn't expose them through Accessibility) |

**After updating or rebuilding the app**, remove Hopsheet from the Accessibility list with the “−” button and add it again, otherwise the old permission no longer applies.

**Building it yourself and tired of that?** Put a code-signing certificate named `Local Code Signing` in your login keychain (any self-signed one works; it doesn't need to be trusted). `build.sh` signs with it when it's there, so every build keeps the same identity and the permission stays. Use another name with `HOPSHEET_SIGN_IDENTITY="My Cert" bash build.sh`.

To start Hopsheet automatically, turn on **Settings… → General → Launch at login**.

## How it works

- It listens for window events from the frontmost app through the Accessibility API, so the sidebar appears as soon as a dialog opens; a light check runs every 0.5 s as a safety net, and every 0.2 s while the sidebar is showing so it follows the dialog. It checks whether the frontmost window is a file dialog. On current macOS these dialogs run in the system process `openAndSavePanelService`; on older systems it falls back to the Accessibility API.
- Finder's folders are read with a small AppleScript. Hopsheet tries the Accessibility API first, but current Finder windows don't report their folder there. The script runs on a background queue, so a slow Finder doesn't freeze the sidebar.
- To jump, it presses ⇧⌘G (Go to Folder), waits for that field to take focus, puts the path in it directly through the Accessibility API, checks it, and only then presses Return. The clipboard isn't touched. Keys follow your keyboard layout (Dvorak, AZERTY…). For apps whose dialog the Accessibility API can't see, it falls back to pasting the path, then restores your clipboard (can be turned off).
- In the shortcut menu, press 1–9 to pick one of the first nine folders. Hold ⌥ to open a folder in Finder instead (⌥1–⌥9 work too).
- **Recent** also learns folders you pick by hand: after a save or open, if the app's front window now shows a different file (TextEdit, Pages, Preview and other document apps do), that file's folder is added. Temporary and cache folders are skipped. Turn it off in **Settings… → Advanced**.
- Point at the **›** on the right of a sidebar folder (or right-click → **Subfolders**) to browse into it level by level and jump to any subfolder. Folders without subfolders jump on click; others open one more level, with **Jump to “…”** at the top.
- **Start folder per app:** right-click a sidebar folder → **Always Start Here in “App”**. From then on, every Open/Save dialog of that app jumps there as soon as it appears (once per dialog, so you can still browse elsewhere). Manage them in **Settings… → Advanced → Start folders**.
- Right-click a folder in the sidebar to copy its path, or remove it from Recent. A removed folder comes back once you jump to it again, or all at once with **Settings… → Advanced → Show Removed Recent Folders Again**.
- If you pick a folder when no Open/Save dialog is in front, it opens in Finder instead, so no keys are sent to your document.
- Favorites follow their folder when it's renamed or moved (local disks only). Reorder them with the ▲▼ buttons in **Settings… → Favorites**.
- Give a favorite a shorter name with the ✏️ button in Settings or **Rename…** in the sidebar's right-click menu. Only the name shown in Hopsheet changes, not the folder.
- **Export Favorites…** / **Import Favorites…** move your favorites (and their names) to another Mac as a JSON file. Folders inside your home folder are mapped to the other Mac's home folder; folders that don't exist there are skipped and counted.
- Firefox and Thunderbird dialogs, which the Accessibility API can't see, are recognized because the window server shows a window that Accessibility doesn't list; jumps there use the paste method.
- To hide the sidebar in one app, open the menu-bar menu while that app is in front and choose **Hide Sidebar in “App”**. Choose it again to show it there again. **Settings… → Sidebar** lists those apps, and you can remove them there.
- **Click a Finder window to send the dialog there** (Settings… → Advanced, off by default): while a dialog is open, click a Finder window behind it and the dialog jumps to that folder. It reacts only when the mouse is over that Finder window as Finder comes to the front, so switching to Finder with ⌘Tab while the pointer rests on a Finder window counts as a click too.

Source layout: `Sources/main.swift` (app, menu bar, shortcut menu), `Sources/Sidebar.swift` (the sidebar), `Sources/DialogFinder.swift` (finding Open/Save dialogs), `Sources/Folders.swift` (Finder windows, recent folders), `Sources/FinderScript.swift` (background AppleScript), `Sources/Jumper.swift` (jumping, keyboard), `Sources/Watcher.swift` (window events), `Sources/Shortcut.swift` (recordable shortcut), `Sources/Settings.swift` (stored settings, favorites, language, login item), `Sources/SettingsWindow.swift` (the settings window), `Sources/Log.swift`, `Resources/<lang>.lproj` (translations).

Tests: `bash Tests/run.sh` checks favorites (names, renames, export/import), shortcut storage and text chunking. It uses its own settings domain and never touches your Hopsheet settings.

## Troubleshooting

Open a Save dialog, then click the menu-bar icon → **Diagnostics…** → **Copy**. Include that text when you open an issue. It lists the front windows, permissions, your main settings and Hopsheet's log from the last 30 minutes (what each jump did and why one failed). The log never contains folder paths.

## Limitations

- For a Finder window with several tabs, only the visible tab is listed.

## Contributing

Issues and pull requests are welcome. Translations were drafted with AI help, so corrections from native speakers are especially appreciated.

To add a language, copy `Resources/en.lproj` to a new folder named after the language code (for example `Resources/uk.lproj` for Ukrainian), then translate the right-hand side of each line in both `.strings` files. `build.sh` picks up new folders automatically.

## License

[MIT](LICENSE). Some code is adapted from MIT-licensed projects; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
