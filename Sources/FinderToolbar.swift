// FinderToolbar.swift — Finder 工具列按鈕：點一下就在滑鼠旁跳出選單，
// 可以把目前的資料夾加入我的最愛、拷貝路徑，或讓這個 Finder 視窗跳到最近使用／我的最愛的資料夾
// FinderToolbar.swift — the Finder toolbar button's menu

import Cocoa

@MainActor
enum FinderToolbar {
    static let urlHost = "finder-toolbar"

    /// App 裡附的工具列小 App
    static var bundledHelper: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Library/Hopsheet Toolbar.app")
    }

    /// 放到固定位置的工具列小 App。Finder 工具列記住的是這個位置的檔案，
    /// 所以更新 Hopsheet（整個 App 被換掉）之後按鈕也不會失效
    static var installedHelper: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Hopsheet/Hopsheet Toolbar.app")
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
            removeQuarantine(from: target)
        } catch {
            Log.app.error("Could not install the Finder toolbar helper: \((error as NSError).domain, privacy: .public) \((error as NSError).code, privacy: .public)")
        }
    }

    /// 拿掉「從網路下載」的標記，只用在 Hopsheet 自己複製出來的工具列小 App。
    /// 下載的 Hopsheet 帶著這個標記，複製時會跟著過去；使用者已經允許過 Hopsheet，
    /// 但 macOS 會把小 App 當成另一個 App 再擋一次，按工具列按鈕就沒有反應
    static func removeQuarantine(from app: URL) {
        let inside = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for file in [app] + inside {
            removexattr(file.path, "com.apple.quarantine", XATTR_NOFOLLOW)   // 本來就沒有的話什麼都不會發生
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
        let current = Folders.finderWindows(allowStale: false).0.first
        if let current {
            let header = NSMenuItem(title: menuText(Store.displayName(for: current)), action: nil, keyEquivalent: "")
            let icon = Folders.icon(for: current)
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
        Keys.addLayoutEquivalents(to: menu)
        return menu
    }

    private static func add(_ title: String, _ paths: [String], to menu: NSMenu) {
        guard !paths.isEmpty else { return }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for path in paths {
            let item = ClosureMenuItem(title: menuText(Store.displayName(for: path))) { showInFrontFinderWindow(path) }
            item.representedObject = path
            item.toolTip = path
            let icon = Folders.icon(for: path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
        }
    }
}

// MARK: - 一鍵加到 Finder 工具列

extension FinderToolbar {
    private static let finderDomain = "com.apple.finder" as CFString
    private static let toolbarKey = "NSToolbar Configuration Browser" as CFString
    /// Finder 工具列上「自訂項目（App、檔案）」的識別碼，後面有一個空格
    private static let customItemID = "com.apple.finder.loc "

    /// 這個工具列項目是不是 Hopsheet 的小 App（新的或舊名 FolderJump 的）
    private static func isOurItem(_ value: Any) -> Bool {
        guard let item = value as? [String: Any], let string = item["_CFURLString"] as? String,
              let url = URL(string: string) else { return false }
        let trim = CharacterSet(charactersIn: "/")
        let targets = [installedHelper, Migration.oldHelper].map { $0.standardizedFileURL.path.trimmingCharacters(in: trim) }
        // 檔案 ID 形式（file:///.file/id=…）也要能比對
        let path = ((url as NSURL).filePathURL ?? url).standardizedFileURL.path
        return targets.contains(path.trimmingCharacters(in: trim))
    }

    /// Finder 工具列裡是不是已經有工具列小 App
    static var isInFinderToolbar: Bool {
        guard let config = CFPreferencesCopyAppValue(toolbarKey, finderDomain) as? [String: Any],
              let plists = config["TB Item Plists"] as? [String: Any] else { return false }
        return plists.values.contains(where: isOurItem)
    }

    /// 從 Finder 工具列拿掉 Hopsheet 的按鈕（解除安裝時用）。有拿掉就重新啟動 Finder。
    /// Finder 重新打開之後（或本來就沒有按鈕）才呼叫 done
    static func removeFromFinderToolbar(done: @escaping @MainActor () -> Void) {
        if !removeAndRestart(done: done) { done() }
    }

    private static func removeAndRestart(done: @escaping @MainActor () -> Void) -> Bool {
        guard var config = CFPreferencesCopyAppValue(toolbarKey, finderDomain) as? [String: Any],
              var ids = config["TB Item Identifiers"] as? [String],
              let oldPlists = config["TB Item Plists"] as? [String: Any] else { return false }
        let ours = Set(oldPlists.compactMap { key, value in isOurItem(value) ? Int(key) : nil })
        guard !ours.isEmpty else { return false }
        var plists: [String: Any] = [:]
        var newIDs: [String] = []
        for (index, id) in ids.enumerated() where !ours.contains(index) {
            if let value = oldPlists[String(index)] { plists[String(newIDs.count)] = value }
            newIDs.append(id)
        }
        ids = newIDs
        config["TB Item Identifiers"] = ids
        config["TB Item Plists"] = plists
        CFPreferencesSetAppValue(toolbarKey, config as CFDictionary, finderDomain)
        guard CFPreferencesAppSynchronize(finderDomain) else { return false }
        Log.app.notice("Removed the toolbar button from Finder's toolbar; restarting Finder")
        restartFinder(done: done)
        return true
    }

    /// 把工具列小 App 加到 Finder 工具列（放在「上一頁／下一頁」後面），再重新啟動 Finder 讓它生效
    static func addToFinderToolbar() -> Bool {
        installHelper()
        guard FileManager.default.fileExists(atPath: installedHelper.path) else { return false }
        guard !isInFinderToolbar else { return true }
        var config = CFPreferencesCopyAppValue(toolbarKey, finderDomain) as? [String: Any] ?? [:]
        var ids = config["TB Item Identifiers"] as? [String]
            ?? config["TB Default Item Identifiers"] as? [String]
            ?? ["com.apple.finder.BACK", "com.apple.finder.SWCH", "NSToolbarSpaceItem",
                "com.apple.finder.ARNG", "com.apple.finder.ACTN", "NSToolbarSpaceItem", "com.apple.finder.SRCH"]
        let oldPlists = config["TB Item Plists"] as? [String: Any] ?? [:]
        let insertAt = (ids.firstIndex(of: "com.apple.finder.BACK").map { $0 + 1 }) ?? 0
        ids.insert(customItemID, at: insertAt)
        // 「TB Item Plists」的鍵是項目在清單裡的位置：插入點之後的都要往後挪一格
        var plists: [String: Any] = [:]
        for (key, value) in oldPlists {
            guard let index = Int(key) else { continue }
            plists[String(index >= insertAt ? index + 1 : index)] = value
        }
        plists[String(insertAt)] = [
            "_CFURLString": installedHelper.absoluteString,
            "_CFURLStringType": 15,
        ] as [String: Any]
        config["TB Item Identifiers"] = ids
        config["TB Item Plists"] = plists
        config["TB Is Shown"] = 1
        CFPreferencesSetAppValue(toolbarKey, config as CFDictionary, finderDomain)
        guard CFPreferencesAppSynchronize(finderDomain) else { return false }
        Log.app.notice("Added the toolbar button to Finder's toolbar; restarting Finder")
        restartFinder()   // Finder 只在啟動時讀工具列設定
        return true
    }

    /// 重新啟動 Finder：請它正常結束，再重新打開。
    /// 絕不強制結束：Finder 正在拷貝檔案時會拒絕結束，強制的話拷貝會中斷。這時就維持原狀，下次 Finder 啟動才生效
    static func restartFinder(done: @escaping @MainActor () -> Void = {}) {
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else {
            launchFinder(done: done)
            return
        }
        _ = finder.terminate()
        let deadline = Date().addingTimeInterval(20)
        @MainActor func check() {
            if finder.isTerminated {
                launchFinder(done: done)
            } else if Date() >= deadline {
                Log.app.notice("Finder did not quit (it may be copying files); left running")
                done()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { MainActor.assumeIsolated { check() } }
            }
        }
        check()
    }

    private static func launchFinder(done: @escaping @MainActor () -> Void) {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").isEmpty,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder") else { done(); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { done() } }
        }
    }
}
