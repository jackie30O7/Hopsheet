// FolderJump — 在 macOS 存檔／開啟視窗旁邊加一條側邊欄，一鍵跳到資料夾
// FolderJump — a sidebar next to macOS Open/Save dialogs: jump to any folder in one click
//
// 功能：
//   • 存檔／開啟視窗出現時，旁邊自動出現側邊欄，跟著視窗移動
//   • 側邊欄三區：Finder 開著的資料夾、最近使用、我的最愛（點一下就跳過去）
//   • 側邊欄任一資料夾按右鍵：加入／移除我的最愛、在 Finder 中打開
//   • 設定視窗：語言、快捷鍵、側邊欄外觀、我的最愛、跳轉速度…（見 Settings.swift、SettingsWindow.swift）
//   • 快捷鍵（預設 ⌃⌥F）與選單列圖示

import Cocoa
import Carbon
import Darwin
import os

/// 系統記錄（可用「主控台」App 或 log show --predicate 'subsystem == "local.folderjump"' 查看）
enum Log {
    static let finderClick = Logger(subsystem: "local.folderjump", category: "finderClick")
    static let jump = Logger(subsystem: "local.folderjump", category: "jump")
}

// MARK: - 全域快捷鍵的 C 回呼（Carbon API 需要 C 函式指標）

