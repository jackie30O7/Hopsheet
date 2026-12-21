# Contributing to Hopsheet

Thanks for helping! Hopsheet is written by Claude Code and maintained by [Jackie30O7](https://github.com/jackie30O7) (see [AI_DISCLOSURE.md](AI_DISCLOSURE.md)).

## Reporting bugs
Use the [bug report form](https://github.com/jackie30O7/Hopsheet/issues/new?template=bug_report.yml) and paste the text from the menu-bar icon → **Diagnostics…** → **Copy** (open a Save dialog first). It contains no folder paths.

## Suggesting features
Use the [feature request form](https://github.com/jackie30O7/Hopsheet/issues/new?template=feature_request.yml). Say what you are trying to do, not only the button you want.

## Translations
Each language lives in `Resources/<code>.lproj/`. Fix a line by changing the text on the right of `=`. To add a language, copy `Resources/en.lproj` to a new folder named after the language code and translate both `.strings` files; `build.sh` picks it up automatically.

## Code
1. `bash build.sh` builds `Hopsheet.app`; `bash Tests/run.sh` runs the tests. Both need only the Xcode Command Line Tools.
2. Keep changes small and focused, with a short description of what you tested.
3. Don't add dependencies. Don't copy code from GPL-licensed or unlicensed projects; code from permissive licenses (MIT, BSD, Apache) needs a credit in `THIRD_PARTY_NOTICES.md`.
4. By contributing you agree your work is released under the [MIT License](LICENSE).

Please be kind; see [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
