// Migration.swift — 從舊名稱 FolderJump 搬到 Hopsheet：設定、Finder 工具列按鈕
// Migration.swift — moves settings and the Finder toolbar button over from the old name, FolderJump

import Foundation

@MainActor
enum Migration {
    static let oldDomain = "local.folderjump" as CFString
    /// 舊版放工具列小 App 的位置（Finder 工具列上的按鈕可能還指著它）
    static var oldHelper: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FolderJump/FolderJump Toolbar.app")
    }

    /// 第一次以 Hopsheet 啟動時，把 FolderJump 的設定原封不動搬過來（只做一次，不刪舊的）
    static func run() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "migratedFromFolderJump") else { return }
        defaults.set(true, forKey: "migratedFromFolderJump")
        guard let keys = CFPreferencesCopyKeyList(oldDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String],
              !keys.isEmpty else { return }
        var copied = 0
        for key in keys where defaults.object(forKey: key) == nil {
            if let value = CFPreferencesCopyAppValue(key as CFString, oldDomain) {
                defaults.set(value, forKey: key)
                copied += 1
            }
        }
        Log.app.notice("Moved \(copied) settings over from FolderJump")
    }

    /// 舊的工具列按鈕還在的話，把裡面換成新的小 App，按鈕就照樣能用
    static func updateOldToolbarHelper() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: oldHelper.path) else { return }
        let contents = oldHelper.appendingPathComponent("Contents")
        try? fm.removeItem(at: contents)
        try? fm.copyItem(at: FinderToolbar.bundledHelper.appendingPathComponent("Contents"), to: contents)
        FinderToolbar.removeQuarantine(from: oldHelper)
    }
}
