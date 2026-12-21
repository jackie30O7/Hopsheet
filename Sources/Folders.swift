// Folders.swift — 資料夾來源：Finder 視窗、最近使用
// Folders.swift — folder sources: Finder windows and recent folders

import Cocoa
import os

// MARK: - 資料夾來源

@MainActor
enum Folders {
    static func isFolder(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    /// Finder 每個視窗目前顯示的資料夾，由前到後。
    /// 先用輔助使用 API 讀視窗的「文件」屬性（快、不需要「自動化」權限）；
    /// 讀不到時才改用 AppleScript。做法參考 right-folder 的 FinderFolders.swift（MIT，見 THIRD_PARTY_NOTICES.md）。
    static func finderWindows() -> ([String], String?) {
        let viaAX = finderWindowsViaAccessibility()
        if !viaAX.isEmpty { return (viaAX, nil) }
        // 剛讀過（例如側邊欄在背景讀完）就直接用，打開選單不必再等 Finder
        if let cached = lastFinderResult, Date().timeIntervalSince(cached.time) < 1.5 {
            return (cached.paths, cached.error)
        }
        // Finder 很忙時最多等 0.6 秒；等不到就先用上一次讀到的，晚到的結果存起來給下次用
        guard let output = FinderScript.run(finderWindowsScript, waitAtMost: 0.6, late: { output in
            let result = parseFinderWindows(output)
            lastFinderResult = (result.0, result.1, Date())
        }) else {
            Log.app.notice("Finder is busy; using the last known Finder windows")
            return (lastFinderResult?.paths ?? [], nil)
        }
        let result = parseFinderWindows(output)
        lastFinderResult = (result.0, result.1, Date())
        return result
    }

    /// 同上，但 AppleScript 在背景執行，不會讓畫面卡住；完成後在主執行緒呼叫 done
    static func finderWindowsAsync(_ done: @escaping @MainActor ([String], String?) -> Void) {
        let viaAX = finderWindowsViaAccessibility()
        if !viaAX.isEmpty { done(viaAX, nil); return }
        // 上一次還沒回來（Finder 很忙）就不要再排隊
        guard !asyncInFlight else { return }
        asyncInFlight = true
        FinderScript.runAsync(finderWindowsScript) { output in
            asyncInFlight = false
            let result = parseFinderWindows(output)
            lastFinderResult = (result.0, result.1, Date())
            done(result.0, result.1)
        }
    }

    private static var lastFinderResult: (paths: [String], error: String?, time: Date)?
    private static var asyncInFlight = false

    /// 新版 Finder 的視窗不提供 AXDocument。發現讀不到後，10 分鐘內不再白試
    private static var axFinderUnsupportedUntil = Date.distantPast

    static func finderWindowsViaAccessibility() -> [String] {
        guard Date() >= axFinderUnsupportedUntil, AXIsProcessTrusted(),
              let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first,
              let windows = AX.attribute(AX.app(finder.processIdentifier), kAXWindowsAttribute) as? [AXUIElement]
        else { return [] }
        var seen = Set<String>()
        var paths: [String] = []
        for window in windows {
            // 桌面也算一個視窗，但不是會想跳過去的資料夾
            guard AX.role(window) == "AXWindow",
                  let document = AX.string(window, kAXDocumentAttribute),
                  let url = URL(string: document), url.isFileURL else { continue }
            let path = url.path
            if isFolder(path), seen.insert(path).inserted { paths.append(path) }
        }
        let normalWindows = windows.filter { AX.role($0) == "AXWindow" }
        if paths.isEmpty, !normalWindows.isEmpty,
           !normalWindows.contains(where: { AX.string($0, kAXDocumentAttribute) != nil }) {
            axFinderUnsupportedUntil = Date().addingTimeInterval(600)
        }
        return paths
    }

    /// Finder 最前面的視窗：顯示的資料夾與位置（左上原點座標）。
    /// 先用輔助使用 API；讀不到時改用 AppleScript（需要「自動化 → Finder」權限）。
    static func finderFocusedWindow() -> (path: String, frame: CGRect)? {
        if let viaAX = finderFocusedWindowViaAccessibility() { return viaAX }
        return finderFrontWindowViaAppleScript()
    }

    private static func finderFocusedWindowViaAccessibility() -> (path: String, frame: CGRect)? {
        guard Date() >= axFinderUnsupportedUntil, AXIsProcessTrusted(),
              let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else {
            return nil
        }
        guard let window = AX.element(AX.app(finder.processIdentifier), kAXFocusedWindowAttribute) else {
            Log.finderClick.notice("AX: Finder has no readable focused window")
            return nil
        }
        let role = AX.role(window) ?? "nil"
        guard role == "AXWindow" else {
            Log.finderClick.notice("AX: focused window role is \(role, privacy: .public)")
            return nil
        }
        guard let document = AX.string(window, kAXDocumentAttribute) else {
            Log.finderClick.notice("AX: focused window has no AXDocument")
            return nil
        }
        guard let url = URL(string: document), url.isFileURL, isFolder(url.path) else {
            Log.finderClick.notice("AX: AXDocument is not a folder URL")
            return nil
        }
        guard let frame = AX.frame(window) else {
            Log.finderClick.notice("AX: focused window has no frame")
            return nil
        }
        return (url.path, frame)
    }

    private static func finderFrontWindowViaAppleScript() -> (path: String, frame: CGRect)? {
        let source = """
        with timeout of 3 seconds
            tell application "Finder"
                if (count of Finder windows) is 0 then return ""
                set w to Finder window 1
                set b to bounds of w
                return ((URL of (target of w)) as text) & linefeed & (item 1 of b) & "," & (item 2 of b) & "," & (item 3 of b) & "," & (item 4 of b)
            end tell
        end timeout
        """
        guard let output = FinderScript.run(source, waitAtMost: 1.0) else {
            Log.finderClick.notice("AppleScript: Finder is busy")
            return nil
        }
        if output.errorNumber != 0 {
            Log.finderClick.notice("AppleScript: Finder front window failed (\(output.errorNumber))")
            return nil
        }
        let lines = (output.text ?? "").split(separator: "\n").map(String.init)
        guard lines.count == 2, let url = URL(string: lines[0]), url.isFileURL, isFolder(url.path) else {
            Log.finderClick.notice("AppleScript: Finder front window is not a folder")
            return nil
        }
        let numbers = lines[1].split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard numbers.count == 4 else {
            Log.finderClick.notice("AppleScript: could not parse window bounds")
            return nil
        }
        let frame = CGRect(x: numbers[0], y: numbers[1], width: numbers[2] - numbers[0], height: numbers[3] - numbers[1])
        return (url.path, frame)
    }

    /// 用 AppleScript 問 Finder 目前每個視窗的路徑（每個視窗取目前顯示的分頁）
    // 第一行回傳視窗數，之後每行是 file:// 網址，或 ERR: 開頭的錯誤
    private static let finderWindowsScript = """
    set out to {}
    -- Finder 卡住（例如網路磁碟沒回應）時最多等 3 秒，不要讓 Hopsheet 跟著卡住
    with timeout of 3 seconds
        tell application "Finder"
            set n to count of Finder windows
            repeat with i from 1 to n
                try
                    set end of out to (URL of (target of Finder window i)) as text
                on error e
                    set end of out to "ERR:" & e
                end try
            end repeat
        end tell
    end timeout
    set AppleScript's text item delimiters to linefeed
    return (n as text) & linefeed & (out as text)
    """

    private static func parseFinderWindows(_ output: FinderScript.Output) -> ([String], String?) {
        if output.errorNumber != 0 {
            let num = output.errorNumber
            if num == -1743 { return ([], L("No permission to control Finder (-1743)")) }
            let msg = output.errorMessage ?? L("Unknown error")
            return ([], "\(msg) (\(num))")
        }
        let lines = (output.text ?? "").split(separator: "\n").map(String.init)
        let windowCount = lines.first ?? "?"
        var seen = Set<String>()
        var paths: [String] = []
        var errors: [String] = []
        for line in lines.dropFirst() {
            if line.hasPrefix("ERR:") {
                errors.append(String(line.dropFirst(4)))
            } else if let url = URL(string: line), url.isFileURL {
                let path = url.path
                if seen.insert(path).inserted { paths.append(path) }
            } else if !line.isEmpty {
                errors.append(String(format: L("Could not parse: %@"), line))
            }
        }
        if paths.isEmpty && !errors.isEmpty {
            return ([], String(format: L("Finder windows: %@, error: %@"), windowCount, errors[0]))
        }
        return (paths, nil)
    }

    /// Finder「前往 → 最近使用的檔案夾」的清單
    static func finderRecent() -> [String] {
        guard let items = CFPreferencesCopyAppValue("FXRecentFolders" as CFString,
                                                    "com.apple.finder" as CFString) as? [[String: Any]] else {
            return []
        }
        var result: [String] = []
        for item in items {
            guard let data = item["file-bookmark"] as? Data else { continue }
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data,
                                  options: [.withoutUI, .withoutMounting],
                                  relativeTo: nil,
                                  bookmarkDataIsStale: &stale) {
                result.append(url.path)
            }
        }
        return result
    }

