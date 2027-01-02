// Jumper.swift — 讓存檔／開啟視窗跳到某個資料夾
// Jumper.swift — sends an Open/Save dialog to a folder
//
// 精準跳轉的做法（用輔助使用 API 直接填入「前往資料夾」欄位、確認後才按 Enter、
// 依鍵盤配置找按鍵、以 Unicode 文字輸入）改寫自 right-folder：
//   https://github.com/stanczykwyatt/right-folder
//   Copyright (c) 2026 stanczykwyatt — MIT License（全文見 THIRD_PARTY_NOTICES.md）
// 參考的原始檔：Sources/FolderCore/GoTo.swift、Sources/FolderCore/Jumper.swift、
//               Sources/RightFolder/Navigator.swift、Sources/RightFolder/AX.swift
// 調整：併成單一檔案、找不到對話框時退回 Hopsheet 原本的剪貼簿做法、套用 Hopsheet 的跳轉速度設定。

import Cocoa
import Carbon

// MARK: - 輔助使用 API 小工具

@MainActor
enum AX {
    /// 等待其他 App 回應的上限；App 當掉時不會拖住 Hopsheet
    static let timeout: Float = 0.3

    /// 啟動時呼叫一次。沒有個別設定上限的元素（例如視窗裡的子視窗）也套用，不然會用系統預設的 1.5 秒以上
    static func limitWaiting() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), timeout)
    }

    // MARK: 沒有回應的 App
    // 定時檢查每 0.5 秒就會問一次最前面的 App；它當掉時每次都要等到逾時，選單和快捷鍵會跟著卡。
    // 所以逾時一次後，隔 1 秒再問

    private static var askAgainAt: [pid_t: TimeInterval] = [:]

    static func shouldAsk(_ pid: pid_t) -> Bool {
        guard let time = askAgainAt[pid] else { return true }
        guard ProcessInfo.processInfo.systemUptime >= time else { return false }
        askAgainAt[pid] = nil
        return true
    }

    /// 記下問這個 App 的結果；回傳 false 代表它沒有回應
    @discardableResult
    static func note(_ error: AXError, from pid: pid_t) -> Bool {
        guard error == .cannotComplete else { return true }
        if askAgainAt.count > 100 { askAgainAt.removeAll() }
        askAgainAt[pid] = ProcessInfo.processInfo.systemUptime + 1
        return false
    }

    static func app(_ pid: pid_t) -> AXUIElement {
        let element = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(element, timeout)
        return element
    }

    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        AXUIElementSetMessagingTimeout(element, timeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    static func role(_ element: AXUIElement) -> String? { string(element, kAXRoleAttribute) }
    static func subrole(_ element: AXUIElement) -> String? { string(element, kAXSubroleAttribute) }

    /// 視窗的位置與大小（輔助使用 API 的座標：以主螢幕左上角為原點）
    static func frame(_ element: AXUIElement) -> CGRect? {
        guard let position = attribute(element, kAXPositionAttribute), let size = attribute(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: point, size: extent)
    }

    static func setValue(_ text: String, in element: AXUIElement) -> Bool {
        AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, text as CFString) == .success
    }

    /// 在游標處插入文字（取代選取的文字），不經過鍵盤事件
    static func insertText(_ text: String, in element: AXUIElement) -> Bool {
        AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString) == .success
    }

    static func selectAll(in element: AXUIElement, atLeast length: Int) {
        var range = CFRange(location: 0, length: string(element, kAXValueAttribute)?.utf16.count ?? length)
        guard let value = AXValueCreate(.cfRange, &range) else { return }
        AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value)
    }

    /// 由下往上列出祖先元素（不含自己）
    static func ancestors(of element: AXUIElement, limit: Int = 24) -> [AXUIElement] {
        var out: [AXUIElement] = []
        var current = element
        for _ in 0..<limit {
            guard let parent = AX.element(current, kAXParentAttribute) else { break }
            if role(parent) == "AXApplication" { break }
            out.append(parent)
            current = parent
        }
        return out
    }
}

