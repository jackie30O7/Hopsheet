# Hopsheet

<img src="Design/Hopsheet.png" width="96" align="right" alt="Hopsheet icon">

**English** | [繁體中文](README.zh-TW.md)

Hopsheet is a menu bar utility for macOS that adds a folder switcher to Open and Save dialogs. It attaches a sidebar to the dialog with your favorites, recent folders and open Finder windows. Selecting a folder navigates the dialog to it.

[Download](https://github.com/jackie30O7/Hopsheet/releases/latest) | [User Guide](docs/manual/README.md) | [Changelog](CHANGELOG.md) | [Issues](https://github.com/jackie30O7/Hopsheet/issues)

> This project is written and maintained with [Claude Code](https://claude.com/claude-code). See [AI_DISCLOSURE.md](AI_DISCLOSURE.md).

## Features

- Sidebar attached to Open, Save and Download dialogs, with subfolder browsing
- Folder search by name, path, abbreviation or user-defined alias, backed by Spotlight
- Global shortcuts for the folder menu, folder search and individual folders
- Default start folder per application
- Finder toolbar button, and optional opening of folders in Finder tabs
- Import and export of all settings
- VoiceOver support
- Localized in 20 languages, including right-to-left layouts

Hopsheet works with applications that use the standard macOS dialogs, and with Firefox and Thunderbird.

## Requirements

- macOS 14 or later
- Apple silicon or Intel

## Installation

With [Homebrew](https://brew.sh):

```bash
brew install --cask jackie30O7/tap/hopsheet
```

Or manually: download `Hopsheet.dmg` from the [latest release](https://github.com/jackie30O7/Hopsheet/releases/latest) and drag Hopsheet to Applications.

Then:

1. Open Hopsheet. The app is self-signed and not notarized, so macOS blocks the first launch. To allow it, go to **System Settings → Privacy & Security** and click **Open Anyway**.
2. Grant the permissions listed in the setup window.

### Permissions

| Permission | Required | Purpose |
|---|---|---|
| Accessibility | Yes | Detect Open and Save dialogs and enter the folder path |
| Automation (Finder) | Yes | Read the folders shown in Finder windows |

The setup window also offers two optional items: the Finder toolbar button, which restarts Finder once, and opening Hopsheet at login. To reopen it, choose **Permissions…** from the menu bar icon.

## Usage

| Shortcut | Action |
|---|---|
| `⌃⌥F` | Show the folder menu at the pointer. Press `1`–`9` to select a folder, or `F` to search. |
| `⌘1`–`⌘9`, `⌘0` | Go to one of the first ten folders while a dialog is open |
| `⌃⌥1`–`⌃⌥9`, `⌃⌥0` | Same, from any application. Opens the folder in Finder if there is no dialog. |

Folders are numbered in the order shown: favorites, recent folders, Finder windows. The `⌃⌥F` shortcut can be changed in Settings, where shortcuts for folder search and for the front Finder window can also be assigned.

The [User Guide](docs/manual/README.md) covers every feature and is also available from the menu bar icon.

## Building from source

```bash
git clone https://github.com/jackie30O7/Hopsheet.git
cd Hopsheet
bash build.sh        # builds Hopsheet.app
bash Tests/run.sh    # runs the tests
```

Requires the Xcode Command Line Tools with Swift 5.9 or later. There are no third-party dependencies. See [CONTRIBUTING.md](CONTRIBUTING.md) for code signing.

## Privacy

Settings, favorites and history are stored locally. Hopsheet connects to the network only to check for and download updates from GitHub. Automatic update checks are off by default.

## Reporting issues

Open an [issue](https://github.com/jackie30O7/Hopsheet/issues/new/choose) and include the output of **Diagnostics…** from the menu bar icon, captured while a dialog is open. Report security issues as described in [SECURITY.md](SECURITY.md).

## Uninstalling

Use **Settings → Advanced → Uninstall Hopsheet…**. This removes the app, the Finder toolbar button, the login item and, optionally, your settings. If you installed with Homebrew, run `brew uninstall --cask hopsheet` afterwards.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Corrections to translations are welcome, and help is wanted with [testing on other hardware and apps](Tests/UNTESTED.md).

## License

Released under the [MIT License](LICENSE), without warranty of any kind. Third-party code is credited in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Hopsheet is not affiliated with Apple Inc. or Anthropic. macOS and Finder are trademarks of Apple Inc.