    /// 最近使用：先放 Hopsheet 自己跳過的，再補 Finder 的最近資料夾（可在設定中關閉）
    /// 某個 App 前面那份文件的路徑（文件型 App 會在視窗上標出它開著的檔案）
    static func frontDocument(of pid: pid_t) -> String? {
        let app = AX.app(pid)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let window = AX.element(app, attribute),
               let document = AX.string(window, kAXDocumentAttribute),
               let url = URL(string: document), url.isFileURL {
                return url.path
            }
        }
        return nil
    }

    /// 存檔或開啟之後要記進「最近使用」的資料夾；暫存、快取這類位置不算
    static func folderToLearn(fromDocument path: String) -> String? {
        let folder = (path as NSString).deletingLastPathComponent
        let home = NSHomeDirectory()
        let skipped = ["/private/var/", "/var/", "/tmp/", "/private/tmp/",
                       home + "/Library/Caches/", home + "/Library/Containers/", home + "/.Trash"]
        guard isFolder(folder), !skipped.contains(where: { (folder + "/").hasPrefix($0) }) else { return nil }
        return folder
    }

    static func recent() -> [String] {
        let limit = Store.recentLimit
        let sources = Store.history + (Store.includeFinderRecent ? finderRecent() : [])
        var seen = Set(Store.hiddenRecent)
        var out: [String] = []
        for path in sources {
            guard PathCheck.isFolder(path), seen.insert(path).inserted else { continue }
            out.append(path)
            if out.count >= limit { break }
        }
        return out
    }
}