// MARK: - 鍵盤：依目前的鍵盤配置找按鍵、送出按鍵與文字

@MainActor
enum Keys {
    private static let source = CGEventSource(stateID: .privateState)

    /// 美式鍵盤的按鍵代碼：目前的配置打不出這個字母時使用（例如俄文、希伯來文配置）
    private static let ansi: [Character: Int] = [
        "a": kVK_ANSI_A, "f": kVK_ANSI_F, "g": kVK_ANSI_G, "j": kVK_ANSI_J, "v": kVK_ANSI_V
    ]

    /// 找出在目前鍵盤配置上打出某個字母的按鍵。
    /// command = true 時看「按住 ⌘」打出的字，像「Dvorak – QWERTY ⌘」這種配置兩者不同。
    static func code(for letter: Character, command: Bool = false) -> Int {
        findCode(for: letter, command: command) ?? ansi[Character(String(letter).lowercased())] ?? kVK_ANSI_G
    }

    /// 同上，但找不到就回傳 nil
    /// 不算數字鍵盤（numpad）：法文 AZERTY、捷克文等配置上排數字鍵不按 Shift 打不出數字，
    /// 只有數字鍵盤打得出「1」，但筆電沒有數字鍵盤
    static func findCode(for character: Character, command: Bool = false, table given: [UInt16: String]? = nil) -> Int? {
        let wanted = String(character).lowercased()
        let table = given ?? layoutTable(command: command)
        return table.filter({ $0.value.lowercased() == wanted && !isKeypad(Int($0.key)) }).keys.min().map(Int.init)
    }

    /// 數字鍵盤上的按鍵（0–9、小數點、運算符號、Enter、Clear）
    static func isKeypad(_ code: Int) -> Bool {
        [65, 67, 69, 71, 75, 76, 78, 81, 82, 83, 84, 85, 86, 87, 88, 89, 91, 92].contains(code)
    }

