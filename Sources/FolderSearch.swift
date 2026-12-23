// FolderSearch.swift — 搜尋資料夾：輸入名稱的一部分，從 Finder 視窗、最近使用、我的最愛和 Spotlight 找出資料夾。
// ↑↓ 選擇，Enter 跳過去（沒有存檔視窗時在 Finder 打開），⌥Enter 在 Finder 打開，Esc 關閉。
// FolderSearch.swift — type part of a folder name to find it among Finder windows, Recent, Favorites
// and Spotlight. ↑↓ select, Enter jumps (or opens in Finder when no dialog is up), ⌥Enter opens in Finder.
import AppKit

@MainActor
final class FolderSearchController: NSObject, NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSMenuDelegate {
    struct Result: Equatable { let path: String; let source: String }

    /// path, openInFinder；nil 代表取消
    var onFinish: ((String?, Bool) -> Void)?
    /// 是不是因為點了視窗外面而關掉（這時不要把焦點搶回原本的 App，使用者點的是別的地方）
    private(set) var closedByClickingAway = false

    private let panel: NSPanel
    private let field = NSSearchField()
    private let table = NSTableView()
    private let status = NSTextField(labelWithString: "")
    private var local: [Result] = []          // Finder 視窗、最近使用、我的最愛、有別名的
    private var finderFolders: [String] = []  // 打開時讀一次
    private var results: [Result] = []
    private var query: NSMetadataQuery?
    private var pending: DispatchWorkItem?
    private var finished = false
    private var lastSpotlight: [String] = []
    private var keyMonitor: Any?
    /// 鑽進某個資料夾時：目前在哪個資料夾、它的子資料夾，以及回上一層要恢復的狀態
    private var base: String?
    private var children: [(path: String, name: String)] = []
    private var trail: [(base: String?, text: String)] = []
    private var listing = 0
    private var childrenLoaded = false
    /// 這次更新結果時的設定，畫每一列時用；不要每一列都重讀好幾次
    private var shown = (favorites: Set<String>(), aliases: [String: [String]](), names: [String: String]())

    static let maxSpotlight = 40
    nonisolated private static let home = NSHomeDirectory()
    private static let frameName = "HopsheetSearchWindow"

    /// 打開搜尋時前面有沒有存檔／開啟視窗（決定 Enter 的作用和下方的提示）
    private let hasDialog: Bool
    /// 從哪個 App 叫出來的（bundle ID）。這時最前面已經是 Hopsheet，要先記下來
    private let app: String?

    init(hasDialog: Bool, app: String? = nil) {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 560, height: 380),
                        styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        self.hasDialog = hasDialog
        self.app = app
        super.init()
        panel.title = L("Search Folders")
        panel.titlebarAppearsTransparent = true
        field.setAccessibilityLabel(L("Search Folders"))
        table.setAccessibilityLabel(L("Search Folders"))
        panel.isFloatingPanel = true
        panel.level = .modalPanel
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.minSize = NSSize(width: 420, height: 260)

        if Localization.isRightToLeft { status.baseWritingDirection = .rightToLeft }
        field.placeholderString = L("Type part of a folder name")
        field.font = .systemFont(ofSize: 18)
        field.delegate = self
        field.sendsSearchStringImmediately = true
        field.translatesAutoresizingMaskIntoConstraints = false

