<p align="center"><img src="Design/Hopsheet.png" width="128" alt="Hopsheet icon"></p>

# Hopsheet

**English** · [繁體中文](README.zh-TW.md)

> **Built and maintained by [Claude Code](https://claude.com/claude-code)** (Anthropic's AI coding tool). All code, icons, translations and documentation were written by Claude Code; [Jackie30O7](https://github.com/jackie30O7) came up with the idea, directed the work and tested every version on a real Mac. See [AI_DISCLOSURE.md](AI_DISCLOSURE.md).

**Jump to any folder in macOS Open and Save dialogs with one click.** Hopsheet is a free, open-source menu-bar app that adds a sidebar next to every Open, Save and Download dialog: click a Finder window, a recent folder or a favorite, and the dialog goes straight there — no more digging through folders. It is a free alternative to the folder-switching part of Default Folder X. *(Formerly FolderJump.)*

[Website](https://jackie30o7.github.io/Hopsheet/) · [Download](https://github.com/jackie30O7/Hopsheet/releases/latest) · [Report a bug](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml) · [Changelog](CHANGELOG.md)

## Features

- **Search Folders** — type part of a folder name to find it in Finder windows, Recent, Favorites or anywhere Spotlight knows about, then press Enter to jump there (press F in the shortcut menu). Give folders **aliases** (⌘E in the search window, or Settings → Aliases) and typing an alias lists that folder near the top (right after favorites).
- **Sidebar that follows the dialog** — appears beside any Open/Save/Download dialog and moves with it.
  - **Favorites** — folders you pin yourself (drop folders on the menu bar icon or the Favorites list in Settings; rename and reorder them)
  - **Recent** — folders you jumped to, saved to or opened from, plus Finder's recent folders
  - **Finder Windows** — every folder open in Finder
- **Browse subfolders** by pointing at the **›** next to a folder.
- **Keyboard shortcut** (default ⌃⌥F) pops up the same list at the pointer; 1–9 pick a folder, ⌥ opens it in Finder instead. ⌘1–⌘3 jump straight to your first three favorites, ⌘4–⌘6 to the three most recent folders and ⌘7–⌘9 to the three frontmost Finder windows. ⌘ and a number works while an Open or Save dialog is in front. Anywhere else, use ⌃⌥ and the same number.
- **Opens folders as Finder tabs** — when a Finder window is already open, folders open there as a new tab (optional).
- **Start folder per app** — e.g. always start Safari's downloads in one folder.
- **Click a Finder window** while a dialog is open to send the dialog there (optional).
- **Finder toolbar button** — add the current folder to Favorites, copy its path, or jump to a recent or favorite folder.
- **Works with Firefox and Thunderbird** dialogs too.
- **Setup window** on first launch that walks through each permission.
- **Updates from GitHub Releases** — Check for Updates… in the menu, or an optional automatic check at most once a day (off by default).
- **Move to another Mac** — export and import all settings, favorites and aliases in one file.
- **VoiceOver support** — sidebar folders are buttons VoiceOver can read and press, and Search Folders reads the selected result.
- **20 languages**, with right-to-left layout for Arabic, Hebrew and Persian.
- **User Guide and Version History** in the menu bar menu: every feature explained in your language ([read it online](docs/manual/README.md)), and what changed in each version.
- Plain Swift, no dependencies.

## Who it's for

Anyone on a Mac who saves, uploads or opens files in one folder after another — downloads, screenshots, project folders, reports — and is tired of clicking through folders in every Save dialog. If the folder you want is already open in Finder, Hopsheet gets the dialog there in one click.

## Hopsheet compared

| | Hopsheet | macOS built-in | Default Folder X |
|---|---|---|---|
| Price | Free, open source (MIT) | Included | Paid, commercial |
| Jump the dialog to a folder open in Finder | ✅ one click | Drag the folder into the dialog | ✅ |
| Recent folders and favorites next to every dialog | ✅ | Sidebar favorites only | ✅ |
| Search folders by name, aliases, Spotlight | ✅ | ⌘⇧G needs the full path | ✅ |
| Start folder per app | ✅ | — | ✅ |
| File previews, tags and other file tools | — | — | ✅ |

Hopsheet focuses on getting to the right folder fast. If you also need file previews, tagging and the other tools Default Folder X offers, that app is the better fit.

## FAQ

**How do I make the macOS Save dialog go to the folder I have open in Finder?**
Install Hopsheet. A sidebar appears next to the Save dialog listing your open Finder windows; click one and the dialog jumps there. You can also press a shortcut, or click the Finder window itself.

**Is there a free alternative to Default Folder X?**
Hopsheet is a free, open-source alternative for its folder-switching features: Finder windows, recent folders, favorites, a folder search and start folders per app, in every Open and Save dialog.

**How do I quickly switch folders in an Open or Save dialog on a Mac?**
With Hopsheet: click a folder in its sidebar, press ⌃⌥F and pick one with 1–9, or press F and type part of the folder's name.

**Which apps does it work with?**
Apps that use the standard macOS Open and Save dialogs (Safari, Chrome, Mail, Preview, Pages, Xcode and most others), plus Firefox and Thunderbird.

**Does it work on Apple silicon and Intel Macs?**
Yes. One app runs natively on both, on macOS 14 Sonoma or later. Every change is built and tested on both kinds of Mac.

**Is it safe? What does it access?**
It needs Accessibility (to see the dialog and enter the folder) and Automation for Finder (to read which folders Finder shows). Everything stays on your Mac; it only contacts GitHub when you check for updates; automatic checks are off by default. The source code is public.

**Does it work with Chinese, Japanese or other input methods and keyboards?**
Yes. Shortcuts and menu keys work with any input method or keyboard layout, and the app and its guide are available in 20 languages.

## Requirements

macOS 14 Sonoma or later, Apple Silicon or Intel.

## Install

### Download

1. Download `Hopsheet.dmg` from [Releases](https://github.com/jackie30O7/Hopsheet/releases/latest), open it and drag `Hopsheet` onto the Applications shortcut. (`Hopsheet.zip` holds the same app; Hopsheet's own updater uses it.)
2. Hopsheet is not notarized by Apple (it is signed with a self-signed certificate), so macOS blocks it the first time. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. The setup window opens in the middle of the screen. Work through it from top to bottom.

### Build from source

```bash
git clone https://github.com/jackie30O7/Hopsheet.git
cd Hopsheet
bash build.sh
```

You don't need to install anything first. `build.sh` checks for everything it needs (macOS 14+, Apple's Command Line Tools, Swift 5.9+). If something is missing, a window explains it and offers to install it, and the build continues by itself once it's ready. (If `git` itself isn't there yet, macOS offers the Command Line Tools as soon as you run `git clone`; or [download the source as a zip](https://github.com/jackie30O7/Hopsheet/archive/refs/heads/main.zip).)

`bash Tests/run.sh` runs the automated tests. Maintainers publish a release with `bash release.sh "English notes" "繁體中文說明"`; it also checks the signing certificate, the GitHub CLI and its sign-in, and that every commit is pushed.

## Permissions

| # | Item | | Why |
|---|---|---|---|
| 1 | **Accessibility** | Required | To see Open/Save dialogs and type the folder path into them |
| 2 | **Automation → Finder** | Required | To read which folders your Finder windows show |
| 3 | **Finder toolbar button** | Optional | Adds the toolbar button; Finder restarts once, only when you click it |
| 4 | **Open at login** | Optional | Starts Hopsheet in the menu bar when you log in |

Reopen the setup window any time from the menu-bar icon → **Permissions…**.

If you build Hopsheet yourself, macOS treats every new build as a new app unless it is signed with the same certificate. Put a code-signing certificate named `Local Code Signing` in your login keychain (a self-signed one is fine) and `build.sh` uses it, so permissions survive rebuilds. Use another name with `HOPSHEET_SIGN_IDENTITY="My Cert" bash build.sh`.

## Privacy

- Hopsheet keeps its settings, favorites and history on your Mac.
- The only network requests are for updates: Hopsheet asks `api.github.com` for the latest Hopsheet release (at most once a day if automatic checking is on, or when you click **Check Now**), and only if you click **Install and Relaunch** does it download the new version from `github.com`. Nothing about you or your files is sent. Turn automatic checks off in **Settings… → General → Updates**.
- Logs never contain folder paths.

## Reporting bugs

1. Open a Save dialog, then click the menu-bar icon → **Diagnostics…** → **Copy**.
2. Click the menu-bar icon → **Report a Bug…** (or [open an issue](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml)) and paste it in.

Ideas are welcome too: [request a feature](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml). For security issues, see [SECURITY.md](SECURITY.md).

## Uninstall

**Settings… → Advanced → Uninstall Hopsheet…** removes the Finder toolbar button, the login item and helper files (and, if you tick the box, your settings), then moves Hopsheet to the Trash.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Translations were written by AI, so corrections from native speakers are especially welcome.

## Disclaimer

- Hopsheet is provided **"as is", without warranty of any kind**, as stated in the [MIT License](LICENSE). Use it at your own risk; the authors are not liable for any damage or data loss.
- Hopsheet was written by an AI tool. It was tested by hand, but it may still contain bugs that nobody noticed. Read [AI_DISCLOSURE.md](AI_DISCLOSURE.md).
- Hopsheet sends keystrokes to the app in front and restarts Finder when you add the toolbar button. Save your work and let Finder finish any copy first.
- Hopsheet is an independent project. It is not affiliated with, endorsed or sponsored by Apple, Anthropic or St. Clair Software. macOS and Finder are trademarks of Apple Inc.; Claude and Claude Code are trademarks of Anthropic; Default Folder X is a product of St. Clair Software.

## License

[MIT](LICENSE). Some code is adapted from MIT-licensed projects; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
