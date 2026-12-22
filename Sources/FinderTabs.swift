// FinderTabs.swift — 在 Finder 打開資料夾：已經有視窗時開成新的標籤頁
// FinderTabs.swift — opens folders in Finder, as a new tab when a window is already open
//
// Finder 沒有給 AppleScript 用的「新增標籤頁」指令，所以按它選單裡的那一項（⌘T），
// 確認真的多了一個標籤頁，再讓它顯示要去的資料夾。任何一步不成功就照 macOS 預設的方式打開。

import Cocoa

@MainActor
enum FinderTabs {
    private static var last: Task<Void, Never>?

    static func open(_ path: String) {
        guard Store.openInTabs, AXIsProcessTrusted() else { openNormally(path); return }
        // 先確認資料夾還在，不然會留下一個空的標籤頁。睡著的外接硬碟可能要好幾秒才醒，等到有答案為止
        PathCheck.ifFolder(path, limit: .infinity) {
            // 連續打開好幾個時一個一個來，不然分不出哪個標籤頁是誰的
            let previous = last
            last = Task { @MainActor in
                await previous?.value
                if await !openInNewTab(path) { openNormally(path) }
            }
        } otherwise: {
            Log.app.notice("Folder to open in Finder is missing")
            NSSound.beep()
        }
    }

    private static func openNormally(_ path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path, isDirectory: true))
    }

    private static func openInNewTab(_ path: String) async -> Bool {
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else {
            return false
        }
        // 前面的視窗要是一般的 Finder 視窗（不是「簡介」、也沒有縮到 Dock）
        let app = AX.app(finder.processIdentifier)
        guard let main = AX.element(app, kAXMainWindowAttribute), AX.subrole(main) == "AXStandardWindow",
              AX.attribute(main, kAXMinimizedAttribute) as? Bool != true,
              let newTab = newTabMenuItem(app) else { return false }

        // 緊接在按下之前才列出視窗（每個標籤頁對 AppleScript 來說都是一個視窗），
        // 免得把使用者這段時間自己打開的視窗當成新的標籤頁
        let listed = await run("""
            set o to ""
            repeat with i from 1 to count of Finder windows
                set u to ""
                try
                    set u to URL of (target of Finder window i) as text
                end try
                set o to o & (id of Finder window i) & " " & u & linefeed
            end repeat
            return o
            """)
        guard listed.errorNumber == 0 else { return false }
        let windows = parse(listed.text ?? "")
        // 沒有視窗就開新的；已經開著的資料夾，macOS 會直接切過去
        guard !windows.isEmpty, !windows.contains(where: { $0.path == normalized(path) }) else { return false }
        guard await press(newTab) else { return false }

        // 等新的標籤頁出現（編號不在原本的清單裡）才切換資料夾，之後都用編號指定，絕不改到原本的標籤頁。
        // 同時多出好幾個就分不出是哪一個，不要動
        let known = windows.map { String($0.id) }.joined(separator: ", ")
        let result = await run("""
            set known to {\(known)}
            repeat 60 times
                set added to {}
                repeat with i from 1 to count of Finder windows
                    set n to id of Finder window i
                    if known does not contain n then set end of added to n
                end repeat
                if (count of added) > 1 then return "ambiguous"
                if (count of added) = 1 then
                    set n to item 1 of added
                    try
                        set target of Finder window id n to ((POSIX file "\(escaped(path))") as alias)
                    on error
                        close Finder window id n
                        return "no target"
                    end try
                    activate
                    return "ok"
                end if
                delay 0.05
            end repeat
            return "none"
            """)
        if result.text != "ok" {
            Log.app.notice("New Finder tab failed (\(result.text ?? "error", privacy: .public) \(result.errorNumber)); opening normally")
        }
        return result.text == "ok"
    }

    /// 按下選單項目。Finder 很忙時可能很久才回應，所以在背景等，不卡住畫面。
    /// 等到逾時不代表沒按到，所以也算成功，由後面「有沒有多出標籤頁」來判斷
    private static func press(_ item: AXUIElement) async -> Bool {
        nonisolated(unsafe) let item = item
        return await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                AXUIElementSetMessagingTimeout(item, 2)
                let status = AXUIElementPerformAction(item, kAXPressAction as CFString)
                done.resume(returning: status == .success || status == .cannotComplete)
            }
        }
    }

    /// 選單列裡快捷鍵是 ⌘T 的那一項（各種語言都一樣）
    private static func newTabMenuItem(_ app: AXUIElement) -> AXUIElement? {
        guard let bar = AX.element(app, kAXMenuBarAttribute) else { return nil }
        for menu in children(bar).flatMap(children) {
            for item in children(menu)
            where AX.string(item, kAXMenuItemCmdCharAttribute) == "T"
                && AX.attribute(item, kAXMenuItemCmdModifiersAttribute) as? Int == 0 {
                return AX.attribute(item, kAXEnabledAttribute) as? Bool == true ? item : nil
            }
        }
        return nil
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        AX.attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func run(_ body: String) async -> FinderScript.Output {
        let source = "with timeout of 3 seconds\ntell application \"Finder\"\n\(body)\nend tell\nend timeout"
        return await withCheckedContinuation { done in
            FinderScript.runAsync(source) { done.resume(returning: $0) }
        }
    }

    /// 每行是「編號 網址」；沒有網址的（例如「最近項目」）路徑是 nil
    static func parse(_ text: String) -> [(id: Int, path: String?)] {
        text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 1)
            guard let first = parts.first, let id = Int(first) else { return nil }
            let url = parts.count > 1 ? URL(string: String(parts[1])) : nil
            return (id, url.flatMap { $0.isFileURL ? normalized($0.path) : nil })
        }
    }

    static func normalized(_ path: String) -> String {
        path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    static func escaped(_ path: String) -> String {
        path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}