        let column = NSTableColumn(identifier: .init("folder"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.headerView = nil
        table.rowHeight = 40
        table.style = .plain
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        let menu = NSMenu()
        menu.delegate = self
        table.menu = menu
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        // 視窗窄的時候換成兩行，再放不下才截掉；文字再長也不會把視窗撐寬
        status.lineBreakMode = .byWordWrapping
        status.maximumNumberOfLines = 2
        status.cell?.wraps = true
        status.cell?.truncatesLastVisibleLine = true
        status.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        status.translatesAutoresizingMaskIntoConstraints = false

        let content = panel.contentView!
        content.addSubview(field); content.addSubview(scroll); content.addSubview(status)
        NSLayoutConstraint.activate([
            field.topAnchor.constraint(equalTo: content.topAnchor, constant: 34),
            field.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            field.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            scroll.topAnchor.constraint(equalTo: field.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
            status.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 6),
            status.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            status.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            status.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
        ])
    }

    func show() {
        finderFolders = Folders.finderWindows().0
        Store.repairFavorites()
        loadLocal()
        update(spotlight: [])
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel, self.panel.attachedSheet == nil,
                  // 只看 ⌘⌥⌃⇧：Caps Lock 開著時也要能用
                  event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
                  // 用按鍵在英文字母配置上的字判斷：注音、倉頡等輸入法開著時，charactersIgnoringModifiers 會是「ㄏ」這類字
                  let key = Keys.character(for: Int(event.keyCode), command: true) ?? event.charactersIgnoringModifiers?.lowercased()
            else { return event }
            switch key {
            case "e":
                self.editAliases(row: self.table.selectedRow)
                return nil
            case "n":
                if !event.isARepeat { self.newFolder(row: self.table.selectedRow) }
                return nil
            case "d":
                // 按住不放時只算第一下，不然會一直加入又移出
                if !event.isARepeat { self.toggleFavorite(row: self.table.selectedRow) }
                return nil
            case "c":
                Log.jump.notice("Search: ⌘C pressed")
                // 只選了搜尋框裡的一部分文字，就照常拷貝那段文字；
                // 什麼都沒選、或整段都選著（打開視窗時預設全選），就拷貝選取資料夾的路徑
                if let editor = self.field.currentEditor() {
                    let selected = editor.selectedRange.length
                    if selected > 0 && selected < (self.field.stringValue as NSString).length { return event }
                }
                self.copyPath(row: self.table.selectedRow)
                return nil
            default:
                // ⌘1–⌘9 直接選第幾個結果（用實體按鍵判斷，鍵盤配置不同也一樣）
                if let index = Self.numberKeyCodes.firstIndex(of: event.keyCode) {
                    guard index < self.results.count else { NSSound.beep(); return nil }
                    self.finish(self.results[index].path, false)
                    return nil
                }
                return event
            }
        }
        // 記住上次的大小和位置；第一次打開，或那個螢幕已經不在了，就放在中間
        let restored = panel.setFrameUsingName(Self.frameName)
        panel.setFrameAutosaveName(Self.frameName)
        if !restored || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) { panel.center() }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
    }

    private func loadLocal() {
        var seen = Set<String>()
        local = []
        let aliased = Store.folderAliases.keys.filter { PathCheck.exists($0) }.sorted()
        for (paths, source) in [(finderFolders, L("Finder Windows")), (Folders.recent(for: app), L("Recent")), (Store.favorites, L("Favorites")), (aliased, L("Aliases"))] {
            for p in paths where seen.insert(p).inserted { local.append(Result(path: p, source: source)) }
        }
    }

    // MARK: 搜尋

    func controlTextDidChange(_ obj: Notification) {
        pending?.cancel()
        if base != nil { update(spotlight: []); return }
        let work = DispatchWorkItem { [weak self] in self?.runSearch() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        update(spotlight: [])
    }

    private var text: String { field.stringValue.trimmingCharacters(in: .whitespaces) }

    /// 名稱、別名或路徑包含輸入的文字（不分大小寫、全半形與重音）
    nonisolated static func matches(_ path: String, name: String, aliases: [String] = [], query: String) -> Bool {
        score(path, name: name, aliases: aliases, query: query) != nil
    }

    /// 分組：0 我的最愛、1 有別名、2 常用（跳過或最近使用）、3 其他（例如 Finder 視窗）
    nonisolated static func group(isFavorite: Bool, hasAlias: Bool, used: Bool) -> Int {
        isFavorite ? 0 : hasAlias ? 1 : used ? 2 : 3
    }

    /// 越小排越前面：0 別名完全相同、1 別名開頭相同、2 名稱開頭相同、3 別名或名稱包含、4 路徑包含；nil 不相符
    ///   5 縮寫模糊比對（例如 dcm → Documents）
    /// 用空格分開的多個關鍵字都要符合（順序不拘），取最差的那個；「上層/下層」的寫法會依序比對路徑
    nonisolated static func score(_ path: String, name: String, aliases: [String], query: String) -> Int? {
        let tokens = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if tokens.isEmpty { return aliases.isEmpty ? 5 : 4 }
        var worst = 0
        for token in tokens {
            guard let s = tokenScore(path, name: name, aliases: aliases, token: token) else { return nil }
            worst = max(worst, s)
        }
        return worst
    }

    nonisolated private static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// q 的每個字依序出現在 s 裡，而且第一個字和 s 的第一個字相同
    nonisolated static func isAbbreviation(_ q: String, of s: String) -> Bool {
        let q = Array(fold(q)), s = Array(fold(s))
        guard q.count >= 2, let first = q.first, s.first == first else { return false }
        var i = 0
        for c in s where i < q.count && c == q[i] { i += 1 }
        return i == q.count
    }

    nonisolated private static func tokenScore(_ path: String, name: String, aliases: [String], token q: String) -> Int? {
        if q.contains("/") {
            // 例如 doc/rep：路徑裡依序有包含 doc 和 rep 的資料夾，而且最後一段就是這個資料夾
            let segments = q.split(separator: "/").map { fold(String($0)) }
            guard let last = segments.last else { return nil }
            let comps = path.split(separator: "/").map { fold(String($0)) }
            guard let folder = comps.last, folder.contains(last) || fold(name).contains(last) else { return nil }
            var index = 0
            for segment in segments.dropLast() {
                guard let found = comps[index..<max(index, comps.count - 1)].firstIndex(where: { $0.contains(segment) }) else { return nil }
                index = found + 1
            }
            return folder.hasPrefix(last) || fold(name).hasPrefix(last) ? 2 : 3
        }
        let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
        if aliases.contains(where: { $0.compare(q, options: opts) == .orderedSame }) { return 0 }
        if aliases.contains(where: { $0.range(of: q, options: opts.union(.anchored)) != nil }) { return 1 }
        if name.range(of: q, options: opts.union(.anchored)) != nil { return 2 }
        if aliases.contains(where: { $0.range(of: q, options: opts) != nil }) || name.range(of: q, options: opts) != nil { return 3 }
        if path.range(of: q, options: opts) != nil { return 4 }
        if isAbbreviation(q, of: name) || aliases.contains(where: { isAbbreviation(q, of: $0) }) { return 5 }
        return nil
    }

    /// Spotlight 結果要排除的位置：隱藏資料夾、資源庫、App 這類套件裡面
    nonisolated static func isNoise(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        if parts.contains(where: { $0.hasPrefix(".") }) { return true }
        if parts.contains(where: { $0.hasSuffix(".app") || $0.hasSuffix(".bundle") || $0.hasSuffix(".framework") }) { return true }
        let home = Self.home
        if path.hasPrefix(home + "/Library/CloudStorage/") || path.hasPrefix(home + "/Library/Mobile Documents/") { return false }
        if path.hasPrefix(home + "/Library/") || path.hasPrefix("/System/") || path.hasPrefix("/Library/") { return true }
        if path.contains("/node_modules/") || path.contains("/go/pkg/mod/") || path.contains("/Pods/") { return true }
        return false
    }

    /// 用一個格式字串組出條件。不能用只有一項的 NSCompoundPredicate(or:)，
    /// Spotlight 轉換它時會丟出例外、讓整個 App 當掉（只輸入一個關鍵字時就會發生）
    nonisolated static func spotlightPredicate<S: StringProtocol>(terms: [S]) -> NSPredicate {
        let names = Array(repeating: "kMDItemFSName LIKE[cd] %@", count: terms.count).joined(separator: " || ")
        return NSPredicate(format: "kMDItemContentTypeTree == 'public.folder' && (\(names))",
                           argumentArray: terms.map { "*\(spotlightSafe(String($0)))*" })
    }

    /// Spotlight 不接受 '（查詢會直接失敗），* ? \\ 又會被當成萬用字元或跳脫字元：都換成「任一個字」
    nonisolated static func spotlightSafe(_ term: String) -> String {
        String(term.map { "'*?\\".contains($0) ? "?" : $0 })
    }

    /// 要交給 Spotlight 的關鍵字：每個字取「/」後面最後一段，少於 2 個字的不送（會比對到幾萬個資料夾）
    nonisolated static func spotlightTerms(_ query: String) -> [String] {
        query.split(whereSeparator: { $0.isWhitespace })
            .compactMap { $0.split(separator: "/").last.map(String.init) }
            .filter { $0.count >= 2 && $0.contains(where: { !"'*?\\".contains($0) }) }
    }

    /// 停掉還在跑的查詢，也不再聽它的通知
    private func stopQuery() {
        guard let query else { return }
        query.stop()
        NotificationCenter.default.removeObserver(self, name: .NSMetadataQueryDidFinishGathering, object: query)
        self.query = nil
    }

    private func runSearch() {
        stopQuery()
        guard base == nil else { return }
        let terms = Self.spotlightTerms(text)
        guard !terms.isEmpty else { update(spotlight: []); return }
        let mq = NSMetadataQuery()
        mq.predicate = Self.spotlightPredicate(terms: terms)
        mq.searchScopes = [NSMetadataQueryUserHomeScope, NSMetadataQueryLocalComputerScope]
        NotificationCenter.default.addObserver(self, selector: #selector(queryFinished(_:)), name: .NSMetadataQueryDidFinishGathering, object: mq)
        query = mq
        status.stringValue = L("Searching…")
        if !mq.start() {
            Log.jump.error("Spotlight query did not start")
            NotificationCenter.default.removeObserver(self, name: .NSMetadataQueryDidFinishGathering, object: mq)
            query = nil
            update(spotlight: [])
        }
    }

    @objc private func queryFinished(_ note: Notification) {
        guard let mq = note.object as? NSMetadataQuery, mq === query else { return }
        mq.disableUpdates()
        let q = text
        let allAliases = Store.folderAliases   // 只讀一次，不要每個結果都讀設定
        var found: [(score: Int, name: Int, depth: Int, path: String)] = []
        // 最多看 5000 個結果，免得比對到幾萬個資料夾時卡住畫面
        for i in 0..<min(mq.resultCount, 5000) {
            guard let item = mq.result(at: i) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String,
                  !Self.isNoise(path) else { continue }
            let name = (path as NSString).lastPathComponent
            guard let s = Self.score(path, name: name, aliases: allAliases[path] ?? [], query: q) else { continue }
            found.append((s, name.count, path.split(separator: "/").count, path))
        }
        mq.stop()
        // 比對越準、名稱越短、路徑越淺的排越前面（先全部排序再取前面幾個）
        found.sort { ($0.score, $0.name, $0.depth) < ($1.score, $1.name, $1.depth) }
        // Spotlight 晚一點才有結果：這段時間使用者可能已經按 ↓ 選好了，不要跳回第一個
        let selected = results.indices.contains(table.selectedRow) ? results[table.selectedRow].path : nil
        update(spotlight: found.prefix(Self.maxSpotlight).map(\.path))
        if let selected { select(selected) }
    }

    private func update(spotlight: [String]) {
        shown = (Set(Store.favorites), Store.folderAliases, Store.favoriteNames)
        if let base { updateBrowsing(base); return }
        lastSpotlight = spotlight
        let q = text
        // 排序：我的最愛 → 有別名 → 常用 → 其他；同一組裡比對越準越前面，再來是用得越多越前面
        let favorites = Store.favorites
        let counts = Store.useCounts
        let recentSource = L("Recent")
        // 每打一個字都會跑到這裡，所以名稱和別名整份只讀一次，不要每一筆都重讀
        let customNames = Store.favoriteNames, allAliases = Store.folderAliases
        let scored = local.enumerated().compactMap { index, r -> (Int, Int, Int, Int, Result)? in
            let aliases = allAliases[r.path] ?? []
            guard let s = Self.score(r.path, name: customNames[r.path] ?? Folders.displayName(for: r.path), aliases: aliases, query: q) else { return nil }
            let uses = counts[r.path] ?? 0
            let favoriteIndex = favorites.firstIndex(of: r.path)
            let g = Self.group(isFavorite: favoriteIndex != nil, hasAlias: !aliases.isEmpty, used: uses > 0 || r.source == recentSource)
            return (g, s, -uses, favoriteIndex ?? index, r)
        }
        var list = scored.sorted { ($0.0, $0.1, $0.2, $0.3) < ($1.0, $1.1, $1.2, $1.3) }.map(\.4)
        let known = Set(list.map(\.path))
        list += spotlight.filter { !known.contains($0) }.map { Result(path: $0, source: "Spotlight") }
        results = list
        table.reloadData()
        if !results.isEmpty { table.selectRowIndexes([0], byExtendingSelection: false); table.scrollRowToVisible(0) }
        announceSelection()   // 選取的列號沒變時不會有通知，但資料夾可能換了
        if q.count >= 2 && query != nil && spotlight.isEmpty && (query?.isGathering ?? false) {
            status.stringValue = L("Searching…")
        } else if results.isEmpty {
            status.stringValue = q.isEmpty ? L("Tip: separate words with spaces, or type doc/rep to look inside a folder.") : L("No folders found")
        } else {
            status.stringValue = Self.keyHint(hasDialog: hasDialog)
        }
    }

    /// 視窗下方的按鍵說明。沒有存檔視窗時，Enter 本來就是在 Finder 打開，不用提 ⌥Enter
    static func keyHint(hasDialog: Bool) -> String {
        let open = L("Enter: open in Finder")
        let hint = ((hasDialog ? [L("Enter: jump"), "⌥" + open] : [open])
                + [L("Tab or →: next level"), L("Delete or ←: previous level"), L("Esc: close")]).joined(separator: " · ")
        return Localization.isRightToLeft ? Localization.isolateShortcuts(hint) : hint
    }

    // MARK: 鑽進資料夾

    /// 資料夾裡的子資料夾（不含隱藏資料夾與 App 這類套件），依名稱排序
    nonisolated static func subfolders(of path: String, limit: Int = 500) -> [String] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: path), includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        var out: [String] = []
        for url in items {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isDirectory == true, v.isPackage != true else { continue }
            out.append(url.path)
        }
        out.sort { ($0 as NSString).lastPathComponent.localizedStandardCompare(($1 as NSString).lastPathComponent) == .orderedAscending }
        return Array(out.prefix(limit))
    }

    /// 符合輸入文字的子資料夾：比對越準越前面，一樣準的照原本（名稱）的順序。沒有輸入時全部列出
    nonisolated static func filter(_ children: [(path: String, name: String)], aliases: [String: [String]], query: String) -> [String] {
        guard !query.isEmpty else { return children.map(\.path) }
        return children.enumerated().compactMap { index, child -> (Int, Int, String)? in
            score(child.name, name: child.name, aliases: aliases[child.path] ?? [], query: query).map { ($0, index, child.path) }
        }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
    }

    /// 進入選取的資料夾（Tab 或 →）
    private func drillIn() {
        let row = table.selectedRow
        guard row >= 0, row < results.count else { NSSound.beep(); return }
        let path = results[row].path
        if path == base { NSSound.beep(); return }   // 「此資料夾」那一列
        trail.append((base, field.stringValue))
        enter(path, text: "")
    }

    /// 回到上一層（← 或 ⇧Tab）
    private func goBack() {
        guard let last = trail.popLast() else { NSSound.beep(); return }
        if let previous = last.base {
            enter(previous, text: last.text)
        } else {
            base = nil
            children = []
            field.stringValue = last.text
            field.placeholderString = L("Type part of a folder name")
            moveCaretToEnd()
            update(spotlight: [])
            runSearch()
        }
    }

    private func enter(_ path: String, text: String) {
        stopQuery()
        base = path
        children = []
        childrenLoaded = false
        field.stringValue = text
        field.placeholderString = String(format: L("Search in “%@”"), Store.displayName(for: path))
        moveCaretToEnd()
        listing += 1
        let generation = listing
        update(spotlight: [])
        // 網路磁碟可能很慢，在背景讀
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = Self.subfolders(of: path).map { ($0, FileManager.default.displayName(atPath: $0)) }
            DispatchQueue.main.async {
                guard let self, generation == self.listing, self.base == path else { return }
                self.children = found.map { (path: $0.0, name: Store.customName(for: $0.0) ?? $0.1) }
                self.childrenLoaded = true
                self.update(spotlight: [])
            }
        }
    }

    private func moveCaretToEnd() {
        if let editor = field.currentEditor() {
            editor.selectedRange = NSRange(location: (field.stringValue as NSString).length, length: 0)
        }
    }

    private func updateBrowsing(_ base: String) {
        let q = text
        var list: [Result] = []
        if q.isEmpty { list.append(Result(path: base, source: L("This folder"))) }
        let allAliases = Store.folderAliases
        list += Self.filter(children, aliases: allAliases, query: q).map { Result(path: $0, source: "") }
        results = list
        table.reloadData()
        if !results.isEmpty {
            let first = q.isEmpty && results.count > 1 ? 1 : 0   // 預設選第一個子資料夾
            table.selectRowIndexes([first], byExtendingSelection: false)
            table.scrollRowToVisible(first)
        }
        announceSelection()
        let place = leftToRight((base as NSString).abbreviatingWithTildeInPath)
        if !childrenLoaded {
            status.stringValue = "📂 " + place + " · " + L("Searching…")
        } else if children.isEmpty {
            status.stringValue = "📂 " + place + " · " + L("No subfolders")
        } else if results.isEmpty {
            status.stringValue = "📂 " + place + " · " + L("No folders found")
        } else {
            // 按鍵說明放前面，路徑太長時被截掉的是路徑
            status.stringValue = Self.keyHint(hasDialog: hasDialog) + " · 📂 " + place
        }
    }

    // MARK: 鍵盤

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)): move(1); return true
        case #selector(NSResponder.moveUp(_:)): move(-1); return true
        case #selector(NSResponder.insertNewline(_:)):
            choose(openInFinder: NSEvent.modifierFlags.contains(.option)); return true
        case #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):   // ⌥Enter 送來的是這個，不是 insertNewline
            choose(openInFinder: true); return true
        case #selector(NSResponder.cancelOperation(_:)): finish(nil, false); return true
        case #selector(NSResponder.insertTab(_:)): drillIn(); return true
        case #selector(NSResponder.insertBacktab(_:)): goBack(); return true
        case #selector(NSResponder.moveRight(_:)):
            // 游標已經在最後面才進入資料夾，不然照常移動游標
            guard textView.selectedRange.location >= (textView.string as NSString).length,
                  textView.selectedRange.length == 0 else { return false }
            drillIn(); return true
        case #selector(NSResponder.moveLeft(_:)), #selector(NSResponder.deleteBackward(_:)):
            // 搜尋框是空的、而且在資料夾裡，← 或 Delete 才回上一層；不然照常移動游標／刪字
            guard textView.string.isEmpty, base != nil else { return false }
            // 按住不放時鍵盤會一直重複，只認第一下，不然會一路退好幾層、連原本的搜尋文字都刪掉
            if NSApp.currentEvent?.isARepeat == true { return true }
            goBack(); return true
        default: return false
        }
    }

    private func move(_ delta: Int) {
        guard !results.isEmpty else { return }
        let row = min(max(table.selectedRow + delta, 0), results.count - 1)
        table.selectRowIndexes([row], byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    // MARK: 旁白（VoiceOver）

    private var announceWork: DispatchWorkItem?
    private var lastAnnounced = ""

    func tableViewSelectionDidChange(_ notification: Notification) { announceSelection() }

    /// 焦點一直在搜尋框，旁白不會自己唸清單裡選到哪一個，所以由這裡通知它唸
    private func announceSelection() {
        announceWork?.cancel()
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        // 稍等一下：打字或連按方向鍵時只唸最後停下來的那一個
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.panel.isVisible, self.results.indices.contains(self.table.selectedRow) else { return }
            let r = self.results[self.table.selectedRow]
            let text = [Store.displayName(for: r.path),
                        Self.spokenInfo(isFavorite: Store.favorites.contains(r.path), aliases: Store.aliases(for: r.path), source: r.source),
                        (r.path as NSString).abbreviatingWithTildeInPath].filter { !$0.isEmpty }.joined(separator: ", ")
            guard text != self.lastAnnounced else { return }
            self.lastAnnounced = text
            NSAccessibility.post(element: self.panel, notification: .announcementRequested,
                                 userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        announceWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    /// 右邊那欄唸成文字：「我的最愛, 別名: wk, 最近使用」
    static func spokenInfo(isFavorite: Bool, aliases: [String], source: String) -> String {
        var parts: [String] = []
        if isFavorite, source != L("Favorites") { parts.append(L("Favorites")) }
        if !aliases.isEmpty { parts.append(L("Aliases") + ": " + aliases.joined(separator: ", ")) }
        if !source.isEmpty { parts.append(source) }
        return parts.joined(separator: ", ")
    }

    @objc private func doubleClicked() { choose(openInFinder: NSEvent.modifierFlags.contains(.option)) }

    private func choose(openInFinder: Bool) {
        let row = table.selectedRow
        guard row >= 0, row < results.count else { NSSound.beep(); return }
        finish(results[row].path, openInFinder)
    }

    private func finish(_ path: String?, _ openInFinder: Bool) {
        guard !finished else { return }
        finished = true
        pending?.cancel()
        stopQuery()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        NotificationCenter.default.removeObserver(self)
        if let sheet = panel.attachedSheet { panel.endSheet(sheet, returnCode: .cancel) }
        panel.orderOut(nil)
        onFinish?(path, openInFinder)
    }

    func windowWillClose(_ notification: Notification) { finish(nil, false) }

    /// 關掉視窗（等同按 Esc）
    func close() { finish(nil, false) }

    /// 正在編輯別名（sheet 開著）
    var isEditing: Bool { panel.attachedSheet != nil }

    /// 視窗已經開著時再叫一次：拉到前面就好
    func focus() {
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        if panel.attachedSheet == nil { panel.makeFirstResponder(field) }
    }

    /// 跟 Spotlight 一樣：點了視窗外面就關掉。編輯別名的 sheet 開著時不算
    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.finished, !self.panel.isKeyWindow, self.panel.attachedSheet == nil else { return }
            self.closedByClickingAway = true
            self.finish(nil, false)
        }
    }

    /// 鍵盤上 1–9 的實體按鍵代碼
    private static let numberKeyCodes: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    private func copyPath(row: Int) {
        guard row >= 0, row < results.count else {
            Log.jump.notice("Search: ⌘C with no result selected")
            NSSound.beep(); return
        }
        let path = results[row].path
        Log.jump.notice("Search: copied the selected folder's path")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        status.stringValue = String(format: L("Copied “%@”"), leftToRight((path as NSString).abbreviatingWithTildeInPath))
    }

    // MARK: 別名

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let row = table.clickedRow
        guard row >= 0, row < results.count else { return }
        let path = results[row].path
        let edit = ClosureMenuItem(title: L("Edit Aliases…")) { [weak self] in self?.editAliases(row: row) }
        edit.keyEquivalent = "e"   // 選單上也看得到快捷鍵
        menu.addItem(edit)
        let clear = ClosureMenuItem(title: L("Clear Aliases")) { [weak self] in
            Store.setAliases([], for: path)
            self?.refresh(keeping: path)
        }
        clear.isEnabled = !Store.aliases(for: path).isEmpty
        if !clear.isEnabled { clear.action = nil }
        menu.addItem(clear)
        menu.addItem(.separator())
        let isFavorite = Store.favorites.contains(path)
        let favorite = ClosureMenuItem(title: isFavorite ? L("Remove from Favorites") : L("Add to Favorites")) { [weak self] in
            self?.toggleFavorite(row: row)
        }
        favorite.keyEquivalent = "d"
        menu.addItem(favorite)
        if Folders.recent(for: app).contains(path) {
            menu.addItem(ClosureMenuItem(title: L("Remove from Recent")) { [weak self] in
                Store.removeFromRecent(path)
                self?.loadLocal()
                self?.refresh(keeping: path)
            })
        }
        let new = ClosureMenuItem(title: L("New Folder Inside…")) { [weak self] in self?.newFolder(row: row) }
        new.keyEquivalent = "n"
        menu.addItem(new)
        let copy = ClosureMenuItem(title: L("Copy Path")) { [weak self] in self?.copyPath(row: row) }
        copy.keyEquivalent = "c"
        menu.addItem(copy)
        menu.addItem(ClosureMenuItem(title: L("Open in Finder")) { [weak self] in self?.finish(path, true) })
    }

    /// ⌘N 或右鍵：在選取的資料夾裡新增資料夾，建好就跳過去（沒有對話框時在 Finder 打開）
    private func newFolder(row: Int) {
        guard row >= 0, row < results.count else { NSSound.beep(); return }
        NewFolder.prompt(in: results[row].path, sheetFor: panel) { [weak self] created in
            guard let self, !self.finished else { return }
            if let created {
                self.finish(created, false)
            } else if !NSApp.isActive {   // sheet 開著時使用者點了別的 App
                self.closedByClickingAway = true
                self.finish(nil, false)
            } else {
                self.panel.makeFirstResponder(self.field)
            }
        }
    }

    /// ⌘D 或右鍵：加入我的最愛，已經在裡面就移出
    private func toggleFavorite(row: Int) {
        guard row >= 0, row < results.count else { NSSound.beep(); return }
        let path = results[row].path
        Store.toggleFavorite(path)
        // 從 Spotlight 或子資料夾加入的，也放進本機清單，之後清空搜尋框時看得到
        if Store.favorites.contains(path), !local.contains(where: { $0.path == path }) {
            local.append(Result(path: path, source: L("Favorites")))
        }
        refresh(keeping: path)
    }

    /// 重新整理清單，並保持選在同一個資料夾
    private func refresh(keeping path: String) {
        update(spotlight: lastSpotlight)
        select(path)
        panel.makeFirstResponder(field)
    }

    private func select(_ path: String) {
        guard let index = results.firstIndex(where: { $0.path == path }) else { return }
        table.selectRowIndexes([index], byExtendingSelection: false)
        table.scrollRowToVisible(index)
    }

    private func editAliases(row: Int) {
        guard row >= 0, row < results.count else { NSSound.beep(); return }
        let path = results[row].path
        AliasEditor.prompt(for: path, sheetFor: panel) { [weak self] in
            guard let self, !self.finished else { return }
            if !NSApp.isActive {   // sheet 開著時使用者點了別的 App
                self.closedByClickingAway = true
                self.finish(nil, false)
                return
            }
            // 新設別名的資料夾（例如來自 Spotlight）也放進本機清單
            if !Store.aliases(for: path).isEmpty, !self.local.contains(where: { $0.path == path }) {
                self.local.append(Result(path: path, source: L("Aliases")))
            }
            self.refresh(keeping: path)
        }
    }

    // MARK: 表格

    func numberOfRows(in tableView: NSTableView) -> Int { results.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let r = results[row]
        let cell = NSTableCellView()
        let icon = NSImageView(image: Folders.icon(for: r.path))
        icon.imageScaling = .scaleProportionallyUpOrDown
        let name = NSTextField(labelWithString: "")
        name.font = .systemFont(ofSize: 13, weight: .medium)
        name.stringValue = shown.names[r.path] ?? Folders.displayName(for: r.path)
        name.lineBreakMode = .byTruncatingTail
        let path = NSTextField(labelWithString: (r.path as NSString).abbreviatingWithTildeInPath)
        path.font = .systemFont(ofSize: 11)
        path.textColor = .secondaryLabelColor
        path.lineBreakMode = .byTruncatingMiddle
        let aliases = shown.aliases[r.path] ?? [], isFavorite = shown.favorites.contains(r.path)
        // 右邊：♥（我的最愛）→ 🏷 別名 → 來源 → ⌘ 數字。別名很長時只截短別名，其他的都看得到
        let tags = NSTextField(labelWithString: ""), source = NSTextField(labelWithString: "")
        let small = NSFont.systemFont(ofSize: 10)
        let info = NSMutableAttributedString()
        if isFavorite {
            info.append(NSAttributedString(string: "♥ ", attributes: [.foregroundColor: NSColor.systemPink, .font: NSFont.systemFont(ofSize: 12, weight: .bold)]))
        }
        if !aliases.isEmpty {
            info.append(NSAttributedString(string: "🏷 " + aliases.joined(separator: ", "),
                                           attributes: [.foregroundColor: NSColor.tertiaryLabelColor, .font: small]))
        }
        let truncating = NSMutableParagraphStyle()
        truncating.lineBreakMode = .byTruncatingTail
        info.addAttribute(.paragraphStyle, value: truncating, range: NSRange(location: 0, length: info.length))
        tags.attributedStringValue = info
        tags.setAccessibilityElement(false)
        source.stringValue = (aliases.isEmpty ? "" : "·  ")
            + [r.source, row < 9 ? leftToRight("⌘\(row + 1)") : ""].filter { !$0.isEmpty }.joined(separator: "  ·  ")
        source.font = small
        source.textColor = .tertiaryLabelColor
        if Localization.isRightToLeft { source.baseWritingDirection = .rightToLeft }
        // 旁白不唸 ♥、🏷 這些符號，改唸文字
        source.setAccessibilityLabel(Self.spokenInfo(isFavorite: isFavorite, aliases: aliases, source: r.source))
        icon.setAccessibilityElement(false)
        source.setContentCompressionResistancePriority(.required, for: .horizontal)
        source.setContentHuggingPriority(.required, for: .horizontal)
        // 空間不夠時：別名最多佔四成，剩下的給名稱
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tags.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        tags.setContentHuggingPriority(.required, for: .horizontal)
        for v in [icon, name, path, tags, source] { v.translatesAutoresizingMaskIntoConstraints = false; cell.addSubview(v) }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 28), icon.heightAnchor.constraint(equalToConstant: 28),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            name.topAnchor.constraint(equalTo: cell.topAnchor, constant: 3),
            name.trailingAnchor.constraint(lessThanOrEqualTo: tags.leadingAnchor, constant: -8),
            tags.trailingAnchor.constraint(equalTo: source.leadingAnchor, constant: aliases.isEmpty ? 0 : -4),
            tags.widthAnchor.constraint(lessThanOrEqualTo: cell.widthAnchor, multiplier: 0.4),
            tags.firstBaselineAnchor.constraint(equalTo: source.firstBaselineAnchor),
            path.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            path.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 1),
            path.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            source.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            source.centerYAnchor.constraint(equalTo: name.centerYAnchor),
        ])
        return cell
    }
}
