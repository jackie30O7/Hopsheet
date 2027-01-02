// Folders.swift — 資料夾來源：Finder 視窗、最近使用
// Folders.swift — folder sources: Finder windows and recent folders

import Cocoa
import UniformTypeIdentifiers
import os

// MARK: - 資料夾來源

@MainActor
enum Folders {
    static func isFolder(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    /// 在網路磁碟上？只查系統已經知道的掛載清單，不碰磁碟本身，伺服器斷線也不會卡住
    nonisolated static func isOnNetworkVolume(_ path: String) -> Bool {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return false }
        let blank: statfs = .init()
        var mounts = Array(repeating: blank, count: Int(count) + 4)
        let filled = getfsstat(&mounts, Int32(mounts.count * MemoryLayout<statfs>.stride), MNT_NOWAIT)
        guard filled > 0 else { return false }
        var best = 0
        var network = false
        for var mount in mounts.prefix(Int(filled)) {
            let point = withUnsafeBytes(of: &mount.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            guard point.count >= best, point == "/" || path == point || path.hasPrefix(point + "/") else { continue }
            best = point.count
            network = mount.f_flags & UInt32(MNT_LOCAL) == 0
        }
        return network
    }

    /// 圖示和名稱：網路磁碟上的不去讀磁碟，用一般的資料夾圖示和路徑的最後一段
    static func icon(for path: String) -> NSImage {
        if isOnNetworkVolume(path) { return NSWorkspace.shared.icon(for: .folder) }
        guard PathCheck.isSlowPath(path) else { return NSWorkspace.shared.icon(forFile: path) }
        // 呼叫的人會改圖示大小，所以給複本，不要改到存著的那一份
        let icon = slowIcons.value(for: path)?.copy() as? NSImage
        return icon ?? NSWorkspace.shared.icon(for: .folder)
    }

    nonisolated static func displayName(for path: String) -> String {
        if isOnNetworkVolume(path) { return (path as NSString).lastPathComponent }
        guard PathCheck.isSlowPath(path) else { return FileManager.default.displayName(atPath: path) }
        return slowNames.value(for: path) ?? (path as NSString).lastPathComponent
    }

    // 外接硬碟睡著時，讀名稱和圖示要等它醒來
    nonisolated private static let slowNames = SlowRead<String> { FileManager.default.displayName(atPath: $0) }
    nonisolated private static let slowIcons = SlowRead<NSImage> { NSWorkspace.shared.icon(forFile: $0) }

    /// Finder 每個視窗目前顯示的資料夾，由前到後。
    /// 先用輔助使用 API 讀視窗的「文件」屬性（快、不需要「自動化」權限）；
    /// 讀不到時才改用 AppleScript。做法參考 right-folder 的 FinderFolders.swift（MIT，見 THIRD_PARTY_NOTICES.md）。
    /// allowStale = false：會直接拿最前面的視窗來用時，不能用舊的結果，否則可能跳到或存到錯的資料夾
    static func finderWindows(allowStale: Bool = true) -> ([String], String?) {
        let viaAX = finderWindowsViaAccessibility()
        if !viaAX.isEmpty { return (viaAX, nil) }
        // 剛讀過（例如側邊欄在背景讀完）就直接用，打開選單不必再等 Finder
        if allowStale, let cached = lastFinderResult, Date().timeIntervalSince(cached.time) < 1.5 {
            return (cached.paths, cached.error)
        }
        // Finder 很忙時最多等 0.6 秒；等不到就先用上一次讀到的，晚到的結果存起來給下次用
        guard let output = FinderScript.run(finderWindowsScript, waitAtMost: allowStale ? 0.6 : 1.0, late: { output in
            let result = parseFinderWindows(output)
            lastFinderResult = (result.0, result.1, Date())
        }) else {
            guard allowStale else {
                Log.app.notice("Finder is busy; its front window is unknown")
                return ([], nil)
            }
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
            // 網路磁碟斷線時，直接檢查會卡住畫面
            if PathCheck.isFolder(path), seen.insert(path).inserted { paths.append(path) }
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
        guard let url = URL(string: document), url.isFileURL, PathCheck.isFolder(url.path) else {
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
        guard lines.count == 2, let path = folderPath(lines[0]), PathCheck.isFolder(path) else {
            Log.finderClick.notice("AppleScript: Finder front window is not a folder")
            return nil
        }
        let numbers = lines[1].split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard numbers.count == 4 else {
            Log.finderClick.notice("AppleScript: could not parse window bounds")
            return nil
        }
        let frame = CGRect(x: numbers[0], y: numbers[1], width: numbers[2] - numbers[0], height: numbers[3] - numbers[1])
        return (path, frame)
    }

    /// 用 AppleScript 問 Finder 目前每個視窗的路徑（每個視窗取目前顯示的分頁）
    // 第一行回傳視窗數，之後每行是 file:// 網址，或 ERR: 開頭的錯誤
    // 先一次問全部的視窗：逐一問的話，每個視窗都要等 Finder 回應一次，開越多越慢。
    // 出錯、或數量和視窗數不一樣（有的視窗沒有對應的資料夾）時才逐一問，順序才不會對錯
    static let finderWindowsScript = """
    set out to {}
    set asked to false
    -- Finder 卡住（例如網路磁碟沒回應）時最多等 3 秒，不要讓 Hopsheet 跟著卡住
    with timeout of 3 seconds
        tell application "Finder"
            set n to count of Finder windows
            try
                set out to URL of target of every Finder window
                set asked to (class of out is list) and ((count of out) is n)
            end try
            if not asked then
                set out to {}
                repeat with i from 1 to n
                    try
                        set end of out to (URL of (target of Finder window i)) as text
                    on error e
                        set end of out to "ERR:" & e
                    end try
                end repeat
            end if
        end tell
    end timeout
    set AppleScript's text item delimiters to linefeed
    return (n as text) & linefeed & (out as text)
    """

    static func parseFinderWindows(_ output: FinderScript.Output) -> ([String], String?) {
        if output.errorNumber != 0 {
            let num = output.errorNumber
            if num == -1743 { return ([], L("No permission to control Finder (-1743)")) }
            let msg = output.errorMessage ?? L("Unknown error")
            return ([], "\(msg) (\(num))")
        }
        var seen = Set<String>()
        let paths = finderWindowLines(output).compactMap(folderPath).filter { seen.insert($0).inserted }
        return (paths, nil)
    }

    /// 每個 Finder 視窗一行，由前到後（第一行是視窗數，去掉）
    private static func finderWindowLines(_ output: FinderScript.Output) -> [String] {
        (output.text ?? "").split(separator: "\n").dropFirst().map(String.init)
    }

    /// 「最近項目」、AirDrop、搜尋結果、網路這些視窗沒有對應的資料夾：不是錯誤，略過就好
    private static func folderPath(_ line: String) -> String? {
        guard !line.hasPrefix("ERR:"), let url = URL(string: line), url.isFileURL,
              !["cannedsearch", "savedsearch"].contains(url.pathExtension.lowercased()) else { return nil }
        return url.path
    }

    /// 最前面那個 Finder 視窗的資料夾。它沒有對應的資料夾時回傳 nil，
    /// 不可以拿後面視窗的來用，否則會跳到或存到使用者沒在看的資料夾
    static func finderFrontFolder() -> String? {
        if !finderWindowsViaAccessibility().isEmpty {
            guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first,
                  let windows = AX.attribute(AX.app(finder.processIdentifier), kAXWindowsAttribute) as? [AXUIElement],
                  let front = windows.first(where: { AX.role($0) == "AXWindow" }) else { return nil }
            return AX.string(front, kAXDocumentAttribute).flatMap(folderPath)
        }
        guard let output = FinderScript.run(finderWindowsScript, waitAtMost: 1.0) else { return nil }
        return frontFolder(in: output)
    }

    static func frontFolder(in output: FinderScript.Output) -> String? {
        guard output.errorNumber == 0 else { return nil }
        return finderWindowLines(output).first.flatMap(folderPath)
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

    /// 最前面的 App；Finder 和 Hopsheet 自己不算
    static var currentApp: String? {
        let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        return id == "com.apple.finder" || id == Bundle.main.bundleIdentifier ? nil : id
    }

    /// 存檔或開啟之後要記進「最近使用」的資料夾；暫存、快取這類位置不算
    static func folderToLearn(fromDocument path: String) -> String? {
        let folder = (path as NSString).deletingLastPathComponent
        let home = NSHomeDirectory()
        let skipped = ["/private/var/", "/var/", "/tmp/", "/private/tmp/",
                       home + "/Library/Caches/", home + "/Library/Containers/", home + "/.Trash"]
        guard PathCheck.isFolder(folder), !skipped.contains(where: { (folder + "/").hasPrefix($0) }) else { return nil }
        return folder
    }

    /// app：目前是哪個 App（bundle ID）；設定打開時，它用過的資料夾排前面
    static func recent() -> [String] { recent(for: currentApp) }

    static func recent(for app: String?) -> [String] {
        let limit = Store.recentLimit
        let own = Store.recentPerApp ? app.map(Store.recentFolders(of:)) ?? [] : []
        let sources = own + Store.history + (Store.includeFinderRecent ? finderRecent() : [])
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

    /// 確定這個資料夾在（剛建立、或剛重新檢查過）
    static func markPresent(_ path: String) {
        if isSlowPath(path) { cache[path] = (true, Date()) }
    }

    /// 有磁碟接上或拔掉：之前的結果不能用了
    static func volumesChanged() { cache.removeAll() }

    /// 確認過真的在才呼叫 then，不在就呼叫 otherwise。外接硬碟和網路磁碟在背景檢查；超過 limit 秒才有答案就算不在
    static func ifFolder(_ path: String, limit: TimeInterval = 2, then: @escaping @MainActor () -> Void,
                         otherwise: @escaping @MainActor () -> Void = {}) {
        guard isSlowPath(path) else {
            if Folders.isFolder(path) { then() } else { otherwise() }
            return
        }
        let start = Date()
        DispatchQueue.global(qos: .userInitiated).async {
            var isDir: ObjCBool = false
            let found = FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
                && Date().timeIntervalSince(start) < limit
            DispatchQueue.main.async { MainActor.assumeIsolated { found ? then() : otherwise() } }
        }
    }

    static func exists(_ path: String) -> Bool {
        guard isSlowPath(path) else { return FileManager.default.fileExists(atPath: path) }
        return isFolder(path)
    }
}

/// 讀外接硬碟上的資料，但最多只等一下子。讀過的先用上次的結果，過一陣子在背景更新；
/// 某個磁碟沒回應時，在它回應之前都不再等它，側邊欄有好幾列時才不會一列一列地等
final class SlowRead<T>: @unchecked Sendable {
    private let lock = NSLock()
    private let read: @Sendable (String) -> T
    private let patience: Double
    private var cache: [String: (value: T, time: Date)] = [:]
    private var pending = Set<String>()
    private var stuck = Set<String>()

    init(patience: Double = 0.1, _ read: @escaping @Sendable (String) -> T) {
        self.patience = patience
        self.read = read
    }

    /// nil：還沒讀到
    func value(for path: String) -> T? {
        let volume = path.split(separator: "/").prefix(2).joined(separator: "/")
        lock.lock()
        let hit = cache[path]
        let fresh = hit.map { Date().timeIntervalSince($0.time) < 30 } ?? false
        guard !fresh, !stuck.contains(volume), pending.insert(path).inserted else {
            lock.unlock()
            return hit?.value
        }
        lock.unlock()

        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let value = read(path)
            lock.lock()
            if cache.count > 500 { cache.removeAll() }
            cache[path] = (value, Date())
            pending.remove(path)
            stuck.remove(volume)
            lock.unlock()
            done.signal()
        }
        if let hit { return hit.value }
        _ = done.wait(timeout: .now() + patience)
        lock.lock()
        defer { lock.unlock() }
        if cache[path] == nil { stuck.insert(volume) }
        return cache[path]?.value
    }
}

// 跳轉的程式在 Jumper.swift