    /// 每個按鍵在目前配置下打出什麼字
    /// 某個按鍵在目前（英文字母）鍵盤配置上打出的字，小寫。打不出可見字元時回傳 nil
    /// command = true：看「按住 ⌘」時打出的字（例如「Dvorak – QWERTY ⌘」按住 ⌘ 會變回 QWERTY）
    static func character(for keyCode: Int, command: Bool = false) -> String? {
        guard let text = layoutTable(command: command)[UInt16(keyCode)]?.lowercased(), text.count == 1,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0)
                  && !CharacterSet.whitespaces.contains($0) }) else { return nil }
        return text
    }

    /// 某個按鍵在「現在正在用」的配置上打出的字（注音會是「ㄅ」、俄文會是「а」、法文 AZERTY 的 1 會是「&」）。
    /// 選單裡不按修飾鍵的快捷鍵（1–9、F）要用這個字才對得上
    static func typedCharacter(for keyCode: Int) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else { return nil }
        let text = translate(source, command: false)[UInt16(keyCode)]
        guard let text, text.count == 1,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0)
                  && !CharacterSet.whitespaces.contains($0) }) else { return nil }
        return text
    }

    /// 美式鍵盤上 1–9 和英文字母的按鍵代碼（找不到時用）
    static func ansiCode(for character: Character) -> Int? {
        let digits: [Character: Int] = ["1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4, "5": kVK_ANSI_5,
                                        "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9, "0": kVK_ANSI_0]
        let letters: [Character: Int] = ["a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
                                         "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
                                         "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
                                         "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
                                         "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y, "z": kVK_ANSI_Z]
        return digits[character] ?? letters[Character(String(character).lowercased())]
    }

    /// 選單裡不按 ⌘ 的快捷鍵（1–9、F、⌥1–⌥9）在注音、俄文、阿拉伯文、法文 AZERTY 等配置下對不上，
    /// 因為按下去的字是「ㄅ」「а」「&」。替每個這種項目加一個看不到、但快捷鍵照樣有效的分身，
    /// 用這個鍵在目前配置上真正打出的字；選單上顯示的還是 1、F
    @MainActor static func addLayoutEquivalents(to menu: NSMenu, typed typedFor: @MainActor (Int) -> String? = typedCharacter(for:)) {
        for item in menu.items where !item.isHidden && item.keyEquivalent.count == 1 {
            let mask = item.keyEquivalentModifierMask
            guard mask.isEmpty || mask == .option, let latin = item.keyEquivalent.first,
                  let code = findCode(for: latin) ?? ansiCode(for: latin),
                  let typed = typedFor(code), typed != item.keyEquivalent else { continue }
            let twin = ClosureMenuItem(title: item.title) { [weak item] in
                guard let item, let action = item.action else { return }
                NSApp.sendAction(action, to: item.target, from: item)
            }
            twin.keyEquivalent = typed
            twin.keyEquivalentModifierMask = mask
            twin.isHidden = true
            twin.allowsKeyEquivalentWhenHidden = true
            menu.addItem(twin)
        }
    }

    /// 用「能打英文字母」的鍵盤配置：注音、倉頡、日文這類輸入法開著時，
    /// 拿到的是底下的 ABC／Dvorak 等配置，而不是注音符號
    private static func layoutTable(command: Bool) -> [UInt16: String] {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
                ?? TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) != nil else { return [:] }
        return translate(source, command: command)
    }

    /// 某個鍵盤配置上每個按鍵打出的字
    private static func translate(_ source: TISInputSource, command: Bool) -> [UInt16: String] {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return [:] }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var table: [UInt16: String] = [:]
        data.withUnsafeBytes { raw in
            guard let layout = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
            let modifiers = command ? UInt32(cmdKey >> 8) & 0xFF : 0
            for code in UInt16(0)..<128 {
                var deadKeys: UInt32 = 0
                var length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), modifiers,
                                            UInt32(LMGetKbdType()), OptionBits(1 << kUCKeyTranslateNoDeadKeysBit),
                                            &deadKeys, chars.count, &length, &chars)
                if status == noErr, length > 0 {
                    table[code] = String(utf16CodeUnits: chars, count: length)
                }
            }
        }
        return table
    }

    /// 按一個鍵。用獨立的事件來源，使用者還按著的 ⌃⌥ 不會混進來。
    static func press(_ keyCode: Int, _ flags: CGEventFlags, text: String = "") {
        let units = Array(text.utf16)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: isDown) else { continue }
            event.flags = flags
            if !units.isEmpty {
                units.withUnsafeBufferPointer {
                    event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: $0.baseAddress)
                }
            }
            event.post(tap: .cghidEventTap)
        }
    }

    /// 以文字（不是按鍵位置）輸入，跟鍵盤配置、輸入法無關。每次最多 16 個 UTF-16 單位，不切斷任何字元。
    static func type(_ text: String) {
        for piece in chunks(text) {
            let units = Array(piece.utf16)
            for isDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: isDown) else { continue }
                event.flags = []
                units.withUnsafeBufferPointer {
                    event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: $0.baseAddress)
                }
                event.post(tap: .cghidEventTap)
            }
        }
    }

    static func chunks(_ text: String, size: Int = 16) -> [String] {
        var pieces: [String] = []
        var piece = ""
        for character in text {
            if !piece.isEmpty, piece.utf16.count + character.utf16.count > size {
                pieces.append(piece)
                piece = ""
            }
            piece.append(character)
        }
        if !piece.isEmpty { pieces.append(piece) }
        return pieces
    }
}

// MARK: - 跳轉

