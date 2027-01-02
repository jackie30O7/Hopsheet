// NewFolder.swift — 在某個資料夾裡新增資料夾，再讓存檔視窗直接跳過去
// NewFolder.swift — creates a folder inside another one, then sends the dialog there

import Cocoa

@MainActor
enum NewFolder {
    /// 輸入的名稱 → 實際的檔名。和 Finder 一樣：看起來是「/」的字，在磁碟上存成「:」
    nonisolated static func fileName(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: ":")
        return name.isEmpty || name == "." || name == ".." ? nil : name
    }

    /// 建立資料夾，回傳它的路徑。已經有同名的檔案或資料夾、或沒有權限時會丟出錯誤，不會動到原本的東西
    nonisolated static func create(named text: String, in parent: String) throws -> String? {
        guard let name = fileName(text) else { return nil }
        let path = (parent as NSString).appendingPathComponent(name)
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: false)
        return path
    }

    private static func makeAlert(for parent: String) -> (NSAlert, NSTextField) {
        let alert = NSAlert()
        alert.messageText = String(format: L("New Folder in “%@”"), menuText(Store.displayName(for: parent)))
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: L("Create"))
        alert.addButton(withTitle: L("Cancel"))
        alert.window.initialFirstResponder = field
        return (alert, field)
    }

    /// 建不起來就說明原因，回傳 nil
    private static func createOrExplain(_ name: String, in parent: String) -> String? {
        do {
            let path = try create(named: name, in: parent)
            if let path { PathCheck.markPresent(path) } else { NSSound.beep() }
            return path
        } catch {
            NSAlert(error: error).runModal()
            return nil
        }
    }

    /// 在 window 上詢問名稱（搜尋資料夾用）。取消或失敗時 done 收到 nil
    static func prompt(in parent: String, sheetFor window: NSWindow, done: @escaping @MainActor (String?) -> Void) {
        let (alert, field) = makeAlert(for: parent)
        alert.beginSheetModal(for: window) { response in
            let accepted = response == .alertFirstButtonReturn
            // 等這個 sheet 收起來再繼續，才能接著顯示錯誤或關掉搜尋視窗
            DispatchQueue.main.async { done(accepted ? createOrExplain(field.stringValue, in: parent) : nil) }
        }
    }

    /// 詢問名稱。建好之後回到原本的 App，讓它的對話框跳到新資料夾
    static func prompt(in parent: String) {
        let previous = NSWorkspace.shared.frontmostApplication
        let fromOtherApp = previous?.processIdentifier != ProcessInfo.processInfo.processIdentifier
        let parked = fromOtherApp ? WindowParking.park() : []
        NSApp.activate(ignoringOtherApps: true)
        let (alert, field) = makeAlert(for: parent)
        let created = alert.runModal() == .alertFirstButtonReturn ? createOrExplain(field.stringValue, in: parent) : nil
        defer { WindowParking.putBack(parked, behind: previous) }
        guard let previous, fromOtherApp else { return }
        previous.activate(options: [])
        AXUIElementSetAttributeValue(AX.app(previous.processIdentifier), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        guard let created else { return }
        Log.jump.notice("Created a folder from the sidebar; jumping there")
        Task { @MainActor in
            // 等原本的 App 回到前面、對話框重新拿到焦點
            let deadline = ProcessInfo.processInfo.systemUptime + 2 * Store.jumpDelayFactor
            while NSWorkspace.shared.frontmostApplication?.processIdentifier != previous.processIdentifier {
                guard ProcessInfo.processInfo.systemUptime < deadline else { return }
                try? await Task.sleep(for: .milliseconds(50))
            }
            try? await Task.sleep(for: .milliseconds(Int(200 * Store.jumpDelayFactor)))
            guard DialogFinder.hasDialog(previous) else { return }   // 對話框關掉了：資料夾建好就好，不要跳出 Finder
            Jumper.go(to: created, dialogOnly: true)
        }
    }
}
