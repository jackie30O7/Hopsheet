// Sidebar.swift — 對話框旁邊的側邊欄：外觀、偵測、貼齊、點 Finder 視窗跳轉
// Sidebar.swift — the sidebar beside dialogs: views, detection, placement, click-a-Finder-window

import Cocoa
import os

// MARK: - 小工具：帶閉包的選單項目

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func run() { handler() }
}

// MARK: - 側邊欄的一列（資料夾）

final class RowView: NSView {
    let path: String
    /// 這一列的快捷鍵，例如「⌘1」；沒有就是 nil
    let shortcut: String?
    var onClick: ((String) -> Void)?
    var menuProvider: ((String) -> NSMenu)?
    /// 游標移到右邊的 › 時跳出的子資料夾選單
    var subfolderMenuProvider: ((String) -> NSMenu)?
    /// 可以上下拖曳排序的列（我的最愛）才有：拖曳中每次移動呼叫一次，放開時 ended = true
    var onDrag: ((RowView, NSPoint, _ ended: Bool) -> Void)?
    /// 給旁白用的上移（-1）、下移（1）
    var onMove: ((Int) -> Void)?
    private var dragging = false { didSet { alphaValue = dragging ? 0.4 : 1 } }
    private var hovering = false {
        didSet {
            needsDisplay = true
            if hovering, hasSubfolders == nil {
                // 網路磁碟讀資料夾可能很慢：不先檢查，直接顯示 ›。
                // 其他的在背景檢查，很慢（硬碟睡著、iCloud 還沒下載）時也先顯示 ›，有答案再更新
                hasSubfolders = SubfolderMenu.readInBackground(waitAtMost: 0.05) { [path] in
                    !SubfolderMenu.isLocal(path) || SubfolderMenu.hasSubfolders(path)
                } late: { [weak self] in
                    guard let self else { return }
                    self.hasSubfolders = $0
                    self.chevron.isHidden = !(self.hovering && $0)
                } ?? true
            }
            chevron.isHidden = !(hovering && hasSubfolders == true)
            if !hovering { cancelSubfolderTimer() }
        }
    }
    /// 第一次移過去才檢查，避免每次重建側邊欄都去讀資料夾
    private var hasSubfolders: Bool?
    private let chevron = NSImageView()
    private var subfolderTimer: Timer?
    /// 選單剛關掉、游標還停在 › 上：等游標離開 › 才可以再展開
    private var waitForLeave = false

    func resetHover() {
        hovering = false
        waitForLeave = false
    }
    /// 右邊這麼寬的範圍算是「移到 › 上」
    private static let chevronZone: CGFloat = 26
    /// 阿拉伯文等由右到左的版面，› 在左邊
    private var rightToLeft: Bool { userInterfaceLayoutDirection == .rightToLeft }

    /// 找不到這個資料夾：顯示成淡色，並在提示裡說明
    private let isMissing: Bool