@MainActor
enum Jumper {
    /// 讓最前面 App 的存檔／開啟視窗跳到 path。
    /// 先用精準做法；這個 App 的對話框輔助使用 API 看不到時（例如部分 Firefox、Java 程式），
    /// 改用 Hopsheet 原本的剪貼簿做法。
    /// dialogOnly：只在對話框還在時才有意義的跳轉（例如跳轉途中又選的下一個）。
    /// hasDialog 在跳轉後 1 秒內會一律當作對話框還在，所以真的要跳時才發現它關了，就取消，不要跳出 Finder
    static func go(to path: String, dialogOnly: Bool = false) {
        guard AXIsProcessTrusted() else {
            showPermissionAlert()
            return
        }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        // 資料夾不在了（刪掉、硬碟沒接上）：不要對對話框送出一串按鍵。外接硬碟還沒檢查完時先當作在
        guard PathCheck.exists(path) else {
            // 外接硬碟的結果是先前記下的，可能剛剛才重新建立：再確認一次，真的不在才放棄
            if PathCheck.isSlowPath(path) {
                PathCheck.ifFolder(path) {
                    PathCheck.markPresent(path)
                    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else { return }
                    go(to: path, dialogOnly: dialogOnly)
                } otherwise: { NSSound.beep() }
                return
            }
            Log.jump.notice("The folder is missing; nothing typed")
            NSSound.beep()
            return
        }
        // 連點兩下時不要同時跑兩次：第二次的 Return 可能直接按到「儲存」
        guard !isJumping, ProcessInfo.processInfo.systemUptime >= busyUntil else {
            // 選了另一個資料夾：等這次結束再接著跳，以最後選的為準。同一個就是連點兩下，不用再跳
            if path != currentPath {
                Log.jump.notice("Another folder was chosen during a jump; going there next")
                next = (path, app.processIdentifier)
                if !isJumping { runNext() }
            } else {
                next = nil
            }
            return
        }
        busyUntil = ProcessInfo.processInfo.systemUptime + 1
        currentPath = path
        next = nil
        isJumping = true   // 整個跳轉（包括放回剪貼簿）結束前都不接受下一次
        Store.addHistory(path, app: app.bundleIdentifier)

        let pid = app.processIdentifier
        jumpingPID = pid
        Task { @MainActor in
            switch await GoToFolder(pid: pid).run(path: path) {
            case .done:
                isJumping = false
                Log.jump.notice("Jumped via the Go to Folder field")
            case .dialogNotVisible:
                Log.jump.notice("Dialog not visible to Accessibility; using fallback or Finder")
                jumpingPID = nil   // 這個 App 其實可能沒有對話框
                // 備用做法會按 ⇧⌘G、⌘A、⌘V、Enter：如果前面其實沒有存檔視窗（例如從選單列直接選資料夾），
                // 這幾個鍵在文書 App 裡會全選並蓋掉文件內容。所以只在確定有對話框時才用；
                // 其他情況（包括前面是 Finder）改成在 Finder 打開那個資料夾，不會動到目前的標籤頁。
                switch withoutVisibleDialog(canType: DialogFinder.canType(into: app), dialogOnly: dialogOnly) {
                case .paste:
                    legacyGo(to: path) { isJumping = false }
                case .openInFinder:
                    isJumping = false
                    FinderTabs.open(path)
                case .cancel:
                    isJumping = false
                    Log.jump.notice("The dialog was closed; jump cancelled")
                }
            case .failed:
                isJumping = false
                Log.jump.notice("Jump failed: Go to Folder field not found or path not accepted")
                NSSound.beep()
            }
        }
    }

    enum Fallback { case paste, openInFinder, cancel }

    /// 輔助使用 API 找不到對話框時怎麼辦
    nonisolated static func withoutVisibleDialog(canType: Bool, dialogOnly: Bool) -> Fallback {
        canType ? .paste : dialogOnly ? .cancel : .openInFinder
    }

    // MARK: 精準做法：直接填入「前往資料夾」欄位

    @MainActor
    struct GoToFolder {
        enum Result { case done, dialogNotVisible, failed }

