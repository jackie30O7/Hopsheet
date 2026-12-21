// Uninstaller.swift — 解除安裝 Hopsheet：拿掉 Finder 工具列按鈕、登入項目、輔助檔案，
// 可選擇一併刪除設定，最後把 App 丟到垃圾桶並結束
// Uninstaller.swift — removes the toolbar button, login item and support files, then trashes the app

import Cocoa

@MainActor
enum Uninstaller {
    static func confirmAndRun() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Uninstall Hopsheet?")
        alert.informativeText = L("Hopsheet will remove its Finder toolbar button (Finder restarts), stop opening at login, delete its helper files and move itself to the Trash.")
        let keepSettings = NSButton(checkboxWithTitle: L("Also delete my settings and Favorites"), target: nil, action: nil)
        keepSettings.state = .off
        alert.accessoryView = keepSettings
        alert.addButton(withTitle: L("Uninstall"))
        alert.addButton(withTitle: L("Cancel"))
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        run(deleteSettings: keepSettings.state == .on)
    }

    private static func run(deleteSettings: Bool) {
        Log.app.notice("Uninstalling (delete settings: \(deleteSettings))")
        FinderToolbar.removeFromFinderToolbar()
        try? LoginItem.set(false)

        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        for folder in ["Hopsheet", "FolderJump"] {
            try? fm.removeItem(at: support.appendingPathComponent(folder))
        }
        if deleteSettings, let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        // 系統隱私權清單裡的項目（輔助使用、自動化）也盡量清掉；做不到就算了
        if let id = Bundle.main.bundleIdentifier {
            for service in ["Accessibility", "AppleEvents"] {
                let task = Process()
                task.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
                task.arguments = ["reset", service, id]
                try? task.run()
                task.waitUntilExit()
            }
        }
        // 等 Finder 重新啟動的動作開始之後，再把自己丟到垃圾桶並結束
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            NSWorkspace.shared.recycle([Bundle.main.bundleURL]) { _, _ in
                DispatchQueue.main.async { NSApp.terminate(nil) }
            }
        }
    }
}