    init(path: String, shortcut: String? = nil, isMissing: Bool = false) {
        self.path = path
        self.isMissing = isMissing
        self.shortcut = shortcut
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        // 找不到時系統會給文件的圖示，改用一般的資料夾圖示
        let image = isMissing ? NSWorkspace.shared.icon(for: .folder) : Folders.icon(for: path)
        image.size = NSSize(width: 16, height: 16)
        let icon = NSImageView(image: image)
        let name = NSTextField(labelWithString: Store.displayName(for: path))
        name.font = .systemFont(ofSize: 13)
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        toolTip = (path as NSString).abbreviatingWithTildeInPath
        if isMissing {
            toolTip = L("Folder not found") + "\n" + (toolTip ?? "")
            name.textColor = .tertiaryLabelColor
            icon.alphaValue = 0.4
            hasSubfolders = false
        }

        chevron.image = NSImage(systemSymbolName: "chevron.forward", accessibilityDescription: L("Subfolders"))
        chevron.contentTintColor = .secondaryLabelColor
        chevron.isHidden = true

        // 快捷鍵提示：名稱太長時截短名稱，不截快捷鍵
        let keys = NSTextField(labelWithString: shortcut ?? "")
        keys.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        keys.textColor = .secondaryLabelColor
        keys.baseWritingDirection = .leftToRight   // 阿拉伯文等版面裡也是「⌘1」，不是「1⌘」
        keys.setContentCompressionResistancePriority(.required, for: .horizontal)
        keys.setContentHuggingPriority(.required, for: .horizontal)

        for view in [icon, name, keys, chevron] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 24),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            name.trailingAnchor.constraint(lessThanOrEqualTo: keys.leadingAnchor, constant: -4),
            keys.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -4),
            keys.centerYAnchor.constraint(equalTo: centerYAnchor),
            name.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 10)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: 旁白（VoiceOver）：整列是一個按鈕，唸出資料夾名稱，可以按、可以叫出選單和子資料夾

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { Store.displayName(for: path) }
    override func accessibilityHelp() -> String? {
        [isMissing ? L("Folder not found") : nil, shortcut, (path as NSString).abbreviatingWithTildeInPath].compactMap { $0 }.joined(separator: ", ")
    }
    override func accessibilityChildren() -> [Any]? { [] }

    override func accessibilityPerformPress() -> Bool {
        guard let onClick else { return false }
        // 先回覆旁白，再跳轉或跳出選單，免得旁白等到逾時
        DispatchQueue.main.async { [path] in onClick(path) }
        return true
    }

    override func accessibilityPerformShowMenu() -> Bool {
        guard menuProvider != nil else { return false }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window?.isVisible == true, let menu = self.menuProvider?(self.path) else { return }
            menu.popUp(positioning: nil, at: NSPoint(x: self.bounds.minX, y: self.bounds.midY), in: self)
        }
        return true
    }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        var actions: [NSAccessibilityCustomAction] = []
        if subfolderMenuProvider != nil {
            actions.append(NSAccessibilityCustomAction(name: L("Subfolders")) { [weak self] in
                DispatchQueue.main.async { self?.showSubfolders() }
                return true
            })
        }
        if let onMove {
            actions.append(NSAccessibilityCustomAction(name: L("Move Up")) { DispatchQueue.main.async { onMove(-1) }; return true })
            actions.append(NSAccessibilityCustomAction(name: L("Move Down")) { DispatchQueue.main.async { onMove(1) }; return true })
        }
        return actions.isEmpty ? nil : actions
    }

    // 整列都當成可點的區域，第一下點擊就有效（視窗不必先被啟用）
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let onChevron = hasSubfolders == true && (rightToLeft
            ? point.x <= bounds.minX + Self.chevronZone : point.x >= bounds.maxX - Self.chevronZone)
        if onChevron {
            guard subfolderTimer == nil, !waitForLeave else { return }
            // 稍等一下再展開，游標只是路過時不會跳出來
            subfolderTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.showSubfolders() }
            }
        } else {
            waitForLeave = false
            cancelSubfolderTimer()
        }
    }

    private func cancelSubfolderTimer() {
        subfolderTimer?.invalidate()
        subfolderTimer = nil
    }

    private func showSubfolders() {
        subfolderTimer = nil
        // 側邊欄剛好收起來了（對話框關掉）就不要跳出選單
        guard window?.isVisible == true, let menu = subfolderMenuProvider?(path) else { return }
        // 從這一列的右上角往外展開，和一般選單的子選單一樣
        menu.popUp(positioning: nil, at: NSPoint(x: rightToLeft ? bounds.minX : bounds.maxX, y: isFlipped ? bounds.minY : bounds.maxY), in: self)
        waitForLeave = true
        // 選單關掉後，依游標現在的位置更新外觀
        if let window {
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            hovering = bounds.contains(point)
        }
    }
    override func mouseDown(with event: NSEvent) {
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let onDrag else { return }
        // 上下移出這一列才算拖曳；還在這一列裡就放開，不管手怎麼晃都算點
        let y = convert(event.locationInWindow, from: nil).y
        if !dragging, y >= bounds.minY, y <= bounds.maxY { return }
        if !dragging {
            dragging = true
            hovering = false
        }
        autoscroll(with: event)
        onDrag(self, event.locationInWindow, false)
    }

    override func mouseUp(with event: NSEvent) {
        if dragging {
            dragging = false
            onDrag?(self, event.locationInWindow, true)
            return
        }
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick?(path)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = menuProvider?(path) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering else { return }
        // 系統設定開了「增加對比」時，底色加深並加上外框
        let strong = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        NSColor.controlAccentColor.withAlphaComponent(strong ? 0.5 : 0.3).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        if strong {
            NSColor.labelColor.setStroke()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 5, yRadius: 5).stroke()
        }
    }
}

/// 區塊的標題。點一下收合或展開；收合時後面顯示有幾個
final class SectionHeader: NSView {
    private let title: String
    private let isCollapsed: Bool
    private let onToggle: () -> Void