enum HotKey {
    static let handler: EventHandlerUPP = { _, _, userData in
        guard let userData = userData else { return OSStatus(eventNotHandledErr) }
        let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
        DispatchQueue.main.async { delegate.showPopupMenu() }
        return noErr
    }
}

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
        let result = parseFinderWindows(FinderScript.runSync(finderWindowsScript))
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
        tell application "Finder"
            if (count of Finder windows) is 0 then return ""
            set w to Finder window 1
            set b to bounds of w
            return ((URL of (target of w)) as text) & linefeed & (item 1 of b) & "," & (item 2 of b) & "," & (item 3 of b) & "," & (item 4 of b)
        end tell
        """
        let output = FinderScript.runSync(source)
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

    /// 最近使用：先放 FolderJump 自己跳過的，再補 Finder 的最近資料夾（可在設定中關閉）
    static func recent() -> [String] {
        let limit = Store.recentLimit
        let sources = Store.history + (Store.includeFinderRecent ? finderRecent() : [])
        var seen = Set<String>()
        var out: [String] = []
        for path in sources {
            guard isFolder(path), seen.insert(path).inserted else { continue }
            out.append(path)
            if out.count >= limit { break }
        }
        return out
    }
}

// 跳轉的程式在 Jumper.swift

// MARK: - 偵測存檔／開啟視窗的位置

@MainActor
enum DialogFinder {
    struct WindowInfo {
        let pid: pid_t
        let owner: String
        let rect: CGRect   // 螢幕座標（左上角為原點）
    }

    private static var serviceCache: [pid_t: Bool] = [:]

    static func processPath(_ pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4096)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(cString: buffer) : ""
    }

    /// 新版 macOS 的存檔視窗跑在系統的 openAndSavePanelService 程序裡
    static func isPanelService(pid: pid_t, owner: String) -> Bool {
        if let cached = serviceCache[pid] { return cached }
        let key = (processPath(pid) + " " + owner).lowercased()
        let result = key.contains("openandsavepanel") || key.contains("open and save panel")
        if serviceCache.count > 300 { serviceCache.removeAll() }
        serviceCache[pid] = result
        return result
    }

    /// 由前到後列出一般層級的視窗（排除 FolderJump 自己與太小的視窗）
    static func frontWindows(max: Int) -> [WindowInfo] {
        let myPid = ProcessInfo.processInfo.processIdentifier
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return [] }
        var out: [WindowInfo] = []
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != myPid,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  rect.width >= 120, rect.height >= 80,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.01 else { continue }
            let owner = info[kCGWindowOwnerName as String] as? String ?? "?"
            out.append(WindowInfo(pid: pid, owner: owner, rect: rect))
            if out.count >= max { break }
        }
        return out
    }

    /// 最前面的視窗是存檔／開啟視窗時，回傳它的位置（Cocoa 座標）
    static func currentDialogFrame() -> NSRect? {
        guard let front = frontWindows(max: 1).first else { return nil }
        if isPanelService(pid: front.pid, owner: front.owner) {
            return toCocoa(front.rect)
        }
        // 舊版 macOS：對話框在 App 自己的程序裡，用輔助使用 API 檢查
        if let frame = accessibilityDialogFrame(pid: front.pid) { return frame }
        // Firefox、Thunderbird 等 Gecko 程式：對話框輔助使用 API 看不到
        return geckoDialogFrame(front)
    }

    // MARK: Gecko（Firefox 系列）的對話框
    // 判斷方式參考 yazi-pick（https://github.com/WANAB3/yazi-pick，MIT，見 THIRD_PARTY_NOTICES.md）：
    // 視窗伺服器看得到的視窗比輔助使用 API 列出的多，多出來的那個就是看不到的對話框。
    // FolderJump 另外限制只對 Gecko 程式、而且最前面的視窗必須是輔助使用 API 列不出來的那一個，避免誤判。

    private static var geckoCache: [pid_t: Bool] = [:]

    static func isGecko(pid: pid_t) -> Bool {
        if let cached = geckoCache[pid] { return cached }
        var result = false
        if let bundle = NSRunningApplication(processIdentifier: pid)?.bundleURL {
            result = FileManager.default.fileExists(atPath: bundle.appendingPathComponent("Contents/MacOS/XUL").path)
        }
        if geckoCache.count > 100 { geckoCache.removeAll() }
        geckoCache[pid] = result
        return result
    }

    private static func geckoDialogFrame(_ front: WindowInfo) -> NSRect? {
        guard front.rect.width >= 300, front.rect.height >= 150,
              isGecko(pid: front.pid), AXIsProcessTrusted() else { return nil }
        let app = AXUIElementCreateApplication(front.pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        guard let windows: [AXUIElement] = attribute(app, kAXWindowsAttribute) else { return nil }
        // 最前面的視窗如果就是輔助使用 API 列得出來的視窗之一，那是一般視窗，不是對話框
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        for window in windows {
            guard let frame = frame(of: window) else { continue }
            let topLeft = CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
            if abs(topLeft.minX - front.rect.minX) < 3, abs(topLeft.minY - front.rect.minY) < 3,
               abs(topLeft.width - front.rect.width) < 3, abs(topLeft.height - front.rect.height) < 3 {
                return nil
            }
        }
        let serverCount = frontWindows(max: 50).filter {
            $0.pid == front.pid && $0.rect.width >= 300 && $0.rect.height >= 150
        }.count
        return serverCount > windows.count ? toCocoa(front.rect) : nil
    }

    private static func accessibilityDialogFrame(pid: pid_t) -> NSRect? {
        guard AXIsProcessTrusted() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        guard let window: AXUIElement = attribute(app, kAXFocusedWindowAttribute) else { return nil }
        var candidates = [window]
        if let children: [AXUIElement] = attribute(window, kAXChildrenAttribute) {
            candidates += children.filter { (attribute($0, kAXRoleAttribute) as String?) == "AXSheet" }
        }
        for element in candidates {
            let identifier: String? = attribute(element, kAXIdentifierAttribute)
            if identifier == "save-panel" || identifier == "open-panel" {
                return frame(of: element)
            }
        }
        return nil
    }

    private static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success,
              let value = value else { return nil }
        return value as? T
    }

    private static func frame(of element: AXUIElement) -> NSRect? {
        var position: CFTypeRef?
        var size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size) == .success,
              let position = position, let size = size,
              CFGetTypeID(position) == AXValueGetTypeID(),
              CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &point)
        AXValueGetValue(size as! AXValue, .cgSize, &dimensions)
        return toCocoa(CGRect(origin: point, size: dimensions))
    }

    /// 螢幕座標（左上原點）→ Cocoa 座標（左下原點）
    static func toCocoa(_ rect: CGRect) -> NSRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// 診斷用：列出最前面幾個視窗與偵測結果
    static func diagnostics() -> String {
        var lines = [L("Frontmost windows (front to back):")]
        for window in frontWindows(max: 5) {
            let exe = (processPath(window.pid) as NSString).lastPathComponent
            let mark = isPanelService(pid: window.pid, owner: window.owner) ? " ✅" + L("dialog service") : ""
            lines.append("• \(window.owner) [\(exe)] \(Int(window.rect.width))×\(Int(window.rect.height))\(mark)")
        }
        if let front = frontWindows(max: 1).first, isGecko(pid: front.pid) {
            let app = AXUIElementCreateApplication(front.pid)
            AXUIElementSetMessagingTimeout(app, 0.1)
            let axCount = (attribute(app, kAXWindowsAttribute) as [AXUIElement]?)?.count ?? -1
            let serverCount = frontWindows(max: 50).filter { $0.pid == front.pid }.count
            lines.append("Gecko: AX \(axCount), window server \(serverCount)")
        }
        lines.append(L("Detection: ") + (currentDialogFrame() == nil ? L("no dialog detected") : L("dialog detected")))
        lines.append(L("Accessibility permission: ") + (AXIsProcessTrusted() ? L("granted") : L("not granted")))
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            lines.append(String(format: L("FolderJump version: %@"), version))
        }
        lines.append("macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        return lines.joined(separator: "\n")
    }
}

// MARK: - 小工具：帶閉包的選單項目

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func run() { handler() }
}

// MARK: - 側邊欄的一列（資料夾）

final class RowView: NSView {
    let path: String
    var onClick: ((String) -> Void)?
    var menuProvider: ((String) -> NSMenu)?
    private var hovering = false { didSet { needsDisplay = true } }

    init(path: String) {
        self.path = path
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 16, height: 16)
        let icon = NSImageView(image: image)
        let name = NSTextField(labelWithString: Store.displayName(for: path))
        name.font = .systemFont(ofSize: 13)
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        toolTip = (path as NSString).abbreviatingWithTildeInPath

        for view in [icon, name] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 24),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            name.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
            name.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // 整列都當成可點的區域，第一下點擊就有效（視窗不必先被啟用）
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick?(path)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = menuProvider?(path) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering else { return }
        NSColor.controlAccentColor.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - 側邊欄視窗：不搶焦點、浮在最上層

final class SidebarPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - 側邊欄控制：偵測對話框、貼齊、更新內容

@MainActor
final class SidebarController: NSObject {
    private let panel = SidebarPanel(contentRect: NSRect(x: 0, y: 0, width: 230, height: 400),
                                     styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
    private let stack = NSStackView()
    private var timer: Timer?
    private var pollInterval: TimeInterval = 0
    private let watcher = FrontAppWatcher()
    /// 側邊欄顯示時每 0.2 秒檢查，好跟著對話框移動；沒顯示時靠事件通知，再加每 0.5 秒的保險檢查
    private static let visibleInterval: TimeInterval = 0.2
    private static let idleInterval: TimeInterval = 0.5
    private var lastFrame = NSRect.zero
    private var lastData: [[String]] = []
    private var finderCache: [String] = []
    private var recentCache: [String] = []
    private var lastFinderRefresh = Date.distantPast
    /// 最近一次看到存檔／開啟視窗的 App 與時間（給「點 Finder 視窗就跳過去」用）
    private var lastDialog: (pid: pid_t, time: Date)?

    private var width: CGFloat { CGFloat(Store.sidebarWidth) }
    private let gap: CGFloat = 8

    override init() {
        super.init()
        buildChrome()
        setPollInterval(Self.idleInterval)
        // 前面的 App 開了新視窗、換焦點時立刻檢查，不必等下一次定時檢查
        watcher.onChange = { [weak self] in self?.tick() }
        watcher.start()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated(_:)),
                                                          name: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: .folderJumpSettingsChanged, object: nil)
    }

    // 設定改變（語言、寬度、區塊…）：下次顯示或現在就重新排版
    @objc private func settingsChanged() {
        lastData = []
        lastFrame = .zero
        // 稍後再重建，避免在使用者正點著側邊欄某一列時把那一列移除
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.panel.isVisible else { return }
            self.refresh(full: true)
        }
    }

    private func buildChrome() {
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 10
        background.layer?.masksToBounds = true
        panel.contentView = background

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        background.addSubview(scroll)

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)

        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: background.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: background.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: background.trailingAnchor),

            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.widthAnchor.constraint(equalTo: clip.widthAnchor),

            stack.topAnchor.constraint(equalTo: document.topAnchor),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor)
        ])
    }

    private func setPollInterval(_ interval: TimeInterval) {
        guard interval != pollInterval else { return }
        pollInterval = interval
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(poll),
                          userInfo: nil, repeats: true)
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func poll() {
        watcher.ensureWatching()
        tick()
    }

    // 檢查最前面是不是存檔視窗、它在哪裡（定時呼叫，也在收到視窗事件時呼叫）
    private func tick() {
        let anySection = Store.showFinderSection || Store.showRecentSection || Store.showFavoritesSection
        let front = NSWorkspace.shared.frontmostApplication
        let hiddenHere = front?.bundleIdentifier.map { Store.sidebarHiddenApps.contains($0) } ?? false
        let wantSidebar = Store.showSidebar && anySection && !hiddenHere
        let found = (wantSidebar || Store.clickFinderToJump) ? DialogFinder.currentDialogFrame() : nil
        if found != nil, let front, front.bundleIdentifier != "com.apple.finder",
           front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            lastDialog = (front.processIdentifier, Date())
        }
        guard wantSidebar, let dialog = found else {
            if panel.isVisible { panel.orderOut(nil) }
            setPollInterval(found != nil ? Self.visibleInterval : Self.idleInterval)
            return
        }
        if !panel.isVisible {
            refresh(full: true)
        } else if Date().timeIntervalSince(lastFinderRefresh) > 3 {
            refresh(full: false)
        }
        place(nextTo: dialog)
        if !panel.isVisible { panel.orderFrontRegardless() }
        setPollInterval(Self.visibleInterval)
    }

    // MARK: 點背景的 Finder 視窗，就讓對話框跳過去

    /// 對話框開著時 Finder 被叫到前面：如果滑鼠就在 Finder 那個視窗上（代表是點了它），
    /// 把焦點還給對話框的 App，再跳到那個視窗的資料夾。
    @objc private func appActivated(_ note: Notification) {
        guard Store.clickFinderToJump,
              let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == "com.apple.finder" else { return }
        guard let last = lastDialog else {
            Log.finderClick.notice("Finder activated, but no dialog was seen recently")
            return
        }
        let age = Date().timeIntervalSince(last.time)
        guard age < 1.5, let dialogApp = NSRunningApplication(processIdentifier: last.pid), !dialogApp.isTerminated else {
            Log.finderClick.notice("Finder activated, dialog seen \(age, format: .fixed(precision: 2)) s ago: too old or app gone")
            return
        }
        lastDialog = nil
        let mouse = NSEvent.mouseLocation
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let point = CGPoint(x: mouse.x, y: primaryHeight - mouse.y)   // 換成左上原點座標
        Log.finderClick.notice("Finder activated after a dialog in pid \(last.pid)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else {
                Log.finderClick.notice("Finder is no longer in front")
                return
            }
            guard let window = Folders.finderFocusedWindow() else {
                Log.finderClick.notice("Could not read Finder's focused window")
                return
            }
            guard window.frame.contains(point) else {
                Log.finderClick.notice("Pointer is not over Finder's front window")
                return
            }
            Log.finderClick.notice("Finder window found under the pointer")
            // macOS 14 起，背景 App 用 activate() 叫別的 App 到前面常會被系統忽略，
            // 所以同時用輔助使用 API 把它設為最前面
            dialogApp.activate(options: [])
            AXUIElementSetAttributeValue(AX.app(last.pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
            Task { @MainActor in
                let deadline = ProcessInfo.processInfo.systemUptime + 1.0 * Store.jumpDelayFactor
                while NSWorkspace.shared.frontmostApplication?.processIdentifier != last.pid {
                    guard ProcessInfo.processInfo.systemUptime < deadline else {
                        Log.finderClick.notice("The dialog's app did not come back to the front")
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
                // 讓對話框重新拿到焦點
                try? await Task.sleep(for: .milliseconds(Int(200 * Store.jumpDelayFactor)))
                Log.finderClick.notice("Dialog's app is in front again; jumping")
                Jumper.go(to: window.path)
            }
        }
    }

    /// full = true 時連「最近使用」也重新讀取
    func refresh(full: Bool) {
        lastFinderRefresh = Date()
        if full {
            recentCache = Store.showRecentSection ? Folders.recent() : []
            Store.repairFavorites()
        }
        if Store.showFinderSection {
            // Finder 的清單在背景讀；先用上一次的結果顯示，讀到新的再更新
            Folders.finderWindowsAsync { [weak self] paths, _ in
                guard let self else { return }
                self.finderCache = Store.showFinderSection ? paths : []
                self.rebuildIfChanged()
            }
        } else {
            finderCache = []
        }
        rebuildIfChanged()
    }

    private func rebuildIfChanged() {
        let data = [finderCache, recentCache, Store.favorites]
        if data != lastData {
            lastData = data
            rebuild(data)
        }
    }

    private func place(nextTo dialog: NSRect) {
        let screen = NSScreen.screens.first { $0.frame.intersects(dialog) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? dialog
        let height = min(max(dialog.height, 260), visible.height)

        // 位置：自動（右邊優先，放不下就放左邊）、固定右邊、固定左邊
        var x: CGFloat
        switch Store.sidebarPosition {
        case 1:
            x = dialog.maxX + gap
        case 2:
            x = dialog.minX - gap - width
        default:
            x = dialog.maxX + gap
            if x + width > visible.maxX { x = dialog.minX - gap - width }
        }
        x = min(max(x, visible.minX), visible.maxX - width)

        var y = dialog.maxY - height   // 上緣對齊對話框
        y = max(y, visible.minY)
        if y + height > visible.maxY { y = visible.maxY - height }

        let frame = NSRect(x: x, y: y, width: width, height: height)
        if frame != lastFrame {
            panel.setFrame(frame, display: true)
            lastFrame = frame
        }
    }

    private func rebuild(_ data: [[String]]) {
        for view in stack.arrangedSubviews { view.removeFromSuperview() }
        let titles = [L("Finder Windows"), L("Recent"), L("Favorites")]
        let emptyTexts = [L("(No open folders)"), L("(No history yet)"), L("(Right-click a folder to add)")]
        let visible = [Store.showFinderSection, Store.showRecentSection, Store.showFavoritesSection]
        for (index, paths) in data.enumerated() where visible[index] {
            if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(10, after: last) }
            stack.addArrangedSubview(header(titles[index]))
            if paths.isEmpty {
                stack.addArrangedSubview(note(emptyTexts[index]))
            }
            for path in paths {
                let row = RowView(path: path)
                row.onClick = { [weak self] path in
                    Jumper.go(to: path)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(full: true) }
                }
                row.menuProvider = { [weak self] path in self?.contextMenu(for: path) ?? NSMenu() }
                stack.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
            }
        }
    }

    private func header(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12)
        label.textColor = .tertiaryLabelColor
        return label
    }

    private func contextMenu(for path: String) -> NSMenu {
        let menu = NSMenu()
        let isFavorite = Store.favorites.contains(path)
        menu.addItem(ClosureMenuItem(title: isFavorite ? L("Remove from Favorites") : L("Add to Favorites")) {
            Store.toggleFavorite(path)   // 會發出設定變更通知，側邊欄隨後自動重建
        })
        if isFavorite {
            menu.addItem(ClosureMenuItem(title: L("Rename…")) {
                // 等選單關閉後再跳出視窗
                DispatchQueue.main.async { FavoriteRenamer.prompt(for: path) }
            })
        }
        menu.addItem(ClosureMenuItem(title: L("Show in Finder")) {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        })
        return menu
    }
}

// MARK: - App 主體：選單列圖示、快捷鍵

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandlerInstalled = false
    private var registeredHotKey: HotKeyPreset?
    private var targetApp: NSRunningApplication?   // 存檔視窗所屬的 App
    private var sidebar: SidebarController!
    private var settingsWindow: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Localization.apply()   // 套用設定中選的語言

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let img = NSImage(systemSymbolName: "folder", accessibilityDescription: "FolderJump") {
            statusItem.button?.image = img
        } else {
            statusItem.button?.title = "📂"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        registerHotKey()
        sidebar = SidebarController()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: .folderJumpSettingsChanged, object: nil)
        // 換了鍵盤配置（例如切到 Dvorak）時，快捷鍵跟著換到對應的按鍵
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(inputSourceChanged),
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil)

        // 第一次開啟時，請系統跳出「輔助使用」授權提示
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)

        // 啟動時先問一次 Finder，讓「控制 Finder」的授權視窗在選單外跳出來
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            _ = Folders.finderWindows()
        }
    }

    // 再次打開 App（例如在「應用程式」裡雙擊）時，顯示設定視窗
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    @objc private func settingsChanged() {
        if registeredHotKey != HotKeyPreset.current { registerHotKey() }
    }

    @objc private func inputSourceChanged() {
        registerHotKey()
    }

    func openSettings() {
        if settingsWindow == nil { settingsWindow = SettingsWindowController() }
        settingsWindow?.show()
    }

    // MARK: 快捷鍵（在設定中可以換或關閉）

    private func registerHotKey() {
        if !hotKeyHandlerInstalled {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                     eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), HotKey.handler, 1, &spec,
                                Unmanaged.passUnretained(self).toOpaque(), nil)
            hotKeyHandlerInstalled = true
        }
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        let preset = HotKeyPreset.current
        registeredHotKey = preset
        guard let ansiCode = preset.keyCode else { return }
        // 依目前的鍵盤配置找字母鍵（Dvorak、AZERTY 等也按得到同一個字母）
        let keyCode = preset.letter.map { Keys.code(for: $0) } ?? ansiCode
        let id = EventHotKeyID(signature: OSType(0x464A4D50), id: 1) // "FJMP"
        RegisterEventHotKey(UInt32(keyCode), UInt32(controlKey | optionKey), id,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    // 按快捷鍵：在滑鼠位置跳出資料夾清單
    func showPopupMenu() {
        targetApp = currentFrontApp()
        let menu = NSMenu()
        addFolderItems(to: menu)
        // 前 9 個資料夾可以直接按 1–9 選
        let folders = menu.items.filter { $0.representedObject is String }
        for (index, item) in folders.prefix(9).enumerated() {
            item.keyEquivalent = String(index + 1)
            item.keyEquivalentModifierMask = []
        }
        NSApp.activate(ignoringOtherApps: true)
        let picked = menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        if !picked { targetApp?.activate(options: []) }  // 取消就把焦點還回去
    }

    // 點選單列圖示：每次打開都重新整理
    func menuNeedsUpdate(_ menu: NSMenu) {
        targetApp = currentFrontApp()
        menu.removeAllItems()
        addFolderItems(to: menu)
        menu.addItem(.separator())

        let toggle = ClosureMenuItem(title: L("Show Sidebar Next to Save Dialogs")) {
            Store.showSidebar.toggle()
            Store.changed()
        }
        toggle.state = Store.showSidebar ? .on : .off
        menu.addItem(toggle)
        // 在目前這個 App 隱藏側邊欄（快捷鍵和選單列清單照常可用）
        if let app = targetApp, let bundleID = app.bundleIdentifier {
            let name = app.localizedName ?? bundleID
            let hide = ClosureMenuItem(title: String(format: L("Hide Sidebar in “%@”"), name)) {
                Store.toggleSidebarHidden(bundleID)
            }
            hide.state = Store.sidebarHiddenApps.contains(bundleID) ? .on : .off
            menu.addItem(hide)
        }
        let settings = ClosureMenuItem(title: L("Settings…")) { [weak self] in self?.openSettings() }
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(ClosureMenuItem(title: L("Diagnostics…")) { [weak self] in self?.showDiagnostics() })

        menu.addItem(.separator())
        let preset = HotKeyPreset.current
        if preset != .off {
            let hint = NSMenuItem(title: String(format: L("Shortcut: %@"), preset.label),
                                  action: nil, keyEquivalent: "")
            hint.isEnabled = false
            menu.addItem(hint)
        }
        menu.addItem(NSMenuItem(title: L("Quit FolderJump"),
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func currentFrontApp() -> NSRunningApplication? {
        let app = NSWorkspace.shared.frontmostApplication
        return app?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : app
    }

    // MARK: 選單裡的資料夾清單

    private func addFolderItems(to menu: NSMenu) {
        let (finder, errorText) = Folders.finderWindows()
        if let errorText = errorText {
            let err = NSMenuItem(title: "⚠️ " + String(format: L("Can't read Finder: %@"), errorText), action: nil, keyEquivalent: "")
            err.isEnabled = false
            menu.addItem(err)
            menu.addItem(ClosureMenuItem(title: L("Open Automation Settings…")) {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                    NSWorkspace.shared.open(url)
                }
            })
        } else {
            addSection(L("Finder Windows"), finder, to: menu)
        }
        addSection(L("Recent"), Folders.recent(), to: menu)
        Store.repairFavorites()
        addSection(L("Favorites"), Store.favorites, to: menu)
    }

    private func addSection(_ title: String, _ paths: [String], to menu: NSMenu) {
        guard !paths.isEmpty else { return }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for path in paths {
            let name = Store.displayName(for: path)
            let shortPath = (path as NSString).abbreviatingWithTildeInPath
            let item = NSMenuItem(title: name, action: #selector(pick(_:)), keyEquivalent: "")
            let attributed = NSMutableAttributedString(string: name)
            attributed.append(NSAttributedString(string: "   \(shortPath)", attributes: [
                .foregroundColor: NSColor.secondaryLabelColor,
                .font: NSFont.menuFont(ofSize: 11)
            ]))
            item.attributedTitle = attributed
            item.target = self
            item.representedObject = path
            item.toolTip = path
            let icon = NSWorkspace.shared.icon(forFile: path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
        }
    }

    @objc private func pick(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        targetApp?.activate(options: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { Jumper.go(to: path) }
    }

    // MARK: 診斷

    private func showDiagnostics() {
        let text = DialogFinder.diagnostics()   // 先抓資料，再跳出視窗
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("FolderJump Diagnostics")
        alert.informativeText = text
        alert.addButton(withTitle: L("Copy"))
        alert.addButton(withTitle: L("Close"))
        if alert.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
    }
}

// 程式進入點：明確在主執行緒上建立 App
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // 只出現在選單列，不佔 Dock
    withExtendedLifetime(delegate) {
        app.run()
    }
}
