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
        // Finder 重新打開之後才能結束自己，不然沒有人會把 Finder 打開
        FinderToolbar.removeFromFinderToolbar { finish(deleteSettings: deleteSettings) }
    }

    private static func finish(deleteSettings: Bool) {
        try? LoginItem.set(false)

        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        for folder in ["Hopsheet", "FolderJump"] {
            try? fm.removeItem(at: support.appendingPathComponent(folder))
        }
        // 檢查更新時系統自動產生的網路快取
        if let id = Bundle.main.bundleIdentifier {
            let library = fm.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            for item in ["Caches/\(id)", "HTTPStorages/\(id)", "HTTPStorages/\(id).binarycookies"] {
                try? fm.removeItem(at: library.appendingPathComponent(item))
            }
        }
        if deleteSettings, let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
            // 舊名稱 FolderJump 留下的那份也要刪，不然重新安裝時又會搬回來
            UserDefaults.standard.removePersistentDomain(forName: Migration.oldDomain as String)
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
        NSWorkspace.shared.recycle([Bundle.main.bundleURL]) { _, error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let error {
                        // 丟不進垃圾桶（例如沒有權限）：說明原因，並在 Finder 顯示 App，讓使用者自己丟
                        NSApp.activate(ignoringOtherApps: true)
                        NSAlert(error: error).runModal()
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
