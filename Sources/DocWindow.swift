// DocWindow.swift — 「使用說明」和「版本更新紀錄」視窗：把簡單的 Markdown 顯示成可捲動的文字
// DocWindow.swift — the User Guide and Version History windows: simple Markdown shown as scrollable text

import AppKit

@MainActor
enum DocWindow {
    private static var windows: [String: NSWindow] = [:]

    /// 目前介面用的語言代碼（例如 zh-Hant、en）
    static var languageCode: String {
        let code = Store.language
        if !code.isEmpty { return code }
        // 選好的語言是一個 xx.lproj 資料夾，名稱就是語言代碼
        let chosen = Localization.bundle.bundleURL
        if chosen.pathExtension == "lproj" { return chosen.deletingPathExtension().lastPathComponent }
        return Bundle.main.preferredLocalizations.first ?? "en"
    }

    /// 使用說明：用介面語言的 Help.md，找不到就用英文
    static func showHelp() {
        let url = Localization.bundle.url(forResource: "Help", withExtension: "md")
            ?? Bundle.main.url(forResource: "Help", withExtension: "md", subdirectory: nil, localization: "en")
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        show(id: "help", title: L("Hopsheet User Guide"), markdown: text)
    }

    /// 版本更新紀錄：中文介面顯示中文那一半，其他語言顯示英文
    static func showChangelog() {
        let url = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        show(id: "changelog", title: L("Version History"),
             markdown: changelogSection(text, chinese: languageCode.hasPrefix("zh")))
    }

    /// 從雙語的 CHANGELOG.md 取出一種語言的部分，並拿掉開頭的說明和連結
    nonisolated static func changelogSection(_ text: String, chinese: Bool) -> String {
        let parts = text.components(separatedBy: "\n---\n")
        let part = chinese && parts.count > 1 ? parts[1] : parts[0]
        let lines = part.components(separatedBy: "\n")
        guard let first = lines.firstIndex(where: { $0.hasPrefix("## ") }) else { return part }
        return lines[first...].joined(separator: "\n")
    }

    private static let defaultSize = NSSize(width: 620, height: 640)

    private static func show(id: String, title: String, markdown: String) {
        if let window = windows[id] {
            window.title = title
            // 關著的時候可能匯入過設定：用存下來的大小（平常存的就是現在的大小，不會變）
            if !window.isVisible, !window.isMiniaturized, !window.setFrameUsingName(window.frameAutosaveName) {
                window.setContentSize(defaultSize)   // 重設過設定：回到預設大小
                window.center()
            }
            (window.contentView as? NSScrollView).flatMap { $0.documentView as? NSTextView }?
                .textStorage?.setAttributedString(render(markdown))
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: defaultSize),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = title
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 420, height: 320)
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        let textView = scroll.documentView as! NSTextView
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 22, height: 18)
        textView.textStorage?.setAttributedString(render(markdown))
        window.contentView = scroll
        window.setFrameAutosaveName("Hopsheet\(id.capitalized)Window")
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }) || window.frame.origin == .zero {
            window.center()
        }
        windows[id] = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// 支援 # 標題、## 小標、- 項目、**粗體**、`程式碼`、[文字](網址)
    static func render(_ markdown: String) -> NSAttributedString {
        let rtl = (NSApp?.userInterfaceLayoutDirection ?? .leftToRight) == .rightToLeft
        let out = NSMutableAttributedString()
        let base = NSFont.systemFont(ofSize: 13)
        func paragraph(indent: CGFloat = 0, before: CGFloat = 0, after: CGFloat = 4) -> NSMutableParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.baseWritingDirection = rtl ? .rightToLeft : .natural
            style.alignment = .natural
            style.paragraphSpacingBefore = before
            style.paragraphSpacing = after
            style.lineSpacing = 2
            if indent > 0 {
                style.headIndent = indent
                style.firstLineHeadIndent = 0
                style.tabStops = [NSTextTab(textAlignment: .natural, location: indent)]
            }
            return style
        }
        for raw in markdown.components(separatedBy: "\n") {
            var line = raw.trimmingCharacters(in: .whitespaces)
            if rtl { line = Localization.isolateShortcuts(line) }
            if line.isEmpty { continue }
            if line.hasPrefix("# ") {
                out.append(inline(String(line.dropFirst(2)), font: .systemFont(ofSize: 22, weight: .bold),
                                  style: paragraph(after: 8)))
            } else if line.hasPrefix("## ") {
                out.append(inline(String(line.dropFirst(3)), font: .systemFont(ofSize: 16, weight: .semibold),
                                  style: paragraph(before: 14, after: 6)))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                out.append(inline("•\t" + line.dropFirst(2), font: base, style: paragraph(indent: 16)))
            } else {
                out.append(inline(line, font: base, style: paragraph()))
            }
        }
        return out
    }

    /// 連結網址：相對路徑（例如 docs/manual/README.md）指向 GitHub 上的檔案
    nonisolated static func link(_ target: String) -> URL? {
        if let url = URL(string: target), url.scheme != nil { return url }
        guard !target.isEmpty, !target.hasPrefix("#") else { return nil }
        let path = target.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? target
        return URL(string: "https://github.com/\(Updater.repository)/blob/main/\(path)")
    }

    /// 一行文字加上換行；處理粗體、程式碼和連結
    private static func inline(_ text: String, font: NSFont, style: NSParagraphStyle) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor,
                                                          .paragraphStyle: style]
        var rest = Substring(text)
        var bold = false
        while !rest.isEmpty {
            if rest.hasPrefix("**") {
                bold.toggle(); rest = rest.dropFirst(2); continue
            }
            if rest.hasPrefix("`"), let end = rest.dropFirst().firstIndex(of: "`") {
                let code = rest[rest.index(after: rest.startIndex)..<end]
                var a = attributes
                a[.font] = NSFont.monospacedSystemFont(ofSize: font.pointSize - 1, weight: .regular)
                a[.backgroundColor] = NSColor.quaternaryLabelColor
                result.append(NSAttributedString(string: String(code), attributes: a))
                rest = rest[rest.index(after: end)...]
                continue
            }
            if rest.hasPrefix("["), let close = rest.firstIndex(of: "]"),
               rest[rest.index(after: close)...].hasPrefix("("),
               let paren = rest[close...].firstIndex(of: ")") {
                let label = rest[rest.index(after: rest.startIndex)..<close]
                let target = rest[rest.index(close, offsetBy: 2)..<paren]
                var a = attributes
                if let url = link(String(target)) { a[.link] = url }
                result.append(NSAttributedString(string: String(label), attributes: a))
                rest = rest[rest.index(after: paren)...]
                continue
            }
            // 一般文字：一直讀到下一個特殊符號
            let next = rest.dropFirst().firstIndex(where: { $0 == "*" || $0 == "`" || $0 == "[" }) ?? rest.endIndex
            var a = attributes
            if bold { a[.font] = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask) }
            result.append(NSAttributedString(string: String(rest[..<next]), attributes: a))
            rest = rest[next...]
        }
        result.append(NSAttributedString(string: "\n", attributes: attributes))
        return result
    }
}