        let pid: pid_t
        let app: AXUIElement
        let factor = Store.jumpDelayFactor

        init(pid: pid_t) {
            self.pid = pid
            self.app = AX.app(pid)
        }

        func run(path: String) async -> Result {
            // 先記下目前有焦點的欄位：存檔視窗裡那是「檔名」欄位，之後才分得出新出現的「前往資料夾」欄位
            guard let before = focused(), let dialog = dialogElement(containing: before) else {
                return .dialogNotVisible
            }
            guard isFront() else { return .failed }

            // 「前往資料夾」已經開著（使用者自己開的，或上一次的路徑 macOS 不接受而停在那裡）：直接用那個欄位
            let alreadyOpen = isGoToField(before)
            if !alreadyOpen {
                Keys.press(Keys.code(for: "g", command: true), [.maskCommand, .maskShift], text: "g")
            }

            // 等「前往資料夾」欄位拿到焦點：是新的文字欄位、在同一個對話框裡、不是搜尋欄
            var field: AXUIElement? = alreadyOpen ? before : nil
            let started = ProcessInfo.processInfo.systemUptime
            let deadline = started + 2 * factor
            var pressedAgain = false
            while field == nil, ProcessInfo.processInfo.systemUptime < deadline {
                try? await Task.sleep(for: .milliseconds(50))
                guard isFront() else { return .failed }
                guard let candidate = focused() else { continue }
                if CFEqual(candidate, before) {
                    // 對話框還在忙（例如剛跳完上一次）時，偶爾會漏掉按鍵：焦點一直沒動就再按一次
                    if !pressedAgain, ProcessInfo.processInfo.systemUptime - started > 0.8 * factor {
                        pressedAgain = true
                        Log.jump.notice("No Go to Folder field yet; pressing the shortcut again")
                        Keys.press(Keys.code(for: "g", command: true), [.maskCommand, .maskShift], text: "g")
                    }
                } else if isTextField(candidate), contains(dialog, candidate) {
                    field = candidate
                    break
                }
            }
            guard let field else { return .failed }

            func stillThere() -> Bool {
                guard isFront(), let now = focused() else { return false }
                return CFEqual(now, field)
            }

            // 路徑填不進去時，把「前往資料夾」關掉；留著的話，之後每次跳轉都找不到新的欄位
            func giveUp() -> Result {
                if stillThere() { Keys.press(kVK_Escape, []) }
                return .failed
            }

            // 結尾加 /，對話框會打開這個資料夾而不是選取它
            let text = path == "/" ? "/" : path + "/"
            guard stillThere() else { return .failed }
            if !(AX.setValue(text, in: field) && holds(AX.string(field, kAXValueAttribute), path)) {
                // 有些欄位不接受直接設定：先清空，再在游標處插入文字。
                // 這樣不經過鍵盤，開著注音、日文等輸入法也不會被攔截
                guard stillThere() else { return .failed }
                _ = AX.setValue("", in: field)
                var inserted = AX.insertText(text, in: field)
                if inserted, !holds(AX.string(field, kAXValueAttribute), path) {
                    // 有些欄位晚一點才更新內容
                    try? await Task.sleep(for: .milliseconds(60))
                    inserted = holds(AX.string(field, kAXValueAttribute), path)
                }
                if !inserted {
                    // 還是不行才模擬打字
                    // 名稱裡有換行的話不能用打的：換行會被當成 Enter，剩下的字就打進檔名欄位
                    guard !path.unicodeScalars.contains(where: CharacterSet.controlCharacters.union(.newlines).contains) else {
                        return giveUp()
                    }
                    Log.jump.notice("Field ignored direct entry; typing the path")
                    guard stillThere() else { return .failed }
                    _ = AX.setValue("", in: field)
                    AX.selectAll(in: field, atLeast: text.utf16.count)   // 清不掉的話就選起來，打字時會取代，不會接在後面
                    Keys.type(text)
                }
            }

            try? await Task.sleep(for: .milliseconds(Int(100 * factor)))
            if let value = AX.string(field, kAXValueAttribute), !holds(value, path) { return giveUp() }

            // Enter 只會按在「前往資料夾」欄位上；按在存檔視窗別的地方會直接存檔
            guard stillThere() else { return .failed }
            Keys.press(kVK_Return, [], text: "\r")
            // 等小視窗收起來。偶爾 Enter 會被漏掉，小視窗就一直開著：焦點確定還在那個欄位時再按一次
            var stillOpen = 0
            for _ in 0..<12 {
                try? await Task.sleep(for: .milliseconds(100))
                guard isFront() else { return .done }
                guard let now = focused() else { continue }   // 對話框正在忙，還看不出來
                guard CFEqual(now, field) else { return .done }
                stillOpen += 1
                if stillOpen == 5 {
                    Log.jump.notice("The Go to Folder field is still open; pressing Enter again")
                    Keys.press(kVK_Return, [], text: "\r")
                }
            }
            return .done   // 很慢的磁碟可能還在找，留給 macOS 繼續
        }