    init(title: String, collapsedCount: Int?, onToggle: @escaping () -> Void) {
        self.title = title
        isCollapsed = collapsedCount != nil
        self.onToggle = onToggle
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let label = NSTextField(labelWithString: title + (collapsedCount.map { " (\($0))" } ?? ""))
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let symbol = NSImage(systemSymbolName: isCollapsed ? "chevron.forward" : "chevron.down", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 8, weight: .semibold))
        let chevron = NSImageView(image: symbol ?? NSImage())
        chevron.contentTintColor = .tertiaryLabelColor
        for view in [label, chevron] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor), label.bottomAnchor.constraint(equalTo: bottomAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -4),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor), chevron.widthAnchor.constraint(equalToConstant: 10),
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onToggle() }
    }

    // 旁白：唸成可以展開的標題
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .disclosureTriangle }
    override func accessibilityLabel() -> String? { title }
    override func accessibilityValue() -> Any? { isCollapsed ? 0 : 1 }
    override func accessibilityChildren() -> [Any]? { [] }
    override func accessibilityPerformPress() -> Bool {
        DispatchQueue.main.async { [onToggle] in onToggle() }
        return true
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - 側邊欄視窗：不搶焦點、浮在最上層

final class SidebarPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 記住哪些 App 目前的對話框已經跳過起始資料夾。每個 App 分開記：
/// 兩個 App 都開著對話框時，切過去再切回來不可以再跳一次，會蓋掉使用者已經選好的位置
struct StartFolderTracker {
    /// App → 對話框從什麼時候開始看不到（nil = 還看得到）
    private var seen: [pid_t: TimeInterval?] = [:]

    /// 這個 App 在最前面時呼叫。回傳 true 代表這是新開的對話框
    mutating func isNewDialog(pid: pid_t, open: Bool, now: TimeInterval) -> Bool {
        if open {
            let isNew = seen[pid] == nil
            if isNew, seen.count > 100 { seen.removeAll() }
            seen.updateValue(nil, forKey: pid)
            return isNew
        }
        guard let missingSince = seen[pid] else { return false }
        // 跳轉時「前往資料夾」小視窗會暫時蓋住對話框，要連續看不到一段時間才算真的關了，不然會一跳再跳
        if let missingSince {
            if now - missingSince > 1.5 { seen.removeValue(forKey: pid) }
        } else {
            seen.updateValue(now, forKey: pid)
        }
        return false
    }
}

// MARK: - 側邊欄控制：偵測對話框、貼齊、更新內容

@MainActor
final class SidebarController: NSObject {
    private let panel = SidebarPanel(contentRect: NSRect(x: 0, y: 0, width: 230, height: 400),
                                     styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
    private let stack = NSStackView()
    private var timer: Timer?
    private var pollInterval: TimeInterval = 0
    private var shownFolders: [String] = []
    /// 側邊欄開著時，畫面上由上到下的資料夾；沒開著是 nil
    var visibleFolders: [String]? { panel.isVisible ? shownFolders : nil }
    /// 我的最愛那一區的列；拖曳排序時用來算要放到哪裡
    private var favoriteRows: [RowView] = []
    /// 正在拖曳排序：先不要重建清單，不然拖著的那一列會消失
    private var reordering = false
    /// 拖曳中卻發現滑鼠已經放開，是從什麼時候開始的
    private var releasedSince: TimeInterval?
    private let insertionLine = NSView()
    /// 前面有沒有存檔／開啟視窗；改變時通知（⌘1–⌘9 只在有的時候註冊）
    private(set) var dialogOpen = false {
        didSet { if dialogOpen != oldValue { onDialogChange?() } }
    }
    var onDialogChange: (() -> Void)?
    private let watcher = FrontAppWatcher()
    /// 側邊欄顯示時每 0.2 秒檢查，好跟著對話框移動；沒顯示時靠事件通知，再加每 0.5 秒的保險檢查
    private static let visibleInterval: TimeInterval = 0.2
    private static let idleInterval: TimeInterval = 0.5
    private var lastFrame = NSRect.zero
    private var lastData: [[String]] = []
    private var finderCache: [String] = []
    private var recentCache: [String] = []
    /// recentCache 是替哪個 App 讀的：從一個 App 的對話框直接切到另一個時要重讀
    private var recentApp: String?
    private var lastFinderRefresh = Date.distantPast
    /// 最近一次看到存檔／開啟視窗的 App 與時間（給「點 Finder 視窗就跳過去」用）
    private var lastDialog: (pid: pid_t, time: Date, window: CGWindowID)?
    /// 那個 App 還在前面、對話框卻不在最上面，是從什麼時候開始的
    private var lastDialogMissingSince: Date?
    /// 目前開著的對話框屬於哪個 App，以及開啟前那個 App 前面的文件
    private var watchedDialog: (pid: pid_t, before: String?)?
    /// 同一個對話框只跳一次起始資料夾
    private var startFolders = StartFolderTracker()

    private var width: CGFloat { CGFloat(Store.sidebarWidth) }
    private let gap: CGFloat = 8

    override init() {
        super.init()
        buildChrome()
        setPollInterval(Self.idleInterval)
        // 前面的 App 開了新視窗、換焦點時立刻檢查，不必等下一次定時檢查
        watcher.onChange = { [weak self] in self?.tick() }
        watcher.start()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated(_:)),
                                                          name: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil)
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(volumesChanged), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: .hopsheetSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(recentChanged),
                                               name: .hopsheetRecentChanged, object: nil)
    }

    @objc private func volumesChanged() { PathCheck.volumesChanged() }

    // 順序變了就馬上更新，⌘ 數字也跟著重排
    @objc private func recentChanged() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.refresh(full: true)
        }
    }

    // 設定改變（語言、寬度、區塊…）：下次顯示或現在就重新排版
    @objc private func settingsChanged() {
        lastData = []
        lastFrame = .zero
        // 稍後再重建，避免在使用者正點著側邊欄某一列時把那一列移除
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.panel.isVisible else { return }
            self.refresh(full: true)
        }
    }

    private func buildChrome() {
        panel.isFloatingPanel = true
        panel.title = "Hopsheet"   // 沒有標題列，只給旁白唸
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let background = SidebarDropView()
        background.onHover = { [weak self] _, point in self?.showDropSpot(at: point) ?? false }
        background.onDrop = { [weak self] in self?.dropFolders($0, at: $1) ?? false }
        background.onLeave = { [weak self] in
            guard let self, self.reordering else { return }
            self.endReordering()
            self.rebuildIfChanged()   // 補上拖曳時略過的更新
        }
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 10
        background.layer?.masksToBounds = true
        panel.contentView = background

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        background.addSubview(scroll)

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)

        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: background.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: background.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: background.trailingAnchor),

            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.widthAnchor.constraint(equalTo: clip.widthAnchor),

            stack.topAnchor.constraint(equalTo: document.topAnchor),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor)
        ])
    }

    private func setPollInterval(_ interval: TimeInterval) {
        guard interval != pollInterval else { return }
        pollInterval = interval
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(poll),
                          userInfo: nil, repeats: true)
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func poll() {
        watcher.ensureWatching()
        tick()
    }

    // 檢查最前面是不是存檔視窗、它在哪裡（定時呼叫，也在收到視窗事件時呼叫）
    private func tick() {
        let anySection = Store.showFinderSection || Store.showRecentSection || Store.showFavoritesSection
        let front = NSWorkspace.shared.frontmostApplication
        let hiddenHere = front?.bundleIdentifier.map { Store.sidebarHiddenApps.contains($0) } ?? false
        let wantSidebar = Store.showSidebar && anySection && !hiddenHere
        let found = (wantSidebar || Store.clickFinderToJump || Store.learnSavedFolders
                     || Store.folderShortcuts || !Store.appStartFolders.isEmpty)
            ? DialogFinder.currentDialog() : nil
        // 跳轉時對話框只是暫時被蓋住：⌘ 數字鍵也留著，馬上按下一個才有反應
        dialogOpen = found.map { DialogFinder.owns(front, $0) } ?? Jumper.isCoveringDialog(of: front)
        if dialogOpen, let front, let found {
            lastDialog = (front.processIdentifier, Date(), found.number)
            lastDialogMissingSince = nil
        } else if found == nil, let last = lastDialog, front?.processIdentifier == last.pid {
            // 對話框可能關了：之後點 Finder 視窗不該再把它叫回來。但點 Finder 視窗的那一瞬間，
            // Finder 的視窗會先到最上面、App 才切換，所以要持續一下子才算
            if let since = lastDialogMissingSince {
                if Date().timeIntervalSince(since) > 0.4, !Jumper.isCoveringDialog { lastDialog = nil }
            } else {
                lastDialogMissingSince = Date()
            }
        }
        trackSaves(dialogOpen: found != nil, front: front)
        applyStartFolder(dialogOpen: dialogOpen, front: front)
        // 點了桌面或 Hopsheet 的視窗時，跳轉送不到對話框，所以先收起來；點回對話框就會再出現
        // 放開滑鼠的事件可能被選單吃掉（拖到一半按右鍵或快捷鍵）：已經沒按著就結束拖曳，不然清單不會再更新
        // 隔一段時間再確認一次，免得搶在正常的放開事件前面，讓這次排序沒生效
        if reordering, NSEvent.pressedMouseButtons & 1 == 0 {
            let now = ProcessInfo.processInfo.systemUptime
            if let since = releasedSince {
                if now - since > 0.3 {
                    endReordering()
                    lastData = []
                    rebuildIfChanged()
                }
            } else {
                releasedSince = now
            }
        } else {
            releasedSince = nil
        }
        // 跳轉時對話框會被「前往資料夾」小視窗蓋住：側邊欄留在原位，不要閃一下又回來，
        // 那段時間點它也不會點到後面的視窗
        if wantSidebar, found == nil, panel.isVisible, Jumper.isCoveringDialog,
           let last = lastDialog, front?.processIdentifier == last.pid {
            setPollInterval(Self.visibleInterval)
            return
        }
        guard wantSidebar, dialogOpen, let dialog = found?.frame else {
            if panel.isVisible {
                panel.orderOut(nil)
                resetRowHover()
                endReordering()
            }
            setPollInterval(found != nil ? Self.visibleInterval : Self.idleInterval)
            return
        }
        if !panel.isVisible || (Store.recentPerApp && recentApp != front?.bundleIdentifier) {
            refresh(full: true)
        } else if Date().timeIntervalSince(lastFinderRefresh) > 3 {
            refresh(full: false)
        }
        place(nextTo: dialog)
        if !panel.isVisible { panel.orderFrontRegardless() }
        setPollInterval(Self.visibleInterval)
    }

    // MARK: 點背景的 Finder 視窗，就讓對話框跳過去

    /// 對話框開著時 Finder 被叫到前面：如果滑鼠就在 Finder 那個視窗上（代表是點了它），
    /// 把焦點還給對話框的 App，再跳到那個視窗的資料夾。
    @objc private func appActivated(_ note: Notification) {
        guard Store.clickFinderToJump,
              let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier == "com.apple.finder" else { return }
        guard let last = lastDialog else {
            Log.finderClick.notice("Finder activated, but no dialog was seen recently")
            return
        }
        guard DialogFinder.isOnScreen(last.window) else {
            lastDialog = nil
            Log.finderClick.notice("Finder activated, but the dialog is closed")
            return
        }
        let age = Date().timeIntervalSince(last.time)
        guard age < 1.5, let dialogApp = NSRunningApplication(processIdentifier: last.pid), !dialogApp.isTerminated else {
            Log.finderClick.notice("Finder activated, dialog seen \(age, format: .fixed(precision: 2)) s ago: too old or app gone")
            return
        }
        lastDialog = nil
        let mouse = NSEvent.mouseLocation
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let point = CGPoint(x: mouse.x, y: primaryHeight - mouse.y)   // 換成左上原點座標
        Log.finderClick.notice("Finder activated after a dialog in pid \(last.pid)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else {
                Log.finderClick.notice("Finder is no longer in front")
                return
            }
            guard let window = Folders.finderFocusedWindow() else {
                Log.finderClick.notice("Could not read Finder's focused window")
                return
            }
            guard window.frame.contains(point) else {
                Log.finderClick.notice("Pointer is not over Finder's front window")
                return
            }
            Log.finderClick.notice("Finder window found under the pointer")
            // macOS 14 起，背景 App 用 activate() 叫別的 App 到前面常會被系統忽略，
            // 所以同時用輔助使用 API 把它設為最前面
            dialogApp.activate(options: [])
            AXUIElementSetAttributeValue(AX.app(last.pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
            Task { @MainActor in
                let deadline = ProcessInfo.processInfo.systemUptime + 1.0 * Store.jumpDelayFactor
                while NSWorkspace.shared.frontmostApplication?.processIdentifier != last.pid {
                    guard ProcessInfo.processInfo.systemUptime < deadline else {
                        Log.finderClick.notice("The dialog's app did not come back to the front")
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
                // 讓對話框重新拿到焦點
                try? await Task.sleep(for: .milliseconds(Int(200 * Store.jumpDelayFactor)))
                Log.finderClick.notice("Dialog's app is in front again; jumping")
                Jumper.go(to: window.path)
            }
        }
    }

    /// full = true 時連「最近使用」也重新讀取
    func refresh(full: Bool) {
        lastFinderRefresh = Date()
        if full {
            recentApp = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            recentCache = Store.showRecentSection ? Folders.recent() : []
            Store.repairFavorites()
        }
        if Store.showFinderSection {
            // Finder 的清單在背景讀；先用上一次的結果顯示，讀到新的再更新
            Folders.finderWindowsAsync { [weak self] paths, _ in
                guard let self else { return }
                self.finderCache = Store.showFinderSection ? paths : []
                self.rebuildIfChanged()
            }
        } else {
            finderCache = []
        }
        rebuildIfChanged()
    }

    private func rebuildIfChanged() {
        guard !reordering else { return }
        let data = [Store.favorites, recentCache, finderCache]   // 順序要和 rebuild 裡的標題一樣
        let missing = Store.favorites.filter { !PathCheck.exists($0) }   // 資料夾消失或回來時，也要更新那一列的樣子
        if data + [missing] != lastData {
            lastData = data + [missing]
            rebuild(data, missing: Set(missing))
        }
    }

    /// 對話框跨在兩個螢幕上時，用佔最多的那一個
    static func screenIndex(for dialog: NSRect, in screens: [NSRect]) -> Int? {
        let areas = screens.map { frame -> CGFloat in
            let common = frame.intersection(dialog)
            return common.isEmpty ? 0 : common.width * common.height
        }
        guard let largest = areas.max(), largest > 0 else { return nil }
        return areas.firstIndex(of: largest)
    }

    /// 側邊欄的位置：0 自動（右邊優先）、1 右邊、2 左邊。那一邊放不下、另一邊放得下就換邊。
    /// 兩邊都放不下（存檔視窗很寬）時只好疊在上面，但不蓋住最下面那排「儲存」「取消」「新增檔案夾」按鈕
    nonisolated static func frame(nextTo dialog: NSRect, in visible: NSRect, width: CGFloat, gap: CGFloat, position: Int) -> NSRect {
        var height = min(max(dialog.height, 260), visible.height)
        let right = dialog.maxX + gap, left = dialog.minX - gap - width
        let fitsRight = right + width <= visible.maxX, fitsLeft = left >= visible.minX
        let useRight: Bool
        if fitsRight != fitsLeft {
            useRight = fitsRight
        } else if fitsRight || position != 0 {
            useRight = position != 2
        } else {
            useRight = visible.maxX - dialog.maxX > dialog.minX - visible.minX   // 空位較多的那一邊，蓋住的比較少
        }
        let x = min(max(useRight ? right : left, visible.minX), visible.maxX - width)

        var y = dialog.maxY - height   // 上緣對齊對話框
        y = max(y, visible.minY)
        if y + height > visible.maxY { y = visible.maxY - height }
        if !fitsRight, !fitsLeft {
            let buttons = dialog.minY + 60
            if y < buttons, y + height - buttons >= 120 {
                height -= buttons - y
                y = buttons
            }
        }
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func place(nextTo dialog: NSRect) {
        let screen = Self.screenIndex(for: dialog, in: NSScreen.screens.map(\.frame)).map { NSScreen.screens[$0] }
            ?? NSScreen.main
        let visible = screen?.visibleFrame ?? dialog
        let frame = Self.frame(nextTo: dialog, in: visible, width: width, gap: gap, position: Store.sidebarPosition)
        if frame != lastFrame {
            panel.setFrame(frame, display: true)
            lastFrame = frame
        }
    }

    private func rebuild(_ data: [[String]], missing: Set<String>) {
        for view in stack.arrangedSubviews { view.removeFromSuperview() }
        favoriteRows = []
        let titles = [L("Favorites"), L("Recent"), L("Finder Windows")]
        let emptyTexts = [L("(Right-click a folder to add)"), L("(No history yet)"), L("(No open folders)")]
        let visible = [Store.showFavoritesSection, Store.showRecentSection, Store.showFinderSection]
        let sections = Store.Section.allCases, collapsed = Store.collapsedSections   // 順序和 titles 一樣
        // 收合起來的不編號：⌘ 數字永遠對應看得到的資料夾
        shownFolders = data.indices.flatMap { visible[$0] && !collapsed.contains(sections[$0]) ? data[$0] : [] }
        var slot = 0   // 快捷鍵照畫面由上到下連續編號
        for (index, paths) in data.enumerated() where visible[index] {
            if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(10, after: last) }
            let section = sections[index], isCollapsed = collapsed.contains(section)
            let header = SectionHeader(title: titles[index], collapsedCount: isCollapsed ? paths.count : nil) {
                Store.collapsedSections.formSymmetricDifference([section])
                Store.changed()   // 稍後才重建，不會在點擊途中把這個標題移除
            }
            stack.addArrangedSubview(header)
            header.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
            if isCollapsed { continue }
            if paths.isEmpty {
                stack.addArrangedSubview(note(emptyTexts[index]))
            }
            for path in paths {
                slot += 1
                let row = RowView(path: path, shortcut: FolderShortcuts.dialogLabel(slot: slot), isMissing: missing.contains(path))
                row.onClick = { [weak self] path in
                    Jumper.go(to: path)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(full: true) }
                }
                row.menuProvider = { [weak self] path in self?.contextMenu(for: path) ?? NSMenu() }
                row.subfolderMenuProvider = { [weak self] path in
                    SubfolderMenu(folder: path, includeSelf: false) { picked in
                        Jumper.go(to: picked)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(full: true) }
                    }
                }
                if index == 0 {
                    favoriteRows.append(row)
                    row.onDrag = { [weak self] row, point, ended in self?.dragFavorite(row, to: point, ended: ended) }
                    row.onMove = { [weak self] in self?.moveFavorite(path, by: $0) }
                }
                stack.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
            }
        }
    }

    // MARK: 拖曳排序我的最愛

    /// 游標在第幾個空隙：過了某一列的一半就算在它下面。centers 是每一列中心的位置，由上到下遞增
    nonisolated static func gap(at y: CGFloat, centers: [CGFloat]) -> Int {
        centers.filter { $0 < y }.count
    }

    private func dragFavorite(_ row: RowView, to point: NSPoint, ended: Bool) {
        guard let document = stack.superview, favoriteRows.contains(row), panel.isVisible else { endReordering(); return }
        let gap = favoriteGap(at: point, in: document)
        // 拖到側邊欄外面就是不想改了：藏起藍線，放開也不動順序
        guard panel.contentView?.bounds.contains(point) == true else {
            insertionLine.isHidden = true
            if ended {
                endReordering()
                rebuildIfChanged()
            } else {
                reordering = true
            }
            return
        }
        guard !ended else {
            endReordering()
            let paths = favoriteRows.map(\.path), new = Store.reordered(paths, moving: row.path, toGap: gap)
            // 拖曳的時候清單在別處被改過就不動，免得把剛加的蓋掉
            if new != paths, Store.favorites == paths {
                Store.favorites = new
                Store.changed()   // 側邊欄隨後重建，⌘ 數字跟著重排
            } else {
                rebuildIfChanged()   // 補上拖曳時略過的更新
            }
            return
        }
        showInsertionLine(gap: gap, in: document)
    }

    private func favoriteGap(at point: NSPoint, in document: NSView) -> Int {
        Self.gap(at: document.convert(point, from: nil).y,
                 centers: favoriteRows.map { document.convert($0.bounds, from: $0).midY })
    }

    // 從 Finder 或存檔視窗的清單拖資料夾進來：加到我的最愛的那個位置
    private func showDropSpot(at point: NSPoint) -> Bool {
        guard Store.showFavoritesSection, let document = stack.superview else { return false }
        showInsertionLine(gap: favoriteGap(at: point, in: document), in: document)
        return true
    }

    private func dropFolders(_ folders: [String], at point: NSPoint) -> Bool {
        guard Store.showFavoritesSection, let document = stack.superview else { return false }
        let gap = favoriteGap(at: point, in: document)
        endReordering()
        let list = Store.favorites
        // 清單剛好在別處被改過，位置就不準了：放到最後面
        let new = Store.inserting(folders, into: list, atGap: list == favoriteRows.map(\.path) ? gap : list.count)
        Log.app.notice("Dropped \(folders.count) folder(s) on the sidebar")
        guard new != list else { return true }
        Store.favorites = new
        Store.changed()
        return true
    }

    private func showInsertionLine(gap: Int, in document: NSView) {
        let frames = favoriteRows.map { document.convert($0.bounds, from: $0) }
        reordering = true
        if insertionLine.superview == nil {
            insertionLine.wantsLayer = true
            insertionLine.layer?.cornerRadius = 1
            document.addSubview(insertionLine)
        }
        insertionLine.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        // 還沒有我的最愛時，畫在標題下面
        let end = frames.last?.maxY ?? stack.arrangedSubviews.first.map { document.convert($0.bounds, from: $0).maxY } ?? 0
        let y = gap < frames.count ? frames[gap].minY - 2 : end
        insertionLine.frame = NSRect(x: 10, y: y, width: max(document.bounds.width - 20, 0), height: 2)
        insertionLine.isHidden = false
    }

    private func endReordering() {
        reordering = false
        insertionLine.isHidden = true
    }

    private func moveFavorite(_ path: String, by offset: Int) {
        let list = Store.favorites
        guard let from = list.firstIndex(of: path), list.indices.contains(from + offset) else { NSSound.beep(); return }
        Store.favorites = Store.reordered(list, moving: path, toGap: offset > 0 ? from + 2 : from - 1)
        Store.changed()
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12)
        label.textColor = .tertiaryLabelColor
        return label
    }

    // MARK: 每個 App 的起始資料夾

    private func applyStartFolder(dialogOpen: Bool, front: NSRunningApplication?) {
        guard let front, front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              front.bundleIdentifier != "com.apple.finder" else { return }
        let pid = front.processIdentifier
        guard startFolders.isNewDialog(pid: pid, open: dialogOpen, now: ProcessInfo.processInfo.systemUptime) else { return }
        guard let bundleID = front.bundleIdentifier, var folder = Store.appStartFolders[bundleID] else { return }
        if !PathCheck.exists(folder) {   // 可能改名或搬走了：也是我的最愛的話，找得到新位置
            Store.repairFavorites()
            folder = Store.appStartFolders[bundleID] ?? folder
        }
        let target = folder
        PathCheck.ifFolder(target) {
            // 等對話框準備好再跳；這段時間如果換了 App 或對話框關了就不跳
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                let front = NSWorkspace.shared.frontmostApplication
                guard front?.processIdentifier == pid, DialogFinder.hasDialog(front) else { return }
                Log.jump.notice("Jumping to the app's start folder")
                Jumper.go(to: target)
            }
        }
    }

    /// 側邊欄收起來時，游標還停著的那一列不要一直亮著
    private func resetRowHover() {
        var views: [NSView] = panel.contentView.map { [$0] } ?? []
        while let view = views.popLast() {
            if let row = view as? RowView { row.resetHover() }
            views.append(contentsOf: view.subviews)
        }
    }

    // MARK: 記住存檔的資料夾

    /// 對話框出現時記下 App 前面的文件；關掉後如果換成了別的檔案（存好了、或開了新檔），
    /// 就把那個檔案所在的資料夾記進「最近使用」
    private func trackSaves(dialogOpen: Bool, front: NSRunningApplication?) {
        if dialogOpen, let front, front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
           front.bundleIdentifier != "com.apple.finder" {
            if watchedDialog?.pid != front.processIdentifier, Store.learnSavedFolders {
                watchedDialog = (front.processIdentifier, Folders.frontDocument(of: front.processIdentifier))
            }
            return
        }
        guard !dialogOpen, let watched = watchedDialog else { return }
        watchedDialog = nil
        // 等 App 把視窗的檔案資訊更新好
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard Store.learnSavedFolders,
                  let after = Folders.frontDocument(of: watched.pid), after != watched.before,
                  let folder = Folders.folderToLearn(fromDocument: after) else { return }
            Log.jump.notice("Learned folder from a saved or opened document")
            Store.addHistory(folder, app: NSRunningApplication(processIdentifier: watched.pid)?.bundleIdentifier)
            Store.changed()
        }
    }

    private func contextMenu(for path: String) -> NSMenu {
        let menu = NSMenu()
        // 子資料夾：一層層展開，點一下就跳過去
        let browse = NSMenuItem(title: L("Subfolders"), action: nil, keyEquivalent: "")
        browse.submenu = SubfolderMenu(folder: path, includeSelf: false) { [weak self] picked in
            Jumper.go(to: picked)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(full: true) }
        }
        menu.addItem(browse)
        if let enclosing = enclosingFoldersItem(of: path, onPick: { [weak self] picked in
            Jumper.go(to: picked)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.refresh(full: true) }
        }) { menu.addItem(enclosing) }
        menu.addItem(ClosureMenuItem(title: L("New Folder Inside…")) {
            DispatchQueue.main.async { NewFolder.prompt(in: path) }   // 等選單關閉後再跳出視窗
        })
        menu.addItem(.separator())
        let isFavorite = Store.favorites.contains(path)
        menu.addItem(ClosureMenuItem(title: isFavorite ? L("Remove from Favorites") : L("Add to Favorites")) {
            Store.toggleFavorite(path)   // 會發出設定變更通知，側邊欄隨後自動重建
        })
        if isFavorite {
            menu.addItem(ClosureMenuItem(title: L("Rename…")) {
                // 等選單關閉後再跳出視窗
                DispatchQueue.main.async { FavoriteRenamer.prompt(for: path) }
            })
        }
        // 這個 App 的存檔／開啟視窗以後都從這裡開始
        if let app = NSWorkspace.shared.frontmostApplication, let bundleID = app.bundleIdentifier,
           app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            let name = app.localizedName ?? Store.appName(for: bundleID)
            let isStart = Store.appStartFolders[bundleID] == path
            let start = ClosureMenuItem(title: String(format: L("Always Start Here in “%@”"), name)) {
                Store.setStartFolder(isStart ? nil : path, for: bundleID)
            }
            start.state = isStart ? .on : .off
            menu.addItem(start)
        }
        if recentCache.contains(path) {
            menu.addItem(ClosureMenuItem(title: L("Remove from Recent")) {
                Store.removeFromRecent(path)
            })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: L("Show in Finder")) {
            FinderTabs.open(path)
        })
        menu.addItem(ClosureMenuItem(title: L("Copy Path")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(path, forType: .string)
        })
        return menu
    }
}
