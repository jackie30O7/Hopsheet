// Shortcut.swift — 可以自己錄製的全域快捷鍵
// Shortcut.swift — a user-recorded global keyboard shortcut

import Cocoa
import Carbon

struct Shortcut: Equatable, Codable {
    /// 錄製時按下的實體按鍵
    var keyCode: Int
    /// Carbon 的修飾鍵（controlKey、optionKey、shiftKey、cmdKey）
    var modifiers: Int
    /// 錄製時那個鍵打出的字（小寫）。換鍵盤配置時用它找新的按鍵位置；空白鍵、F 鍵等沒有
    var character: String?

    static let `default` = Shortcut(keyCode: kVK_ANSI_F, modifiers: controlKey | optionKey, character: "f")

    /// 實際要註冊的按鍵：依目前的鍵盤配置找同一個字，找不到才用錄製時的位置
    @MainActor var currentKeyCode: Int {
        // 錄在數字鍵盤上的就留在數字鍵盤，不要搬到上排數字
        if Keys.isKeypad(keyCode) { return keyCode }
        if let first = effectiveCharacter?.first, let code = Keys.findCode(for: first) { return code }
        return keyCode
    }

    /// 存下來的字在目前的鍵盤配置找得到就用它；找不到（例如 3.0.0 在注音輸入法下錄成「ㄔ」）
    /// 就改用這個按鍵在英文配置上的字
    @MainActor private var effectiveCharacter: String? {
        if let character, let first = character.first, Keys.findCode(for: first) != nil { return character }
        return character == nil ? nil : Keys.character(for: keyCode)
    }

    /// 只有 ⌘（或 ⌘⇧）加一個一般按鍵：⌘L、⌘S、⌘⇧T 這類組合幾乎每個 App 都有自己的用途
    var isCommonAppShortcut: Bool {
        let mods = modifiers & (controlKey | optionKey | shiftKey | cmdKey)
        guard mods & cmdKey != 0, mods & (controlKey | optionKey) == 0 else { return false }
        return !Self.functionKeys.contains(keyCode)
    }

    /// 從檔案匯入時檢查：沒有 ⌃⌥⌘ 的一般按鍵不能當全域快捷鍵，不然那個字在每個 App 都打不出來
    var isUsable: Bool {
        // 負數或多出來的位元會讓註冊時的型別轉換當掉
        guard (0..<128).contains(keyCode),
              modifiers & ~(controlKey | optionKey | shiftKey | cmdKey) == 0 else { return false }
        return modifiers & (controlKey | optionKey | cmdKey) != 0 || Self.functionKeys.contains(keyCode)
    }

    @MainActor var label: String {
        var text = ""
        if modifiers & controlKey != 0 { text += "⌃" }
        if modifiers & optionKey != 0 { text += "⌥" }
        if modifiers & shiftKey != 0 { text += "⇧" }
        if modifiers & cmdKey != 0 { text += "⌘" }
        return text + Self.keyName(keyCode, effectiveCharacter)
    }

