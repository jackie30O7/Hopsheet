// SettingsWindow.swift — 設定視窗：一般、側邊欄、我的最愛、進階
// Settings window with four tabs: General, Sidebar, Favorites, Advanced

import Cocoa

/// 讓按鈕、選單等控制項可以直接用閉包處理事件
final class ControlAction: NSObject {
    nonisolated(unsafe) static var key: UInt8 = 0
    private let handler: (NSControl) -> Void

    init(_ handler: @escaping (NSControl) -> Void) {
        self.handler = handler
    }

    @objc func run(_ sender: NSControl) { handler(sender) }
}

// MARK: - 幫我的最愛取一個顯示名稱

@MainActor
enum FavoriteRenamer {
    /// 跳出改名視窗。從側邊欄叫出時，關掉後把焦點還給原本的 App（存檔視窗）
    static func prompt(for path: String) {
        let previous = NSWorkspace.shared.frontmostApplication
        let returnFocus = previous?.processIdentifier != ProcessInfo.processInfo.processIdentifier
        let parked = returnFocus ? WindowParking.park() : []
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = L("Rename Favorite")
        alert.informativeText = L("Leave empty to use the folder's name.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = Folders.displayName(for: path)
        field.stringValue = Store.customName(for: path) ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: L("Rename"))
        alert.addButton(withTitle: L("Cancel"))
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn {
            Store.setCustomName(field.stringValue, for: path)
        }
        if returnFocus {
            previous?.activate(options: [])
            WindowParking.putBack(parked, behind: previous)
        }
    }
}

enum AliasEditor {
    /// 編輯資料夾別名。sheetFor 有給就以 sheet 顯示在那個視窗上
    static func prompt(for path: String, sheetFor window: NSWindow? = nil, done: (() -> Void)? = nil) {
        let alert = NSAlert()
        alert.messageText = String(format: L("Aliases for “%@”"), Store.displayName(for: path))
        alert.informativeText = L("Type an alias to find this folder in Search Folders. Separate several with commas. Leave empty to remove.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = L("e.g. work, 報告")
        field.stringValue = Store.aliases(for: path).joined(separator: ", ")
        alert.accessoryView = field
        alert.addButton(withTitle: L("Save"))
        alert.addButton(withTitle: L("Cancel"))
        alert.window.initialFirstResponder = field
        let finish: (NSApplication.ModalResponse) -> Void = { response in
            if response == .alertFirstButtonReturn {
                Store.setAliases(Store.parseAliases(field.stringValue), for: path)
            }
            done?()
        }
        if let window {
            alert.beginSheetModal(for: window, completionHandler: finish)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            finish(alert.runModal())
        }
    }
}

@MainActor
final class SettingsWindowController: NSObject {
    private var window: NSWindow?
    private var closed = false
    private var tabView: NSTabView?
    private var selectedTab = 0
    private var favoritesList: NSStackView?
    private var hiddenAppsList: NSStackView?
    private var startFoldersList: NSStackView?
    private var aliasesList: NSStackView?
    private weak var updateNote: NSTextField?

