// Hopsheet — 在 macOS 存檔／開啟視窗旁邊加一條側邊欄，一鍵跳到資料夾
// Hopsheet — a sidebar next to macOS Open/Save dialogs: jump to any folder in one click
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

// MARK: - 全域快捷鍵的 C 回呼（Carbon API 需要 C 函式指標）

enum HotKey {
    static let handler: EventHandlerUPP = { _, event, userData in
        guard let userData = userData else { return OSStatus(eventNotHandledErr) }
        var hotKeyID = EventHotKeyID()
        GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
        let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
        let id = hotKeyID.id
        DispatchQueue.main.async {
            switch id {
            case HotKeyStatus.finderID: delegate.jumpToFrontFinderWindow()
            case HotKeyStatus.searchID: delegate.showSearchFromShortcut()
            case FolderShortcuts.anywhereID + 1...FolderShortcuts.anywhereID + 10:
                delegate.goToFolder(slot: Int(id - FolderShortcuts.anywhereID), inDialog: false)
            case FolderShortcuts.dialogID + 1...FolderShortcuts.dialogID + 10:
                delegate.goToFolder(slot: Int(id - FolderShortcuts.dialogID), inDialog: true)
            default: delegate.showPopupMenu()
            }
        }
        return noErr
    }
}

// MARK: - App 主體：選單列圖示、快捷鍵

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var dialogKeyRefs: [EventHotKeyRef] = []   // ⌘1–⌘0，只在有存檔／開啟視窗時註冊
    private var menuIsOpen = false
    private var folderJump: Task<Void, Never>?
    private var hotKeyHandlerInstalled = false
    private var hotKeySuspended = false
    private var targetApp: NSRunningApplication?   // 存檔視窗所屬的 App
    private var sidebar: SidebarController!
    private var settingsWindow: SettingsWindowController?
    private var permissionsWindow: PermissionsWindowController?
    private var search: FolderSearchController? { didSet { updateDialogKeys() } }
    private var dialogBeforeMenu = false            // 打開選單前，前面有沒有存檔／開啟視窗

    /// 選單列 App 沒有看得到的主選單，但文字欄位的 ⌘C、⌘V、⌘X、⌘A、⌘Z 要靠「編輯」選單才會動。
    /// 放一個看不到的主選單，只有編輯功能（搜尋框、別名、改名視窗都用得到）
    private func installEditMenu() {
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        let items: [(String, Selector, String, NSEvent.ModifierFlags)] = [
            ("Undo", Selector(("undo:")), "z", [.command]),
            ("Redo", Selector(("redo:")), "z", [.command, .shift]),
            ("Cut", #selector(NSText.cut(_:)), "x", [.command]),
            ("Copy", #selector(NSText.copy(_:)), "c", [.command]),
            ("Paste", #selector(NSText.paste(_:)), "v", [.command]),
            ("Select All", #selector(NSText.selectAll(_:)), "a", [.command]),
        ]
        for (title, action, key, mask) in items {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = mask
            edit.addItem(item)
        }
        editItem.submenu = edit
        main.addItem(editItem)
        // ⌘W 關閉設定、使用說明、版本更新紀錄等視窗
        let windowItem = NSMenuItem()
        let window = NSMenu(title: "Window")
        window.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowItem.submenu = window
        main.addItem(windowItem)
        NSApp.mainMenu = main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AX.limitWaiting()
        Migration.run()        // 舊名 FolderJump 的設定搬過來（只做一次）
        Localization.apply()   // 套用設定中選的語言
        FinderToolbar.installHelper()
        Migration.updateOldToolbarHelper()
        installEditMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = MenuBarIcon.make()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        // 把資料夾拖到圖示上就加入我的最愛
        if let button = statusItem.button {
            let drop = StatusDropView(frame: button.bounds)
            drop.onDrop = { [weak self] folders in self?.addDroppedFavorites(folders) }
            button.addSubview(drop)
        }

        registerHotKey()
        sidebar = SidebarController()
        sidebar.onDialogChange = { [weak self] in self?.updateDialogKeys() }
        updateDialogKeys()
        for (name, open) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.menuIsOpen = open
                    self?.updateDialogKeys()
                }
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: .hopsheetSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(suspendHotKey(_:)),
                                               name: .hopsheetSuspendHotKey, object: nil)
        // 換了鍵盤配置（例如切到 Dvorak）時，快捷鍵跟著換到對應的按鍵
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(inputSourceChanged),
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil)

        // 缺少權限（例如第一次在新的 Mac 上打開）就顯示權限精靈，逐項帶使用者開啟
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            // 第一次打開，或還缺必要權限時，在螢幕中央顯示設定精靈
            let firstLaunch = !UserDefaults.standard.bool(forKey: "setupShown")
            UserDefaults.standard.set(true, forKey: "setupShown")
            if firstLaunch || !Permissions.allGranted { self?.openPermissions() }
            // 只有使用者在設定裡開啟自動檢查時：每天最多一次，在背景檢查 GitHub 上有沒有新版：啟動後 10 秒，之後每 3 小時看一次是否已滿一天
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { Updater.checkInBackgroundIfDue() }
            let timer = Timer(timeInterval: 3 * 3600, repeats: true) { _ in
                MainActor.assumeIsolated { Updater.checkInBackgroundIfDue() }
            }
            timer.tolerance = 600
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    // hopsheet://finder-toolbar：Finder 工具列按鈕被點了
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "hopsheet" && url.host == FinderToolbar.urlHost {
            // 開網址時系統可能也送來「再次打開」，那個不要打開設定視窗
            lastToolbarClick = Date()
            pendingReopen?.cancel()
            showFinderToolbarMenu()
        }
    }

    /// 在滑鼠旁跳出 Finder 工具列選單
    func showFinderToolbarMenu() {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        targetApp = finder
        present(FinderToolbar.menu(target: self), returnTo: finder, parkAll: true)
    }

    // 再次打開 App（例如在「應用程式」裡雙擊）時，顯示設定視窗
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // 稍等一下：如果這是 Finder 工具列按鈕造成的，網址會緊接著到，就不打開設定
        pendingReopen?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if let click = self.lastToolbarClick, Date().timeIntervalSince(click) < 1.5 { return }
            self.openSettings()
        }
        pendingReopen = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
        return false
    }
    private var pendingReopen: DispatchWorkItem?
    private var lastToolbarClick: Date?

    @objc private func settingsChanged() {
        registerHotKey()
    }

    @objc private func suspendHotKey(_ note: Notification) {
        hotKeySuspended = note.object as? Bool ?? false
        registerHotKey()
    }

    @objc private func inputSourceChanged() {
        registerHotKey()
    }

    /// 拖到選單列圖示上的資料夾：還不在我的最愛的才加入，圖示短暫打勾表示完成
    private func addDroppedFavorites(_ folders: [String]) {
        let new = folders.filter { !Store.favorites.contains($0) }
        if !new.isEmpty {
            Store.favorites += new
            Store.changed()
        }
        Log.app.notice("Dropped \(folders.count) folder(s) on the menu bar icon, \(new.count) added to favorites")
        guard let button = statusItem.button else { return }
        let symbol = new.isEmpty ? "star.fill" : "checkmark.circle.fill"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: L("Added to Favorites"))
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { button.image = MenuBarIcon.make() }
    }

    func openPermissions() {
        if permissionsWindow == nil { permissionsWindow = PermissionsWindowController() }
        permissionsWindow?.show()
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
        hotKeyRefs.forEach { UnregisterEventHotKey($0) }
        hotKeyRefs = []
        HotKeyStatus.failed = []
        defer { updateDialogKeys(force: true) }
        guard !hotKeySuspended else { return }
        register(Store.shortcut, id: HotKeyStatus.menuID)
        register(Store.finderShortcut, id: HotKeyStatus.finderID)
        register(Store.searchShortcut, id: HotKeyStatus.searchID)
        guard Store.folderShortcuts else { return }
        for slot in FolderShortcuts.slots where FolderShortcuts.isFree(slot: slot, inDialog: false) {
            register(FolderShortcuts.shortcut(slot: slot, inDialog: false), id: FolderShortcuts.anywhereID + UInt32(slot))
        }
    }

    /// ⌘1–⌘0 只在存檔／開啟視窗在前面時接管，其他時候留給各個 App 自己用。
    /// 搜尋視窗和選單開著時也不接管：它們自己會處理 ⌘ 加數字
    private func updateDialogKeys(force: Bool = false) {
        let wanted = Store.folderShortcuts && !hotKeySuspended && !menuIsOpen && search == nil && (sidebar?.dialogOpen ?? false)
        guard force || wanted == dialogKeyRefs.isEmpty else { return }
        dialogKeyRefs.forEach { UnregisterEventHotKey($0) }
        if !dialogKeyRefs.isEmpty { Log.app.debug("⌘ number keys released") }
        dialogKeyRefs = []
        guard wanted else { return }
        for slot in FolderShortcuts.slots where FolderShortcuts.isFree(slot: slot, inDialog: true) {
            register(FolderShortcuts.shortcut(slot: slot, inDialog: true), id: FolderShortcuts.dialogID + UInt32(slot), dialogOnly: true)
        }
        Log.app.debug("Dialog in front: \(self.dialogKeyRefs.count) ⌘ number keys active")
    }

    /// 固定快捷鍵：直接跳到那個資料夾；前面沒有存檔視窗時在 Finder 打開（和點選單一樣）
    func goToFolder(slot: Int, inDialog: Bool) {
        // 存檔視窗剛關掉、按鍵還沒還給 App 的那一瞬間：什麼都不做，不要突然跳出 Finder
        let front = NSWorkspace.shared.frontmostApplication
        if inDialog && !DialogFinder.hasDialog(front) {
            Log.jump.notice("Folder shortcut \(slot): the dialog is already gone")
            return
        }
        guard let path = FolderShortcuts.folder(slot: slot, shown: sidebar.visibleFolders) else {
            Log.jump.notice("Folder shortcut \(slot): no folder")
            NSSound.beep()
            return
        }
        folderJump?.cancel()
        folderJump = Task { @MainActor in
            // 等手指放開 ⌘、⌃、⌥，免得和跳轉時送出的按鍵混在一起
            let deadline = ProcessInfo.processInfo.systemUptime + 1
            while !CGEventSource.flagsState(.combinedSessionState).isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]),
                  ProcessInfo.processInfo.systemUptime < deadline {
                try? await Task.sleep(for: .milliseconds(20))
                if Task.isCancelled { return }
            }
            // Hopsheet 自己的視窗在前面（設定、搜尋）：沒有對話框可以跳，在 Finder 打開
            if front?.processIdentifier == ProcessInfo.processInfo.processIdentifier {
                if let search = self.search {
                    if search.isEditing { NSSound.beep(); return }   // 正在編輯別名，不要關掉
                    search.close()
                }
                FinderTabs.open(path)
                return
            }
            // 等放開按鍵的時候換了 App、或對話框關了，就不要跳
            let now = NSWorkspace.shared.frontmostApplication
            guard now?.processIdentifier == front?.processIdentifier, !inDialog || DialogFinder.hasDialog(now) else {
                Log.jump.notice("Folder shortcut \(slot): the front app or dialog changed")
                return
            }
            Jumper.go(to: path)
        }
    }

    /// 第三組快捷鍵：直接打開「搜尋資料夾」，不必先叫出選單再按 F。再按一次就關掉
    func showSearchFromShortcut() {
        if let search {
            if !search.isEditing { search.close() }   // 正在編輯別名時不要關
            return
        }
        targetApp = currentFrontApp()
        dialogBeforeMenu = DialogFinder.hasDialog(targetApp)
        openSearch()
    }

    private func register(_ shortcut: Shortcut?, id: UInt32, dialogOnly: Bool = false) {
        guard let shortcut else { return }
        guard let code = UInt32(exactly: shortcut.currentKeyCode), let modifiers = UInt32(exactly: shortcut.modifiers) else {
            HotKeyStatus.failed.insert(id)   // 存下來的值壞了：不註冊，也不要當掉
            return
        }
        // 依目前的鍵盤配置找同一個字（Dvorak、AZERTY 等也按得到同一個字母）
        let hotKeyID = EventHotKeyID(signature: OSType(0x464A4D50), id: id) // "FJMP"
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(code, modifiers, hotKeyID,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref {
            if dialogOnly { dialogKeyRefs.append(ref) } else { hotKeyRefs.append(ref) }
        } else {
            HotKeyStatus.failed.insert(id)
            Log.jump.error("Could not register shortcut \(shortcut.label, privacy: .public): \(status)")
        }
    }

    /// 第二組快捷鍵：存檔／開啟視窗直接跳到最前面的 Finder 視窗，不必打開選單
    func jumpToFrontFinderWindow() {
        guard DialogFinder.hasDialog(NSWorkspace.shared.frontmostApplication) else {
            Log.jump.notice("Finder shortcut: no Open/Save dialog in front")
            NSSound.beep()
            return
        }
        guard let path = Folders.finderWindows(allowStale: false).0.first else {
            Log.jump.notice("Finder shortcut: no Finder window")
            NSSound.beep()
            return
        }
        Jumper.go(to: path)
    }

    // 按快捷鍵：在滑鼠位置跳出資料夾清單
    func showPopupMenu() {
        targetApp = currentFrontApp()
        dialogBeforeMenu = DialogFinder.hasDialog(targetApp)
        let menu = NSMenu()
        addFolderItems(to: menu)
        // 前 9 個資料夾可以直接按 1–9 選
        let folders = menu.items.filter { $0.representedObject is String && !$0.isAlternate }
        for (index, item) in folders.prefix(9).enumerated() {
            item.keyEquivalent = String(index + 1)
            item.keyEquivalentModifierMask = []
            // 緊接在後的「在 Finder 中打開」用 ⌥ + 同一個數字
            let next = menu.index(of: item) + 1
            if next < menu.numberOfItems, menu.items[next].isAlternate {
                menu.items[next].keyEquivalent = String(index + 1)
                menu.items[next].keyEquivalentModifierMask = .option
            }
        }
        // 最上面：搜尋資料夾（按 F）
        let searchItem = ClosureMenuItem(title: L("Search Folders…")) { [weak self] in self?.openSearch() }
        searchItem.keyEquivalent = "f"
        searchItem.keyEquivalentModifierMask = []
        menu.insertItem(searchItem, at: 0)
        if menu.numberOfItems > 1 { menu.insertItem(.separator(), at: 1) }
        Keys.addLayoutEquivalents(to: menu)   // 注音、俄文等配置下 1–9、F 也按得到
        present(menu, returnTo: targetApp)
    }

    /// 搜尋資料夾視窗。選好之後：前面有存檔視窗就跳過去，沒有就在 Finder 打開
    func openSearch() {
        // 已經開著就拉到前面，不要再開一個（舊的會留下收起來的設定視窗、還會忘記要回哪個 App）
        if let search { search.focus(); return }
        let app = targetApp
        let hadDialog = dialogBeforeMenu
        search?.onFinish = nil
        let parked = NSApp.windows.filter { $0.isVisible && !($0 is NSPanel) }
        parked.forEach { $0.orderOut(nil) }
        NSApp.activate(ignoringOtherApps: true)
        let controller = FolderSearchController(hasDialog: hadDialog, app: app?.bundleIdentifier)
        controller.onFinish = { [weak self, weak controller] path, openInFinder in
            self?.search = nil
            if !parked.isEmpty { self?.putBack(parked, behind: app) }
            guard let path else {
                // 按 Esc 才回到原本的 App；點了外面就讓使用者點的那個地方保持在前面
                if controller?.closedByClickingAway != true { app?.activate(options: []) }
                return
            }
            if openInFinder || !hadDialog {
                FinderTabs.open(path)
                return
            }
            app?.activate(options: [])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { Jumper.go(to: path) }
        }
        search = controller
        controller.show()
    }

    /// 在滑鼠位置跳出選單。跳出選單要先讓 Hopsheet 變成作用中，這會把開著的設定視窗一起帶到前面，
    /// 所以先把它們暫時收起來，選單關掉後再放回原本那個 App 的視窗後面
    private func present(_ menu: NSMenu, returnTo app: NSRunningApplication?, parkAll: Bool = false) {
        let wasActive = NSApp.isActive
        let parked = (wasActive && !parkAll) ? [] : NSApp.windows.filter { $0.isVisible && !($0 is NSPanel) }
        parked.forEach { $0.orderOut(nil) }
        NSApp.activate(ignoringOtherApps: true)
        let picked = menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        if !picked { app?.activate(options: []) }  // 取消就把焦點還回去
        if !parked.isEmpty { putBack(parked, behind: app) }
    }

    private func putBack(_ windows: [NSWindow], behind app: NSRunningApplication?) {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let front = list.first {
            ($0[kCGWindowOwnerPID as String] as? pid_t) == app?.processIdentifier
                && ($0[kCGWindowLayer as String] as? Int) == 0
        }?[kCGWindowNumber as String] as? Int
        for window in windows.reversed() {
            if let front {
                window.order(.below, relativeTo: front)
            } else {
                window.orderBack(nil)
            }
        }
    }

    // 點選單列圖示：每次打開都重新整理
    func menuNeedsUpdate(_ menu: NSMenu) {
        targetApp = currentFrontApp()
        dialogBeforeMenu = DialogFinder.hasDialog(targetApp)
        menu.removeAllItems()
        // 三組可以自己設定的快捷鍵：後面顯示組合，沒設定的顯示「無」
        let searchItem = ClosureMenuItem(title: L("Search Folders…")) { [weak self] in self?.openSearch() }
        let finderItem = ClosureMenuItem(title: L("Jump to Finder Window")) { [weak self] in
            // 等選單收起來再跳
            DispatchQueue.main.async { self?.jumpToFrontFinderWindow() }
        }
        if !dialogBeforeMenu { finderItem.action = nil }   // 沒有存檔／開啟視窗時不能跳，顯示成灰色
        let folderMenuItem = ClosureMenuItem(title: L("Show Folder Menu")) { [weak self] in
            DispatchQueue.main.async { self?.showPopupMenu() }
        }
        for (item, shortcut) in [(searchItem, Store.searchShortcut), (finderItem, Store.finderShortcut),
                                 (folderMenuItem, Store.shortcut)] {
            Shortcut.show(shortcut, on: item)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        addFolderItems(to: menu, showShortcuts: true)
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
        let permissions = ClosureMenuItem(title: L("Permissions…")) { [weak self] in self?.openPermissions() }
        if !Permissions.allGranted { permissions.title = "⚠️ " + L("Permissions…") }
        menu.addItem(permissions)

        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: L("User Guide…")) { DocWindow.showHelp() })
        menu.addItem(ClosureMenuItem(title: L("Report a Bug…")) { NSWorkspace.shared.open(About.bugReport) })
        menu.addItem(ClosureMenuItem(title: L("Check for Updates…")) { Updater.check(userInitiated: true) })
        menu.addItem(ClosureMenuItem(title: L("About Hopsheet")) { [weak self] in self?.showAbout() })
        menu.addItem(ClosureMenuItem(title: L("Version History…")) { DocWindow.showChangelog() })
        menu.addItem(NSMenuItem(title: L("Quit Hopsheet"),
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    /// 製作者與 GitHub 頁面
    enum About {
        static let author = "Jackie30O7"
        static let repository = URL(string: "https://github.com/\(Updater.repository)")!
        static let bugReport = URL(string: "https://github.com/\(Updater.repository)/issues/new?template=bug_report.yml")!
        static let claudeCode = URL(string: "https://claude.com/claude-code")!
    }

    /// 「關於 Hopsheet」：版本、製作者、GitHub 連結，以及第三方程式碼的授權聲明
    private func showAbout() {
        let center = NSMutableParagraphStyle()
        center.alignment = .center
        let body: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: center,
        ]
        let credits = NSMutableAttributedString()
        credits.append(NSAttributedString(string: String(format: L("Made by %@"), About.author) + "\n", attributes: body))
        var claude = body
        claude[.link] = About.claudeCode
        credits.append(NSAttributedString(string: L("Built and maintained by Claude Code") + "\n", attributes: claude))
        var link = body
        link[.link] = About.repository
        credits.append(NSAttributedString(string: L("GitHub page"), attributes: link))
        credits.append(NSAttributedString(string: "\n\n", attributes: body))
        if let url = Bundle.main.url(forResource: "THIRD_PARTY_NOTICES", withExtension: "md"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            credits.append(NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor,
            ]))
        }
        // 授權聲明裡的每個網址都做成可以點的連結
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let text = credits.string
            for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let url = match.url { credits.addAttribute(.link, value: url, range: match.range) }
            }
        }
        let options: [NSApplication.AboutPanelOptionKey: Any] = [.credits: credits]
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    private func currentFrontApp() -> NSRunningApplication? {
        let app = NSWorkspace.shared.frontmostApplication
        return app?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : app
    }

    // MARK: 選單裡的資料夾清單

    /// showShortcuts：在前幾個資料夾後面顯示固定快捷鍵（跳出來的選單用自己的 1–9，不顯示）
    private func addFolderItems(to menu: NSMenu, showShortcuts: Bool = false) {
        // 順序：我的最愛 → 最近使用 → Finder 視窗（已經開在 Finder 裡了，最不需要）
        // 快捷鍵由上到下連續編號，見 FolderShortcuts
        Store.repairFavorites()
        let favorites = Store.favorites, recent = Folders.recent()
        let (finder, errorText) = Folders.finderWindows()
        let all = favorites + recent + finder
        let numbers = showShortcuts ? FolderShortcuts.numbers(for: all, shown: sidebar.visibleFolders)
                                    : all.map { _ in nil }
        let slot: (Int) -> (Int) -> Int? = { before in { numbers[before + $0] } }
        addSection(L("Favorites"), favorites, to: menu, keepEmpty: true, slot: slot(0))
        addSection(L("Recent"), recent, to: menu, slot: slot(favorites.count))
        if let errorText = errorText {
            menu.addItem(.separator())
            let err = NSMenuItem(title: "⚠️ " + String(format: L("Can't read Finder: %@"), errorText), action: nil, keyEquivalent: "")
            err.isEnabled = false
            menu.addItem(err)
            menu.addItem(ClosureMenuItem(title: L("Open Automation Settings…")) {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                    NSWorkspace.shared.open(url)
                }
            })
        } else {
            addSection(L("Finder Windows"), finder, to: menu, slot: slot(favorites.count + recent.count))
        }
    }

    private func addSection(_ title: String, _ paths: [String], to menu: NSMenu, keepEmpty: Bool = false,
                            slot: (Int) -> Int? = { _ in nil }) {
        guard keepEmpty || !paths.isEmpty else { return }
        if let last = menu.items.last, !last.isSeparatorItem { menu.addItem(.separator()) }
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        if paths.isEmpty {
            let none = NSMenuItem(title: L("(None)"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for (index, path) in paths.enumerated() {
            let name = menuText(Store.displayName(for: path))
            let shortPath = leftToRight(menuText((path as NSString).abbreviatingWithTildeInPath, font: .menuFont(ofSize: 11)))
            let item = NSMenuItem(title: name, action: #selector(pick(_:)), keyEquivalent: "")
            let attributed = NSMutableAttributedString(string: name)
            attributed.append(NSAttributedString(string: "   \(shortPath)", attributes: [
                .foregroundColor: NSColor.secondaryLabelColor,
                .font: NSFont.menuFont(ofSize: 11)
            ]))
            // 硬碟沒接上、或資料夾刪掉了的我的最愛
            if !PathCheck.exists(path) {
                attributed.append(NSAttributedString(string: "   ⚠️ " + L("Folder not found"), attributes: [
                    .foregroundColor: NSColor.secondaryLabelColor, .font: NSFont.menuFont(ofSize: 11)]))
            }
            item.attributedTitle = attributed
            item.target = self
            item.representedObject = path
            item.toolTip = path
            let icon = Folders.icon(for: path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
            // 按住 ⌥ 時換成「在 Finder 中打開」
            let alternate = NSMenuItem(title: String(format: L("Open “%@” in Finder"), name),
                                       action: #selector(openInFinder(_:)), keyEquivalent: "")
            alternate.target = self
            alternate.representedObject = path
            alternate.image = icon
            alternate.isAlternate = true
            alternate.keyEquivalentModifierMask = .option
            // 選單開著時按 ⌘ 加數字就選它。替代項目要用同一個數字再加 ⌥，
            // 兩個的差別只有 ⌥，沒按 ⌥ 時才會顯示資料夾名稱
            if let number = slot(index), Store.folderShortcuts, FolderShortcuts.isFree(slot: number, inDialog: true) {
                item.keyEquivalent = FolderShortcuts.key(number)
                item.keyEquivalentModifierMask = .command
                alternate.keyEquivalent = FolderShortcuts.key(number)
                alternate.keyEquivalentModifierMask = [.command, .option]
            }
            menu.addItem(alternate)
        }
    }

    @objc private func openInFinder(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        FinderTabs.open(path)
    }

    @objc private func pick(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        // Hopsheet 自己的視窗在前面（例如設定）：沒有對話框可以跳，在 Finder 打開
        guard let targetApp else { FinderTabs.open(path); return }
        targetApp.activate(options: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { Jumper.go(to: path) }
    }

    // MARK: 診斷

    private func showDiagnostics() {
        let summary = DialogFinder.diagnostics()   // 先抓資料，再跳出視窗
        var settings = [L("Settings:")]
        settings.append("• shortcut " + (Store.shortcut?.label ?? "off")
                        + ", Finder shortcut " + (Store.finderShortcut?.label ?? "off")
                        + ", search shortcut " + (Store.searchShortcut?.label ?? "off")
                        + (HotKeyStatus.failed.isEmpty ? "" : " ⚠️ registration failed"))
        settings.append("• folder shortcuts " + (Store.folderShortcuts ? "on" : "off"))
        settings.append("• sidebar \(Store.showSidebar ? "on" : "off"), hidden in \(Store.sidebarHiddenApps.count) apps"
                        + ", start folders \(Store.appStartFolders.count)")
        settings.append("• click Finder \(Store.clickFinderToJump ? "on" : "off")"
                        + ", learn saved folders \(Store.learnSavedFolders ? "on" : "off")"
                        + ", favorites \(Store.favorites.count), speed \(Store.jumpDelayFactor)")
        let logs = Log.recentEntries()
        let text = ([summary] + [settings.joined(separator: "\n")]
                    + [L("Recent log:") + "\n" + (logs.isEmpty ? L("(None)") : logs.joined(separator: "\n"))])
            .joined(separator: "\n\n")

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Hopsheet Diagnostics")
        alert.informativeText = L("If something doesn't work, press Copy and paste this where you report the problem.")
        // 內容很長，放在可以捲動、可以選取的文字框裡
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 520, height: 300))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let textView = NSTextView(frame: scroll.bounds)
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.string = text
        textView.autoresizingMask = [.width]
        scroll.documentView = textView
        alert.accessoryView = scroll
        alert.addButton(withTitle: L("Copy"))
        alert.addButton(withTitle: L("Copy and Report a Bug…"))
        alert.addButton(withTitle: L("Close"))
        let response = alert.runModal()
        if response == .alertFirstButtonReturn || response == .alertSecondButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
        if response == .alertSecondButtonReturn { NSWorkspace.shared.open(About.bugReport) }
    }
}

// 程式進入點：明確在主執行緒上建立 App
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // 只出現在選單列，不佔 Dock
    if SingleInstance.claim() {
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
