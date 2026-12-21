// FinderToolbar.swift — Finder 工具列按鈕：點一下就在滑鼠旁跳出選單，
// 可以把目前的資料夾加入我的最愛、拷貝路徑，或讓這個 Finder 視窗跳到最近使用／我的最愛的資料夾
// FinderToolbar.swift — the Finder toolbar button's menu

import Cocoa

@MainActor
enum FinderToolbar {
    static let urlHost = "finder-toolbar"

    /// App 裡附的工具列小 App
    static var bundledHelper: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Library/FolderJump Toolbar.app")
    }

    /// 放到固定位置的工具列小 App。Finder 工具列記住的是這個位置的檔案，
    /// 所以更新 FolderJump（整個 App 被換掉）之後按鈕也不會失效
    static var installedHelper: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FolderJump/FolderJump Toolbar.app")
    }

    /// 啟動時把小 App 複製到固定位置；已經有的話只更新裡面的內容（資料夾本身不換，工具列按鈕才不會斷）
    static func installHelper() {
        let fm = FileManager.default
        let source = bundledHelper, target = installedHelper
        guard fm.fileExists(atPath: source.path) else { return }
        let version: (URL) -> String? = { url in
            (NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))?["CFBundleVersion"] as? String)
        }
        do {
            if !fm.fileExists(atPath: target.path) {
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: source, to: target)
            } else if version(source) != version(target) {
                let contents = target.appendingPathComponent("Contents")
                try? fm.removeItem(at: contents)
                try fm.copyItem(at: source.appendingPathComponent("Contents"), to: contents)
            }
        } catch {
            Log.app.error("Could not install the Finder toolbar helper: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 讓最前面的 Finder 視窗顯示這個資料夾（沒有 Finder 視窗就開一個新的）
    static func showInFrontFinderWindow(_ path: String) {
        let quoted = path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        with timeout of 3 seconds
            tell application "Finder"
                set target_folder to (POSIX file "\(quoted)") as alias
                if (count of Finder windows) > 0 then
                    set target of front Finder window to target_folder
                else
                    open target_folder
                end if
                activate
            end tell
        end timeout
        """
        FinderScript.runAsync(script) { output in
            if output.errorNumber != 0 {
                Log.app.error("Finder toolbar: could not show the folder (\(output.errorNumber))")
                NSWorkspace.shared.open(URL(fileURLWithPath: path))
            }
        }
    }

    /// Finder 工具列選單的內容
    static func menu(target: AnyObject) -> NSMenu {
        let menu = NSMenu()
        let current = Folders.finderWindows().0.first
        if let current {
            let header = NSMenuItem(title: Store.displayName(for: current), action: nil, keyEquivalent: "")
            let icon = NSWorkspace.shared.icon(forFile: current)
            icon.size = NSSize(width: 16, height: 16)
            header.image = icon
            header.isEnabled = false
            menu.addItem(header)
            let isFavorite = Store.favorites.contains(current)
            menu.addItem(ClosureMenuItem(title: isFavorite ? L("Remove from Favorites") : L("Add to Favorites")) {
                Store.toggleFavorite(current)
            })
            menu.addItem(ClosureMenuItem(title: L("Copy Path")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(current, forType: .string)
            })
        }
        Store.repairFavorites()
        add(L("Favorites"), Store.favorites.filter { $0 != current }, to: menu)
        add(L("Recent"), Folders.recent().filter { $0 != current }, to: menu)
        if menu.items.isEmpty {
            let none = NSMenuItem(title: L("(None)"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        // 前 9 個資料夾可以直接按 1–9
        let folders = menu.items.filter { $0.representedObject is String }
        for (index, item) in folders.prefix(9).enumerated() {
            item.keyEquivalent = String(index + 1)
            item.keyEquivalentModifierMask = []
        }
        return menu
    }

    private static func add(_ title: String, _ paths: [String], to menu: NSMenu) {
        guard !paths.isEmpty else { return }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for path in paths {
            let item = ClosureMenuItem(title: Store.displayName(for: path)) { showInFrontFinderWindow(path) }
            item.representedObject = path
            item.toolTip = path
            let icon = NSWorkspace.shared.icon(forFile: path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
        }
    }
}