    private let windowWidth: CGFloat = 540
    private let windowHeight: CGFloat = 720
    private var maxPaneHeight: CGFloat = .greatestFiniteMagnitude

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: .hopsheetSettingsChanged, object: nil)
    }

    func show() {
        // 關掉的期間設定可能從選單或精靈改過，重開時重建，顯示的才是現在的值
        // （被搜尋視窗暫時藏起來的不算關掉，要用同一個，不然會有兩個設定視窗）
        if window == nil || closed {
            closed = false
            if let tabs = tabView, let item = tabs.selectedTabViewItem { selectedTab = tabs.indexOfTabViewItem(item) }
            build(origin: window?.frame.origin)
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    // 我的最愛可能從側邊欄改變，設定視窗開著時同步更新清單
    @objc private func settingsChanged() {
        reloadFavorites()
        reloadAliases()
        reloadHiddenApps()
        reloadStartFolders()
        updateNote?.stringValue = Self.updateText()
    }

    @objc private func windowClosed(_ note: Notification) {
        if note.object as? NSWindow === window { closed = true }
    }

    // MARK: - 建立視窗

    private func build(origin: NSPoint?) {
        let available = ScreenFit.availableHeight(for: self.window)
        let height = min(windowHeight, available - 32)   // 32：標題列
        // 最高的語言（德文、俄文）約 790。排版前量到的高度會偏低，所以用固定的門檻，不逐頁量
        maxPaneHeight = available < 800 ? 0 : .greatestFiniteMagnitude
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: windowWidth, height: height),
                              styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.title = L("Hopsheet Settings")
        window.isReleasedWhenClosed = false
        NotificationCenter.default.addObserver(self, selector: #selector(windowClosed(_:)),
                                               name: NSWindow.willCloseNotification, object: window)

        // 先給大小：從 0 開始的話，扣掉分頁的邊框後寬度會變負的
        let tabs = NSTabView(frame: NSRect(x: 0, y: 0, width: windowWidth, height: height))
        tabs.addTabViewItem(tab(L("General"), generalPane(), fill: false))
        tabs.addTabViewItem(tab(L("Sidebar"), sidebarPane(), fill: false))
        tabs.addTabViewItem(tab(L("Favorites"), favoritesPane(), fill: true))
        tabs.addTabViewItem(tab(L("Aliases"), aliasesPane(), fill: true))
        tabs.addTabViewItem(tab(L("Advanced"), advancedPane(), fill: false))
        tabs.selectTabViewItem(at: min(selectedTab, tabs.numberOfTabViewItems - 1))
        window.contentView = tabs

        if let origin = origin {
            window.setFrameOrigin(origin)
        } else {
            window.center()
        }
        self.window = window
        self.tabView = tabs
        reloadFavorites()
        reloadAliases()
        reloadHiddenApps()
        reloadStartFolders()
    }

    /// 換語言後重建整個視窗，保留目前的分頁與位置
    private func rebuild() {
        let old = window
        if let tabs = tabView, let item = tabs.selectedTabViewItem {
            selectedTab = tabs.indexOfTabViewItem(item)
        }
        build(origin: old?.frame.origin)
        window?.makeKeyAndOrderFront(nil)
        old?.orderOut(nil)
    }

    private func tab(_ title: String, _ content: NSView, fill: Bool) -> NSTabViewItem {
        let item = NSTabViewItem(identifier: title)
        item.label = title
        let container = NSView()
        content.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(content)
        var constraints = [
            content.topAnchor.constraint(equalTo: container.topAnchor, constant: 18),
            content.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 24)
        ]
        if fill {
            constraints += [
                content.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -24),
                content.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -18)
            ]
        } else {
            constraints += [
                content.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -24),
                content.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -18)
            ]
        }
        NSLayoutConstraint.activate(constraints)
        item.view = fill ? container : ScreenFit.wrap(container, maxHeight: maxPaneHeight)
        return item
    }

    /// 目前版本和上次檢查更新的時間
    private static func updateText() -> String {
        let lastChecked: String
        if let date = Updater.lastCheck {
            lastChecked = String(format: L("Last checked: %@"),
                                 DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short))
        } else {
            lastChecked = L("Never checked")
        }
        return String(format: L("Version %@ · from GitHub"), Updater.currentVersion) + " · " + lastChecked
    }

    // MARK: - 一般

    private func generalPane() -> NSView {
        // 語言
        let languageNames = [L("System Default")] + Localization.languages.map { $0.name }
        let currentIndex = (Localization.languages.firstIndex { $0.code == Store.language }).map { $0 + 1 } ?? 0
        let language = popup(languageNames, currentIndex) { [weak self] index in
            Store.language = index == 0 ? "" : Localization.languages[index - 1].code
            Localization.apply()
            Store.changed()
            // 等這次點選處理完，再用新語言重建視窗
            DispatchQueue.main.async { self?.rebuild() }
        }
        let relaunchNote = note(L("Some changes, such as right-to-left layout, apply after relaunching."))
        let relaunch = button(L("Relaunch Now")) { Relauncher.relaunch() }

        // 登入時啟動
        let login = checkbox(L("Launch at login"), LoginItem.isEnabled) { [weak self] on in
            do {
                try LoginItem.set(on)
            } catch {
                self?.showError(String(format: L("Could not change the login item: %@"),
                                       error.localizedDescription))
            }
        }

        // 快捷鍵
        let recorder = ShortcutRecorder(Store.shortcut)
        let shortcutHelp = L("Click, then press the new shortcut. Esc cancels, Delete turns it off.")
        let finderHelp = L("Sends the Open/Save dialog in front to the frontmost Finder window, without a menu.")
        let shortcutNote = NSTextField(wrappingLabelWithString: shortcutHelp)
        let finderNote = NSTextField(wrappingLabelWithString: finderHelp)
        let searchHelp = L("Opens Search Folders directly, without the menu. Press it again to close.")
        let searchNote = NSTextField(wrappingLabelWithString: searchHelp)
        for note in [shortcutNote, finderNote, searchNote] {
            note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            note.textColor = .secondaryLabelColor
        }
        let show: (NSTextField, String, Bool) -> Void = { field, text, warning in
            field.stringValue = text
            field.textColor = warning ? .systemRed : .secondaryLabelColor
        }
        // 註冊失敗 > 很多 App 在用的組合 > 一般說明
        let describe: (Shortcut?, UInt32, NSTextField, String) -> Void = { shortcut, id, field, help in
            if HotKeyStatus.failed.contains(id) {
                show(field, L("This shortcut can't be used. Try another one."), true)
            } else if let shortcut, shortcut.isCommonAppShortcut {
                show(field, String(format: L("Many apps use %@ themselves. As a global shortcut it stops working in every app. Consider adding ⌃ or ⌥."), shortcut.label), true)
            } else {
                show(field, help, false)
            }
        }
        recorder.onChange = { shortcut in
            Store.shortcut = shortcut
            Store.changed()   // 這裡會重新註冊快捷鍵
            describe(shortcut, HotKeyStatus.menuID, shortcutNote, shortcutHelp)
        }
        recorder.onRejected = {
            show(shortcutNote, L("Include ⌃, ⌥ or ⌘ (F keys work alone)."), true)
        }
        // 第二組：直接跳到最前面的 Finder 視窗
        let finderRecorder = ShortcutRecorder(Store.finderShortcut)
        finderRecorder.onChange = { shortcut in
            Store.finderShortcut = shortcut
            Store.changed()
            describe(shortcut, HotKeyStatus.finderID, finderNote, finderHelp)
        }
        finderRecorder.onRejected = {
            show(finderNote, L("Include ⌃, ⌥ or ⌘ (F keys work alone)."), true)
        }
        // 第三組：直接打開搜尋資料夾
        let searchRecorder = ShortcutRecorder(Store.searchShortcut)
        searchRecorder.onChange = { shortcut in
            Store.searchShortcut = shortcut
            Store.changed()
            describe(shortcut, HotKeyStatus.searchID, searchNote, searchHelp)
        }
        searchRecorder.onRejected = {
            show(searchNote, L("Include ⌃, ⌥ or ⌘ (F keys work alone)."), true)
        }
        // 打開設定時，已經設好的組合也檢查一次
        describe(Store.searchShortcut, HotKeyStatus.searchID, searchNote, searchHelp)
        describe(Store.shortcut, HotKeyStatus.menuID, shortcutNote, shortcutHelp)
        describe(Store.finderShortcut, HotKeyStatus.finderID, finderNote, finderHelp)
        let reset = button(L("Reset")) {
            Store.shortcut = .default
            Store.changed()
            recorder.set(.default)
            describe(.default, HotKeyStatus.menuID, shortcutNote, shortcutHelp)
        }
        let shortcut = row([recorder, reset])

        let folderKeys = checkbox("\(leftToRight("⌘1–⌘9, ⌘0")) (\(L("Favorites")) · \(L("Recent")) · \(L("Finder Windows")))", Store.folderShortcuts) { on in
            Store.folderShortcuts = on
            Store.changed()
        }

        let folderKeysNote = note(L("⌘ and a number works while an Open or Save dialog is in front. Anywhere else, use ⌃⌥ and the same number."))

        // Finder 工具列按鈕：一鍵加入（會重新啟動 Finder），或打開放小 App 的資料夾自己按住 ⌘ 拖
        let toolbarNote = note("")
        let describeToolbar = {
            toolbarNote.stringValue = FinderToolbar.isInFinderToolbar
                ? L("The button is in the Finder toolbar. Click it to add the current folder to Favorites, copy its path, or go to a recent or favorite folder.")
                : L("Adds a Hopsheet button to Finder's toolbar. Click it to add the current folder to Favorites, copy its path, or go to a recent or favorite folder.")
        }
        describeToolbar()
        let addToolbar = button(L("Add to Finder Toolbar")) { [weak self] in
            guard !FinderToolbar.isInFinderToolbar else { describeToolbar(); return }
            let alert = NSAlert()
            alert.messageText = L("Restart Finder to add the button?")
            alert.informativeText = L("Finder reads its toolbar only when it starts, so it will quit and open again. Your Finder windows will reopen.")
            alert.addButton(withTitle: L("Restart Finder"))
            alert.addButton(withTitle: L("Cancel"))
            guard let window = self?.window else { return }
            alert.beginSheetModal(for: window) { response in
                guard response == .alertFirstButtonReturn else { return }
                if !FinderToolbar.addToFinderToolbar() { NSSound.beep() }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { describeToolbar() }
            }
        }
        let manualToolbar = button(L("Show in Finder…")) {
            FinderToolbar.installHelper()
            NSWorkspace.shared.activateFileViewerSelecting([FinderToolbar.installedHelper])
        }
        manualToolbar.toolTip = L("Hold ⌘ and drag “Hopsheet” from that Finder window into the Finder toolbar.")
        let toolbarButton = row([addToolbar, manualToolbar])

        // 更新
        let autoUpdate = checkbox(L("Check for updates automatically"), Updater.autoCheck) { on in
            Updater.autoCheck = on
        }
        let checkNow = button(L("Check Now")) { Updater.check(userInitiated: true) }
        let updateNote = note(Self.updateText())
        self.updateNote = updateNote

        return grid([
            [label(L("Language:")), language],
            [empty(), relaunchNote],
            [empty(), relaunch],
            [empty(), spacer()],
            [empty(), login],
            [empty(), spacer()],
            [label(L("Keyboard shortcut:")), shortcut],
            [empty(), shortcutNote],
            [empty(), spacer()],
            [label(L("Folder shortcuts:")), folderKeys],
            [empty(), folderKeysNote],
            [empty(), spacer()],
            [label(L("Jump to Finder window:")), finderRecorder],
            [empty(), finderNote],
            [empty(), spacer()],
            [label(L("Search Folders:")), searchRecorder],
            [empty(), searchNote],
            [empty(), spacer()],
            [label(L("Finder toolbar:")), toolbarButton],
            [empty(), toolbarNote],
            [empty(), spacer()],
            [label(L("Updates:")), row([checkNow, autoUpdate])],
            [empty(), updateNote]
        ])
    }

    // MARK: - 側邊欄

    private func sidebarPane() -> NSView {
        let show = checkbox(L("Show Sidebar Next to Save Dialogs"), Store.showSidebar) { on in
            Store.showSidebar = on
            Store.changed()
        }

        let position = popup([L("Automatic"), L("Right"), L("Left")], Store.sidebarPosition) { index in
            Store.sidebarPosition = index
            Store.changed()
        }

        let widthValue = label("\(Store.sidebarWidth) pt")
        let width = NSSlider(value: Double(Store.sidebarWidth), minValue: 180, maxValue: 360,
                             target: nil, action: nil)
        width.isContinuous = true
        width.widthAnchor.constraint(equalToConstant: 200).isActive = true
        bind(width) { control in
            let value = Int((control.doubleValue / 10).rounded()) * 10
            guard value != Store.sidebarWidth else { return }   // 拖動時會一直呼叫，沒變就不用重排
            Store.sidebarWidth = value
            widthValue.stringValue = "\(value) pt"
            Store.changed()
        }

        let sections = NSStackView(views: [
            checkbox(L("Favorites"), Store.showFavoritesSection) { on in
                Store.showFavoritesSection = on
                Store.changed()
            },
            checkbox(L("Recent"), Store.showRecentSection) { on in
                Store.showRecentSection = on
                Store.changed()
            },
            checkbox(L("Finder Windows"), Store.showFinderSection) { on in
                Store.showFinderSection = on
                Store.changed()
            }
        ])
        sections.orientation = .vertical
        sections.alignment = .leading
        sections.spacing = 6

        let countValue = label("\(Store.recentLimit)")
        let stepper = NSStepper()
        stepper.minValue = 3
        stepper.maxValue = 20
        stepper.increment = 1
        stepper.valueWraps = false
        stepper.integerValue = Store.recentLimit
        bind(stepper) { control in
            let value = control.integerValue
            Store.recentLimit = value
            countValue.stringValue = "\(value)"
            Store.changed()
        }

        let finderRecent = checkbox(L("Include Finder's recent folders"), Store.includeFinderRecent) { on in
            Store.includeFinderRecent = on
            Store.changed()
        }

        let perApp = checkbox(L("List folders used in the current app first"), Store.recentPerApp) { on in
            Store.recentPerApp = on
            Store.changed()
        }

        let hiddenApps = NSStackView()
        hiddenApps.orientation = .vertical
        hiddenApps.alignment = .leading
        hiddenApps.spacing = 4
        hiddenAppsList = hiddenApps

        return grid([
            [empty(), show],
            [label(L("Sidebar hidden in:")), hiddenApps],
            [empty(), spacer()],
            [label(L("Position:")), position],
            [label(L("Width:")), row([width, widthValue])],
            [label(L("Show sections:")), sections],
            [empty(), spacer()],
            [label(L("Recent folders to show:")), row([countValue, stepper])],
            [empty(), finderRecent],
            [empty(), perApp]
        ])
    }

    /// 在哪些 App 隱藏了側邊欄（從選單列選單設定），每個都可以移除
    private func reloadStartFolders() {
        guard let list = startFoldersList else { return }
        for view in list.arrangedSubviews { view.removeFromSuperview() }
        let map = Store.appStartFolders
        if map.isEmpty {
            list.addArrangedSubview(note(L("(None)")))
            return
        }
        for (bundleID, path) in map.sorted(by: { Store.appName(for: $0.key) < Store.appName(for: $1.key) }) {
            let text = label(Store.appName(for: bundleID) + " → " + leftToRight((path as NSString).abbreviatingWithTildeInPath))
            text.lineBreakMode = .byTruncatingMiddle
            text.toolTip = path
            text.widthAnchor.constraint(lessThanOrEqualToConstant: 300).isActive = true
            let remove = button(L("Remove")) {
                DispatchQueue.main.async { Store.setStartFolder(nil, for: bundleID) }
            }
            list.addArrangedSubview(row([text, remove]))
        }
    }

    private func reloadHiddenApps() {
        guard let list = hiddenAppsList else { return }
        for view in list.arrangedSubviews { view.removeFromSuperview() }
        let apps = Store.sidebarHiddenApps
        if apps.isEmpty {
            list.addArrangedSubview(note(L("(None)")))
            return
        }
        for bundleID in apps {
            var name = bundleID
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                name = FileManager.default.displayName(atPath: url.path)
                if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
            }
            let remove = button(L("Remove")) {
                // 等按鈕事件處理完再更新清單（會移除這顆按鈕）
                DispatchQueue.main.async { Store.toggleSidebarHidden(bundleID) }
            }
            list.addArrangedSubview(row([label(name), remove]))
        }
    }

    // MARK: - 我的最愛

    private func favoritesPane() -> NSView {
        let list = NSStackView()
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 4
        list.translatesAutoresizingMaskIntoConstraints = false
        favoritesList = list

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(list)

        let scroll = FolderDropScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.documentView = document

        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.widthAnchor.constraint(equalTo: clip.widthAnchor),
            list.topAnchor.constraint(equalTo: document.topAnchor, constant: 8),
            list.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 8),
            list.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -8),
            list.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -8)
        ])

        let add = button(L("Add Favorites…")) { [weak self] in self?.addFavorites() }
        let export = button(L("Export Favorites…")) { [weak self] in self?.exportFavorites() }
        let importButton = button(L("Import Favorites…")) { [weak self] in self?.importFavorites() }
        let buttons = row([add, export, importButton])

        // 從 Finder 把資料夾拖進清單就加入（拖到選單列圖示容易碰到螢幕上緣、觸發 Mission Control）
        scroll.onDrop = { [weak self] folders in
            let new = folders.filter { !Store.favorites.contains($0) }
            if !new.isEmpty {
                Store.favorites += new
                Store.changed()
            }
            self?.reloadFavorites()
        }
        let dropNote = NSTextField(wrappingLabelWithString: L("Tip: drag folders from Finder into this list to add them."))
        dropNote.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        dropNote.textColor = .secondaryLabelColor

        let pane = NSStackView(views: [scroll, buttons, dropNote])
        pane.orientation = .vertical
        pane.alignment = .leading
        pane.spacing = 12
        scroll.widthAnchor.constraint(equalTo: pane.widthAnchor).isActive = true
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        return pane
    }

    // MARK: 別名分頁

    private func aliasesPane() -> NSView {
        let list = NSStackView()
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 4
        list.translatesAutoresizingMaskIntoConstraints = false
        aliasesList = list
        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(list)
        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.documentView = document
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.widthAnchor.constraint(equalTo: clip.widthAnchor),
            list.topAnchor.constraint(equalTo: document.topAnchor, constant: 8),
            list.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 8),
            list.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -8),
            list.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -8)
        ])
        let intro = NSTextField(wrappingLabelWithString: L("Give folders short aliases, then type an alias in Search Folders (press F in the shortcut menu) to find them first."))
        intro.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        intro.textColor = .secondaryLabelColor
        let add = button(L("Add Alias…")) { [weak self] in self?.addAlias() }
        let pane = NSStackView(views: [intro, scroll, row([add])])
        pane.orientation = .vertical
        pane.alignment = .leading
        pane.spacing = 12
        intro.widthAnchor.constraint(equalTo: pane.widthAnchor).isActive = true
        scroll.widthAnchor.constraint(equalTo: pane.widthAnchor).isActive = true
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        return pane
    }

    private func addAlias() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L("Choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        AliasEditor.prompt(for: url.path, sheetFor: window)
    }

    private func reloadAliases() {
        guard let list = aliasesList else { return }
        for view in list.arrangedSubviews { view.removeFromSuperview() }
        let all = Store.folderAliases.sorted { Store.displayName(for: $0.key).localizedStandardCompare(Store.displayName(for: $1.key)) == .orderedAscending }
        if all.isEmpty {
            list.addArrangedSubview(note(L("No aliases yet.")))
            return
        }
        for (path, aliases) in all {
            let image = Folders.icon(for: path)
            image.size = NSSize(width: 18, height: 18)
            let icon = NSImageView(image: image)
            icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
            let tags = NSTextField(labelWithString: aliases.joined(separator: ", "))
            tags.font = .systemFont(ofSize: 13, weight: .semibold)
            tags.textColor = .controlAccentColor
            tags.lineBreakMode = .byTruncatingTail
            let exists = PathCheck.exists(path)
            let location = NSTextField(labelWithString: leftToRight((path as NSString).abbreviatingWithTildeInPath) + (exists ? "" : "  ⚠️ " + L("Folder not found")))
            location.font = .systemFont(ofSize: 11)
            location.textColor = .secondaryLabelColor
            location.lineBreakMode = .byTruncatingMiddle
            let text = NSStackView(views: [tags, location])
            text.orientation = .vertical
            text.alignment = .leading
            text.spacing = 0
            for v in [text, tags, location] { v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
            let edit = symbolButton("pencil", L("Edit Aliases…")) { [weak self] in AliasEditor.prompt(for: path, sheetFor: self?.window) }
            let remove = button(L("Remove")) { DispatchQueue.main.async { Store.setAliases([], for: path) } }
            remove.setContentCompressionResistancePriority(.required, for: .horizontal)
            remove.setContentHuggingPriority(.required, for: .horizontal)
            let line = NSStackView(views: [icon, text, edit, remove])
            line.orientation = .horizontal
            line.spacing = 8
            text.setHuggingPriority(.init(1), for: .horizontal)
            list.addArrangedSubview(line)
            line.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true
        }
    }

    private func reloadFavorites() {
        guard let list = favoritesList else { return }
        for view in list.arrangedSubviews { view.removeFromSuperview() }
        Store.repairFavorites()
        let favorites = Store.favorites
        if favorites.isEmpty {
            list.addArrangedSubview(note(L("No favorites yet.")))
            return
        }
        for (index, path) in favorites.enumerated() {
            let image = Folders.icon(for: path)
            image.size = NSSize(width: 18, height: 18)
            let icon = NSImageView(image: image)
            icon.widthAnchor.constraint(equalToConstant: 18).isActive = true

            let name = NSTextField(labelWithString: Store.displayName(for: path))
            name.lineBreakMode = .byTruncatingTail
            let location = NSTextField(labelWithString: (path as NSString).abbreviatingWithTildeInPath)
            location.font = .systemFont(ofSize: 11)
            location.textColor = .secondaryLabelColor
            location.lineBreakMode = .byTruncatingMiddle
            let text = NSStackView(views: [name, location])
            text.orientation = .vertical
            text.alignment = .leading
            text.spacing = 0
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            location.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let remove = button(L("Remove")) {
                Store.favorites = Store.favorites.filter { $0 != path }
                // 等按鈕事件處理完，再更新清單（會移除這顆按鈕）
                DispatchQueue.main.async { Store.changed() }
            }
            remove.setContentCompressionResistancePriority(.required, for: .horizontal)
            remove.setContentHuggingPriority(.required, for: .horizontal)

            // 調整順序：側邊欄與選單裡的我的最愛也照這個順序
            let rename = symbolButton("pencil", L("Rename…")) { FavoriteRenamer.prompt(for: path) }
            let up = symbolButton("chevron.up", L("Move Up")) { Self.moveFavorite(path, by: -1) }
            up.isEnabled = index > 0
            let down = symbolButton("chevron.down", L("Move Down")) { Self.moveFavorite(path, by: 1) }
            down.isEnabled = index < favorites.count - 1

            let line = NSStackView(views: [icon, text, rename, up, down, remove])
            line.orientation = .horizontal
            line.spacing = 8
            line.setHuggingPriority(.defaultLow, for: .horizontal)
            text.setHuggingPriority(.init(1), for: .horizontal)
            list.addArrangedSubview(line)
            line.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true
        }
    }

    private func exportFavorites() { export(named: "Hopsheet Favorites.json", includeSettings: false) }
    private func exportAll() { export(named: "Hopsheet Settings.json", includeSettings: true) }

    private func importAll() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            // 只有我的最愛的檔案沒有設定可以取代，不用確認
            if try FavoritesFile.hasSettings(at: url) {
                let confirm = NSAlert()
                confirm.messageText = L("Replace the settings on this Mac?")
                confirm.informativeText = L("Favorites, aliases and start folders are added to the ones you have. Other settings are replaced. For items in both, the name, order and start folder come from the file.")
                confirm.addButton(withTitle: L("Import"))
                confirm.addButton(withTitle: L("Cancel"))
                guard confirm.runModal() == .alertFirstButtonReturn else { return }
            }
            let result = try FavoritesFile.importFavorites(from: url, includeSettings: true)
            Localization.apply()
            Store.changed()
            let done = NSAlert()
            done.messageText = L("Import finished")
            done.informativeText = String(format: L("New favorites: %1$d. Folders not found on this Mac: %2$d."),
                                          result.added, result.missing)
            done.addButton(withTitle: L("Close"))
            done.runModal()
            DispatchQueue.main.async { [weak self] in self?.rebuild() }
        } catch {
            showError(L("Could not read this file."))
        }
    }

    private func export(named name: String, includeSettings: Bool) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try FavoritesFile.export(to: url, includeSettings: includeSettings)
        } catch {
            showError(String(format: L("Could not save the file: %@"), error.localizedDescription))
        }
    }

    private func importFavorites() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let result = try FavoritesFile.importFavorites(from: url)
            let alert = NSAlert()
            alert.messageText = String(format: L("Imported: %1$d. Not found on this Mac: %2$d."),
                                       result.added, result.missing)
            alert.addButton(withTitle: L("Close"))
            alert.runModal()
        } catch {
            showError(L("Could not read this file."))
        }
    }

    private static func moveFavorite(_ path: String, by offset: Int) {
        var list = Store.favorites
        guard let from = list.firstIndex(of: path) else { return }
        let to = from + offset
        guard list.indices.contains(to) else { return }
        list.swapAt(from, to)
        Store.favorites = list
        // 等按鈕事件處理完再更新清單（會重建這些按鈕）
        DispatchQueue.main.async { Store.changed() }
    }

    private func symbolButton(_ symbol: String, _ label: String, _ handler: @escaping () -> Void) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage()
        let button = NSButton(image: image, target: nil, action: nil)
        button.bezelStyle = .accessoryBarAction
        button.toolTip = label
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.widthAnchor.constraint(equalToConstant: 32).isActive = true
        bind(button) { _ in handler() }
        return button
    }

    private func addFavorites() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = L("Add to Favorites")
        guard panel.runModal() == .OK else { return }
        var list = Store.favorites
        for url in panel.urls where !list.contains(url.path) {
            list.append(url.path)
        }
        Store.favorites = list
        Store.changed()
    }

    // MARK: - 進階

    private func advancedPane() -> NSView {
        let speed = popup([L("Fast"), L("Normal"), L("Slow")], Store.jumpSpeed) { index in
            Store.jumpSpeed = index
            Store.changed()
        }
        let speedNote = note(L("Choose Slow if the dialog sometimes doesn't jump."))

        let clipboard = checkbox(L("Restore clipboard after jumping"), Store.restoreClipboard) { on in
            Store.restoreClipboard = on
            Store.changed()
        }

        let clickFinder = checkbox(L("Click a Finder window to send the dialog there"), Store.clickFinderToJump) { on in
            Store.clickFinderToJump = on
            Store.changed()
        }

        let learn = checkbox(L("Add folders I save to or open from to Recent"), Store.learnSavedFolders) { on in
            Store.learnSavedFolders = on
            Store.changed()
        }

        let tabs = checkbox(L("Open folders in a new tab when a Finder window is open"), Store.openInTabs) { on in
            Store.openInTabs = on
            Store.changed()
        }

        let clear = button(L("Clear Recent History")) {
            Store.clearHistory()
            Store.changed()
        }
        let unhide = button(L("Show Removed Recent Folders Again")) {
            Store.hiddenRecent = []
            Store.changed()
        }

        let reset = button(L("Reset All Settings…")) { [weak self] in self?.confirmReset() }

        let startFolders = NSStackView()
        startFolders.orientation = .vertical
        startFolders.alignment = .leading
        startFolders.spacing = 4
        startFoldersList = startFolders
        let startNote = NSTextField(wrappingLabelWithString: L("To add one, right-click a folder in the sidebar while that app's dialog is open."))
        startNote.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        startNote.textColor = .secondaryLabelColor

        return grid([
            [label(L("Jump speed:")), speed],
            [empty(), speedNote],
            [empty(), spacer()],
            [empty(), clipboard],
            [empty(), clickFinder],
            [empty(), learn],
            [empty(), tabs],
            [empty(), spacer()],
            [empty(), clear],
            [empty(), unhide],
            [empty(), reset],
            [empty(), spacer()],
            [empty(), button(L("Export All Settings…")) { [weak self] in self?.exportAll() }],
            [empty(), button(L("Import All Settings…")) { [weak self] in self?.importAll() }],
            [empty(), spacer()],
            [label(L("Start folders:")), startFolders],
            [empty(), startNote],
            [empty(), spacer()],
            [empty(), button(L("Uninstall Hopsheet…")) { Uninstaller.confirmAndRun() }]
        ])
    }

    private func confirmReset() {
        let alert = NSAlert()
        alert.messageText = L("Reset all settings?")
        alert.informativeText = L("Favorites are kept.")
        alert.addButton(withTitle: L("Reset"))
        alert.addButton(withTitle: L("Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Store.resetSettings()
        Localization.apply()
        Store.changed()
        DispatchQueue.main.async { [weak self] in self?.rebuild() }
    }

    private func showError(_ text: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = text
        alert.addButton(withTitle: L("Close"))
        alert.runModal()
        DispatchQueue.main.async { [weak self] in self?.rebuild() }   // 讓勾選框回到實際狀態
    }

    // MARK: - 小工具

    private func bind(_ control: NSControl, _ handler: @escaping (NSControl) -> Void) {
        let action = ControlAction(handler)
        // 讓動作跟著按鈕一起存在：清單重建、舊按鈕消失時它也會被釋放，不會越積越多
        objc_setAssociatedObject(control, &ControlAction.key, action, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        control.target = action
        control.action = #selector(ControlAction.run(_:))
    }

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: text)
    }

    private func note(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: 11)
        field.textColor = .secondaryLabelColor
        field.preferredMaxLayoutWidth = 320
        return field
    }

    private func empty() -> NSView { NSGridCell.emptyContentView }

    private func spacer() -> NSView {
        let view = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: 4).isActive = true
        return view
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.spacing = 8
        return stack
    }

    private func checkbox(_ title: String, _ isOn: Bool, _ change: @escaping (Bool) -> Void) -> NSButton {
        let box = NSButton(checkboxWithTitle: title, target: nil, action: nil)
        box.state = isOn ? .on : .off
        bind(box) { control in change((control as? NSButton)?.state == .on) }
        return box
    }

    private func popup(_ items: [String], _ selected: Int, _ change: @escaping (Int) -> Void) -> NSPopUpButton {
        let menuButton = NSPopUpButton(frame: .zero, pullsDown: false)
        for title in items {
            menuButton.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: ""))
        }
        menuButton.selectItem(at: max(0, min(selected, items.count - 1)))
        bind(menuButton) { control in
            change((control as? NSPopUpButton)?.indexOfSelectedItem ?? 0)
        }
        return menuButton
    }

    private func button(_ title: String, _ handler: @escaping () -> Void) -> NSButton {
        let button = NSButton(title: title, target: nil, action: nil)
        button.bezelStyle = .rounded
        bind(button) { _ in handler() }
        return button
    }

    private func grid(_ rows: [[NSView]]) -> NSGridView {
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 10
        grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        return grid
    }
}