        private func focused() -> AXUIElement? {
            AX.element(app, kAXFocusedUIElementAttribute)
        }

        private func isFront() -> Bool {
            NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        }

        private func isTextField(_ element: AXUIElement) -> Bool {
            guard let role = AX.role(element), ["AXTextField", "AXComboBox"].contains(role) else { return false }
            let subrole = AX.subrole(element)
            return subrole != "AXSearchField" && subrole != "AXSecureTextField"
        }

        /// AppKit「前往資料夾」小視窗裡的路徑欄位
        private func isGoToField(_ element: AXUIElement) -> Bool {
            AX.string(element, kAXIdentifierAttribute) == "PathTextField"
                && AX.ancestors(of: element).contains { AX.string($0, kAXIdentifierAttribute) == "GoToWindow" }
        }

        /// 往上找存檔／開啟視窗本身（AppKit 給它的識別碼是 save-panel／open-panel）
        private func dialogElement(containing element: AXUIElement) -> AXUIElement? {
            for ancestor in [element] + AX.ancestors(of: element) {
                let identifier = AX.string(ancestor, kAXIdentifierAttribute)
                if identifier == "save-panel" || identifier == "open-panel" { return ancestor }
                let subrole = AX.subrole(ancestor)
                if subrole == "AXOpenPanel" || subrole == "AXSavePanel" { return ancestor }
            }
            return nil
        }

        private func contains(_ dialog: AXUIElement, _ element: AXUIElement) -> Bool {
            AX.ancestors(of: element).contains { CFEqual($0, dialog) }
        }

        /// 欄位有沒有收下這個路徑；容許結尾少了 / 或用 ~ 代替家目錄
        private func holds(_ value: String?, _ path: String) -> Bool {
            guard var value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return false }
            if value.hasPrefix("~") { value = NSHomeDirectory() + value.dropFirst() }
            return normalize(value) == normalize(path)
        }