/// 檢查資料夾是否存在，但不讓斷線的網路磁碟卡住畫面：/Volumes 底下的路徑在背景檢查，
/// 主執行緒先用上次的結果（還沒檢查過就先當作存在）
@MainActor
enum PathCheck {
    private static var cache: [String: (exists: Bool, time: Date)] = [:]
    private static var pending = Set<String>()
    private static let queue = DispatchQueue(label: "app.hopsheet.pathcheck", qos: .utility)

    nonisolated static func isSlowPath(_ path: String) -> Bool {
        path.hasPrefix("/Volumes/") || path.hasPrefix("/Network/")
    }

    static func isFolder(_ path: String) -> Bool {
        guard isSlowPath(path) else { return Folders.isFolder(path) }
        if let hit = cache[path], Date().timeIntervalSince(hit.time) < 30 { return hit.exists }
        if pending.insert(path).inserted {
            queue.async {
                var isDir: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        pending.remove(path)
                        cache[path] = (exists, Date())
                    }
                }
            }
        }
        return cache[path]?.exists ?? true
    }

    static func exists(_ path: String) -> Bool {
        guard isSlowPath(path) else { return FileManager.default.fileExists(atPath: path) }
        return isFolder(path)
    }
}

// 跳轉的程式在 Jumper.swift