    private static let names: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Escape: "⎋",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_ForwardDelete: "⌦",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17",
        kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static let functionKeys = Set(functionKeyOrder)
    private static let functionKeyOrder = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]

    /// 選單項目後面顯示用的字：一般按鍵用它打出的字，特殊按鍵用 AppKit 規定的字
    @MainActor private var menuCharacter: String? {
        if let index = Self.functionKeyOrder.firstIndex(of: keyCode) {
            return UnicodeScalar(NSF1FunctionKey + index).map { String(Character($0)) }
        }
        if let code = Self.menuCodes[keyCode] { return UnicodeScalar(code).map { String(Character($0)) } }
        guard let text = effectiveCharacter, text.count == 1 else { return nil }
        return text
    }

    private static let menuCodes: [Int: Int] = [
        kVK_Space: 0x20, kVK_Return: 0x0D, kVK_Tab: 0x09, kVK_Escape: 0x1B,
        kVK_LeftArrow: NSLeftArrowFunctionKey, kVK_RightArrow: NSRightArrowFunctionKey,
        kVK_UpArrow: NSUpArrowFunctionKey, kVK_DownArrow: NSDownArrowFunctionKey,
        kVK_Home: NSHomeFunctionKey, kVK_End: NSEndFunctionKey,
        kVK_PageUp: NSPageUpFunctionKey, kVK_PageDown: NSPageDownFunctionKey, kVK_ForwardDelete: NSDeleteFunctionKey,
    ]

    /// 在選單項目後面顯示快捷鍵；沒有設定就顯示「無」
    @MainActor static func show(_ shortcut: Shortcut?, on item: NSMenuItem) {
        guard let shortcut else {
            item.badge = NSMenuItemBadge(string: L("None"))
            return
        }
        guard let key = shortcut.menuCharacter else {
            item.badge = NSMenuItemBadge(string: shortcut.label)
            return
        }
        var mask: NSEvent.ModifierFlags = []
        if shortcut.modifiers & controlKey != 0 { mask.insert(.control) }
        if shortcut.modifiers & optionKey != 0 { mask.insert(.option) }
        if shortcut.modifiers & shiftKey != 0 { mask.insert(.shift) }
        if shortcut.modifiers & cmdKey != 0 { mask.insert(.command) }
        item.allowsAutomaticKeyEquivalentLocalization = false   // 要和設定裡顯示的一樣
        item.keyEquivalent = key
        item.keyEquivalentModifierMask = mask
    }

    static func keyName(_ keyCode: Int, _ character: String?) -> String {
        if let name = names[keyCode] { return name }
        if let character, !character.isEmpty { return character.uppercased() }
        return "#\(keyCode)"
    }

    /// 從錄製時的按鍵事件建立。沒有 ⌃⌥⌘ 的組合（F 鍵除外）會干擾一般打字，不接受
    @MainActor init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var mods = 0
        if flags.contains(.control) { mods |= controlKey }
        if flags.contains(.option) { mods |= optionKey }
        if flags.contains(.shift) { mods |= shiftKey }
        if flags.contains(.command) { mods |= cmdKey }
        let code = Int(event.keyCode)
        guard mods & (controlKey | optionKey | cmdKey) != 0 || Self.functionKeys.contains(code) else { return nil }
        // 不用事件本身的字：注音等輸入法開著時會是注音符號。改查這個鍵在英文配置上的字
        let typed = Self.names[code] == nil ? Keys.character(for: code) : nil
        self.init(keyCode: code, modifiers: mods, character: typed)
    }

    init(keyCode: Int, modifiers: Int, character: String?) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.character = character
    }

    // MARK: 存到設定裡

    var dictionary: [String: Any] {
        var dict: [String: Any] = ["keyCode": keyCode, "modifiers": modifiers]
        if let character { dict["character"] = character }
        return dict
    }

    init?(dictionary: [String: Any]) {
        guard let code = dictionary["keyCode"] as? Int, let mods = dictionary["modifiers"] as? Int else { return nil }
        self.init(keyCode: code, modifiers: mods, character: dictionary["character"] as? String)
    }

    /// 2.9 以前的設定只存了選單的第幾項
    static func fromLegacyPreset(_ index: Int) -> Shortcut? {
        let both = controlKey | optionKey
        switch index {
        case 0: return nil
        case 2: return Shortcut(keyCode: kVK_ANSI_J, modifiers: both, character: "j")
        case 3: return Shortcut(keyCode: kVK_ANSI_G, modifiers: both, character: "g")
        case 4: return Shortcut(keyCode: kVK_Space, modifiers: both, character: nil)
        default: return .default
        }
    }
}

@MainActor
enum HotKeyStatus {
    /// 叫出資料夾選單的快捷鍵、直接跳到 Finder 視窗的快捷鍵
    static let menuID: UInt32 = 1
    static let finderID: UInt32 = 2
    static let searchID: UInt32 = 3
    /// 最近一次註冊失敗的快捷鍵
    static var failed: Set<UInt32> = []
}