        private func normalize(_ path: String) -> String {
            let standardized = (path as NSString).standardizingPath
            return standardized.isEmpty ? "/" : standardized
        }
    }

    // MARK: 備用做法：⇧⌘G → 全選 → 貼上 → Enter（Hopsheet 2.3 的做法）

    private static var busyUntil: TimeInterval = 0   // 用開機後的時間，調整時鐘也不受影響
    private static var isJumping = false {
        didSet {
            guard !isJumping else { return }
            lastEnded = ProcessInfo.processInfo.systemUptime
            if next != nil { runNext() }
        }
    }
    private static var currentPath: String?
    /// 跳轉途中又選的資料夾，和當時最前面的 App
    private static var next: (path: String, pid: pid_t)?

    /// 等對話框準備好就跳到 next。這段時間換了 App 或對話框關了就算了
    private static func runNext() {
        let wait = max(busyUntil - ProcessInfo.processInfo.systemUptime, 0) + 0.15
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard !isJumping, let chosen = next else { return }
            next = nil
            let front = NSWorkspace.shared.frontmostApplication
            guard front?.processIdentifier == chosen.pid, DialogFinder.hasDialog(front) else { return }
            go(to: chosen.path, dialogOnly: true)
        }
    }

    private static var lastEnded: TimeInterval = -10
    /// 正在跳轉，或剛按下 Enter、「前往資料夾」小視窗還沒收起來。這段時間它會蓋住對話框，看起來像對話框不見了
    /// 上面那個情況發生在這個 App 的對話框上嗎
    static func isCoveringDialog(of app: NSRunningApplication?) -> Bool {
        isCoveringDialog && app != nil && app?.processIdentifier == jumpingPID
    }
    private static var jumpingPID: pid_t?
    /// 又看得到對話框了：小視窗已經收起來，不用再等。之後對話框不見就是真的關了
    static func dialogIsVisible() {
        if !isJumping { lastEnded = -10 }
    }
    static var isCoveringDialog: Bool { isJumping || ProcessInfo.processInfo.systemUptime - lastEnded < 1 }

    /// 同一個 App 還在最前面，而且有存檔／開啟視窗
    private static func dialogStillFront(_ pid: pid_t?) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier == pid else { return false }
        return DialogFinder.canType(into: front)
    }

    private static func legacyGo(to path: String, done: @escaping @MainActor () -> Void) {
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard dialogStillFront(pid) else {
            Log.jump.notice("Fallback: no dialog in front, nothing typed")
            done()
            return
        }
        let pb = NSPasteboard.general
        let saved: [[NSPasteboard.PasteboardType: Data]] = (pb.pasteboardItems ?? []).map { item in
            var dict = [NSPasteboard.PasteboardType: Data]()
            for type in item.types {
                if let data = item.data(forType: type) { dict[type] = data }
            }
            return dict
        }
        pb.clearContents()
        // 標成暫存內容（nspasteboard.org 的慣例），剪貼簿管理工具就不會把路徑存進紀錄
        let item = NSPasteboardItem()
        item.setString(path, forType: .string)
        item.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        item.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.AutoGeneratedType"))
        pb.writeObjects([item])
        let ours = pb.changeCount

        let factor = Store.jumpDelayFactor
        let restore = Store.restoreClipboard

        let putBack: @MainActor () -> Void = {
            defer { done() }
            // 這段時間使用者自己又拷貝了別的東西：留著新的，不要蓋掉
            guard restore, pb.changeCount == ours else { return }
            pb.clearContents()
            let items: [NSPasteboardItem] = saved.map { dict in
                let item = NSPasteboardItem()
                for (type, data) in dict { item.setData(data, forType: type) }
                return item
            }
            if !items.isEmpty { pb.writeObjects(items) }
        }

        Keys.press(Keys.code(for: "g", command: true), [.maskCommand, .maskShift])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 * factor) {
            // 每一步之前都確認對話框還在，避免把 ⌘A ⌘V 或 Return 送進文件裡
            guard dialogStillFront(pid) else {
                Log.jump.notice("Fallback: dialog went away before pasting")
                putBack()
                return
            }
            Keys.press(Keys.code(for: "a", command: true), [.maskCommand])
            Keys.press(Keys.code(for: "v", command: true), [.maskCommand])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * factor) {
                if dialogStillFront(pid) {
                    Keys.press(kVK_Return, [])
                } else {
                    Log.jump.notice("Fallback: dialog went away before Return")
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { putBack() }
            }
        }
    }

    static func showPermissionAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Accessibility permission required")
        alert.informativeText = L("Open System Settings → Privacy & Security → Accessibility, turn on Hopsheet, then try again.")
        alert.addButton(withTitle: L("Open Settings"))
        alert.addButton(withTitle: L("Cancel"))
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
