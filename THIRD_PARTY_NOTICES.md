# Third-party notices

Hopsheet includes code adapted from the following projects.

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

## Ideas and conventions

No code from these projects is included.

- [QuickSwitch](https://github.com/JoyHak/QuickSwitch) (GPL-3.0): selecting a folder in the menu with number keys. Implemented independently.
- [nspasteboard.org](http://nspasteboard.org): convention for marking temporary clipboard contents as transient.