/// 資料夾的固定快捷鍵：⌃⌥1–⌃⌥6 是 Finder 視窗（由前到後），⌃⌥7–⌃⌥9 是最近使用的前三個。
/// 分開編號，Finder 視窗開幾個都不會影響最近使用的按鍵
@MainActor
enum FolderShortcuts {
    static let finderCount = 6
    static let recentCount = 3
    private static let codes = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                                kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
    /// 註冊用的編號：101–109 對應 1–9
    static let firstID: UInt32 = 101
    /// 目前真的有作用的數字（關閉、或和自己設定的快捷鍵相同時就沒有）
    static var active: Set<Int> = []

    static func shortcut(digit: Int) -> Shortcut {
        Shortcut(keyCode: codes[digit - 1], modifiers: controlKey | optionKey, character: String(digit))
    }

    /// 選單裡第 index 個 Finder 視窗／最近使用的資料夾對應的數字
    static func finderDigit(_ index: Int) -> Int? { index < finderCount ? index + 1 : nil }
    static func recentDigit(_ index: Int) -> Int? { index < recentCount ? finderCount + index + 1 : nil }

    /// 按下某個數字時要去的資料夾
    static func folder(digit: Int) -> String? {
        let isFinder = digit <= finderCount
        // Finder 很忙時不用舊的結果，免得跳錯
        let list = isFinder ? Folders.finderWindows(allowStale: false).0 : Folders.recent()
        let index = isFinder ? digit - 1 : digit - finderCount - 1
        return list.indices.contains(index) ? list[index] : nil
    }
}

extension Notification.Name {
    /// 錄製快捷鍵時暫停全域快捷鍵（不然按下舊的組合會跳出選單）；object 是 Bool（true = 暫停）
    static let hopsheetSuspendHotKey = Notification.Name("HopsheetSuspendHotKey")
}

/// 設定裡的快捷鍵按鈕：按一下開始錄製，按下新的組合就存起來。Esc 取消，⌫ 關閉快捷鍵
@MainActor
final class ShortcutRecorder: NSButton {
    var onChange: ((Shortcut?) -> Void)?
    var onRejected: (() -> Void)?
    private var monitor: Any?
    private var shortcut: Shortcut?

    init(_ shortcut: Shortcut?) {
        self.shortcut = shortcut
        super.init(frame: .zero)
        bezelStyle = .rounded
        target = self
        action = #selector(toggleRecording)
        toolTip = L("Click, then press the new shortcut. Esc cancels, Delete turns it off.")
        widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
        updateTitle()
    }

    required init?(coder: NSCoder) { fatalError() }

    func set(_ shortcut: Shortcut?) {
        self.shortcut = shortcut
        updateTitle()
    }

    private var isRecording: Bool { monitor != nil }

    private func updateTitle() {
        title = isRecording ? L("Press a shortcut…") : (shortcut?.label ?? L("Off"))
    }

    @objc private func toggleRecording() {
        isRecording ? stop() : start()
    }

    private func start() {
        NotificationCenter.default.post(name: .hopsheetSuspendHotKey, object: true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            self.handle(event)
            return nil   // 錄製中的按鍵不要再傳給其他地方
        }
        updateTitle()
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        NotificationCenter.default.post(name: .hopsheetSuspendHotKey, object: false)
        updateTitle()
    }

    private func handle(_ event: NSEvent) {
        let plain = event.modifierFlags.intersection([.control, .option, .command, .shift]).isEmpty
        switch Int(event.keyCode) {
        case kVK_Escape where plain:
            stop()
        case kVK_Delete where plain, kVK_ForwardDelete where plain:
            shortcut = nil
            stop()
            onChange?(nil)
        default:
            guard let recorded = Shortcut(event: event) else {
                NSSound.beep()
                onRejected?()
                return   // 繼續等下一個組合
            }
            shortcut = recorded
            stop()
            onChange?(recorded)
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil, isRecording { stop() }
        if let window, let windowObserver {
            NotificationCenter.default.removeObserver(windowObserver, name: nil, object: window)
            self.windowObserver = nil
        }
        super.viewWillMove(toWindow: newWindow)
    }

    private var windowObserver: NSObjectProtocol?

    // 關掉設定視窗、換語言重建視窗、或切到別的 App 時，都結束錄製，
    // 不然全域快捷鍵會一直停用，按鍵也會一直被這個按鈕攔下
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self, self.isRecording { self.stop() }
            }
        }
    }
}
