# Third-party notices / 第三方授權聲明

Hopsheet includes code adapted from the following projects.
Hopsheet 部分程式碼改寫自以下專案。

## right-folder

- Source: https://github.com/stanczykwyatt/right-folder
- Used in: `Sources/Jumper.swift` (Go to Folder field via Accessibility, keyboard-layout lookup,
  Unicode typing, Return guard), `Sources/Watcher.swift` (front-app Accessibility notifications),
  `Folders.finderWindowsViaAccessibility()` in `Sources/Folders.swift`, and `FavoriteBookmarks` in `Sources/Settings.swift`.

```
MIT License

Copyright (c) 2026 stanczykwyatt

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## yazi-pick

- Source: https://github.com/WANAB3/yazi-pick
- Used in: `DialogFinder.geckoDialogFrame()` in `Sources/DialogFinder.swift` (detecting dialogs that the
  Accessibility API can't see by comparing window-server and Accessibility window counts).

```
MIT License

Copyright (c) 2026 WANAB3

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Ideas only / 只參考想法（沒有使用程式碼）

- Number keys to pick a folder in the menu: idea from QuickSwitch
  (https://github.com/JoyHak/QuickSwitch, GPL-3.0). Implemented independently; no code copied.
- Marking temporary clipboard contents as transient follows the public convention at http://nspasteboard.org.
