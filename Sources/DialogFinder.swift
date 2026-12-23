// DialogFinder.swift — 找出最前面的存檔／開啟視窗與它的位置
// DialogFinder.swift — finds the frontmost Open/Save dialog and its frame

import Cocoa
import Darwin

// MARK: - 偵測存檔／開啟視窗的位置

@MainActor
enum DialogFinder {
    struct WindowInfo {
        let pid: pid_t
        let owner: String
        let rect: CGRect   // 螢幕座標（左上角為原點）
        let number: CGWindowID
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

    /// 由前到後列出一般層級的視窗（排除 Hopsheet 自己與太小的視窗）
    static func frontWindows(max: Int) -> [WindowInfo] {
        let myPid = ProcessInfo.processInfo.processIdentifier
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return [] }
        var out: [WindowInfo] = []
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != myPid,
                  let number = info[kCGWindowNumber as String] as? CGWindowID,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  rect.width >= 120, rect.height >= 80,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.01 else { continue }
            let owner = info[kCGWindowOwnerName as String] as? String ?? "?"
            out.append(WindowInfo(pid: pid, owner: owner, rect: rect, number: number))
            if out.count >= max { break }
        }
        return out
    }

    /// app（最前面的 App）是不是正開著存檔／開啟視窗。
    /// 點桌面讓 Finder 變成最前面、或 Hopsheet 自己的視窗在前面時，別的 App 的對話框仍可能是最上層的視窗，
    /// 但按鍵送不到它那裡，所以不算
    static func hasDialog(_ app: NSRunningApplication?) -> Bool {
        // 剛跳轉完，「前往資料夾」小視窗還沒收起來：對話框只是被蓋住，還在
        if Jumper.isCoveringDialog(of: app) { return true }
        guard let dialog = currentDialog() else { return false }
        return owns(app, dialog)
    }

    static func owns(_ app: NSRunningApplication?, _ dialog: Dialog) -> Bool {
        guard let app, app.bundleIdentifier != "com.apple.finder",
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return false }
        return dialog.pid == nil || dialog.pid == app.processIdentifier
    }

    /// 可不可以對 app 送出模擬按鍵（全選、貼上、Enter）。比 hasDialog 嚴格：
    /// 系統程序裡的對話框看不出是誰的，所以 app 一定要有視窗，而且沒有任何視窗浮在對話框上面
    /// （例如置頂的便條紙），不然按鍵會蓋掉使用者在那個視窗裡打的字
    static func canType(into app: NSRunningApplication?) -> Bool {
        guard let app, let dialog = currentDialog(), owns(app, dialog) else { return false }
        if dialog.pid != nil { return true }
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return false }
        for info in list {
            // Dock 層級以上是選單列圖示、選單這類，不是打字的地方
            guard let layer = info[kCGWindowLayer as String] as? Int, layer < Int(CGWindowLevelForKey(.dockWindow)),
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t else { continue }
            if pid == app.processIdentifier { return layer == 0 }   // 由前到後，第一個就是它最上面的視窗
        }
        return false
    }

    struct Dialog {
        let frame: NSRect   // Cocoa 座標
        let pid: pid_t?     // 對話框在哪個 App 的程序裡；在系統的程序裡時是 nil
        let number: CGWindowID
    }

    /// 這個視窗還在螢幕上嗎（被別的視窗蓋住也算）
    static func isOnScreen(_ number: CGWindowID) -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        return list?.contains { $0[kCGWindowNumber as String] as? CGWindowID == number } ?? false
    }

    /// 最前面的視窗是存檔／開啟視窗時，回傳它的位置（Cocoa 座標）
    static func currentDialogFrame() -> NSRect? { currentDialog()?.frame }

    static func currentDialog() -> Dialog? {
        guard let front = frontWindows(max: 1).first else { return nil }
        if isPanelService(pid: front.pid, owner: front.owner) {
            return Dialog(frame: toCocoa(front.rect), pid: nil, number: front.number)
        }
        // 舊版 macOS：對話框在 App 自己的程序裡，用輔助使用 API 檢查
        if let frame = accessibilityDialogFrame(pid: front.pid) { return Dialog(frame: frame, pid: front.pid, number: front.number) }
        // Firefox、Thunderbird 等 Gecko 程式：對話框輔助使用 API 看不到
        return geckoDialogFrame(front).map { Dialog(frame: $0, pid: front.pid, number: front.number) }
    }

    // MARK: Gecko（Firefox 系列）的對話框
    // 判斷方式參考 yazi-pick（https://github.com/WANAB3/yazi-pick，MIT，見 THIRD_PARTY_NOTICES.md）：
    // 視窗伺服器看得到的視窗比輔助使用 API 列出的多，多出來的那個就是看不到的對話框。
    // Hopsheet 另外限制只對 Gecko 程式、而且最前面的視窗必須是輔助使用 API 列不出來的那一個，避免誤判。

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
              isGecko(pid: front.pid), AXIsProcessTrusted(), AX.shouldAsk(front.pid) else { return nil }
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

    static func accessibilityDialogFrame(pid: pid_t) -> NSRect? {
        guard AXIsProcessTrusted(), AX.shouldAsk(pid) else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        var focused: CFTypeRef?
        guard AX.note(AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused), from: pid),
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let window = focused as! AXUIElement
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
        let automation: String
        switch Permissions.automation(askIfNeeded: false) {
        case .granted: automation = L("Allowed")
        case .denied: automation = L("Not allowed")
        case .notAsked: automation = L("Not allowed yet")
        case .finderNotRunning: automation = L("Finder isn't running")
        }
        lines.append(L("Automation → Finder") + ": " + automation)
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            lines.append(String(format: L("Hopsheet version: %@"), version))
        }
        lines.append("macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        return lines.joined(separator: "\n")
    }
}
