// Settings.swift — 設定值、語言切換、快捷鍵選項、登入時啟動
// Settings storage, in-app language selection, shortcut presets, launch at login

import Cocoa
import Carbon
import ServiceManagement

extension Notification.Name {
    /// 跳過或存檔到某個資料夾，「最近使用」的順序變了
    static let hopsheetRecentChanged = Notification.Name("HopsheetRecentChanged")
    /// 任何設定改變時發出；側邊欄、快捷鍵、設定視窗會各自更新
    static let hopsheetSettingsChanged = Notification.Name("HopsheetSettingsChanged")
}

// MARK: - 儲存的設定與資料（UserDefaults）

enum Store {
    private static var defaults: UserDefaults { .standard }

    private static func bool(_ key: String, _ fallback: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? fallback
    }

    private static func int(_ key: String, _ fallback: Int) -> Int {
        defaults.object(forKey: key) as? Int ?? fallback
    }

    /// 通知其他部分「設定變了」
    static func changed() {
        NotificationCenter.default.post(name: .hopsheetSettingsChanged, object: nil)
    }

    // 資料
    static var favorites: [String] {
        get { defaults.stringArray(forKey: "favorites") ?? [] }
        set {
            defaults.set(newValue, forKey: "favorites")
            // 每個我的最愛另外存一份 bookmark：資料夾改名或搬走時還找得到
            var marks = favoriteBookmarks.filter { newValue.contains($0.key) }
            for path in newValue where marks[path] == nil {
                if let data = FavoriteBookmarks.make(for: path) { marks[path] = data }
            }
            favoriteBookmarks = marks
            favoriteNames = favoriteNames.filter { newValue.contains($0.key) }
        }
    }

    // MARK: 我的最愛的自訂名稱（只改 Hopsheet 裡顯示的名稱，不改真正的資料夾）

    private(set) static var favoriteNames: [String: String] {
        get { defaults.dictionary(forKey: "favoriteNames") as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: "favoriteNames") }
    }

    static func customName(for path: String) -> String? {
        favoriteNames[path]
    }

    /// 側邊欄、選單、設定裡顯示的名稱：有自訂名稱就用它，否則用資料夾名稱
    static func displayName(for path: String) -> String {
        favoriteNames[path] ?? Folders.displayName(for: path)
    }

    /// 設定自訂名稱；空白就恢復成資料夾名稱
    static func setCustomName(_ name: String?, for path: String) {
        var names = favoriteNames
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty || trimmed == Folders.displayName(for: path) {
            names[path] = nil
        } else {
            names[path] = trimmed
        }
        favoriteNames = names
        changed()
    }

    // MARK: 資料夾別名（給「搜尋資料夾」用；任何資料夾都能設，一個資料夾可以有好幾個）

    static var folderAliases: [String: [String]] {
        // 一筆一筆轉，有一筆格式不對也不會整份讀不到（之後存回去就把其他的蓋掉了）
        get { (defaults.dictionary(forKey: "folderAliases") ?? [:]).compactMapValues { $0 as? [String] } }
        set { defaults.set(newValue, forKey: "folderAliases") }
    }

    static func aliases(for path: String) -> [String] { folderAliases[path] ?? [] }

    /// 用逗號、頓號、分號或換行分開的別名文字 → 去掉空白與重複（不分大小寫）
    nonisolated static func parseAliases(_ text: String) -> [String] {
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ",，、;；\n"))
        var seen = Set<String>()
        var result: [String] = []
        for part in parts {
            let alias = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !alias.isEmpty, seen.insert(alias.lowercased()).inserted else { continue }
            result.append(alias)
        }
        return result
    }

    /// 設定這個資料夾的別名；空白就刪掉
    static func setAliases(_ aliases: [String], for path: String) {
        var all = folderAliases
        all[path] = aliases.isEmpty ? nil : aliases
        folderAliases = all
        changed()
    }

    private static var favoriteBookmarks: [String: Data] {
        get { defaults.dictionary(forKey: "favoriteBookmarks") as? [String: Data] ?? [:] }
        set { defaults.set(newValue, forKey: "favoriteBookmarks") }
    }

    /// 把已經不在原路徑、但 bookmark 找得到新位置的我的最愛改成新路徑。
    /// 也幫舊版留下、還沒有 bookmark 的我的最愛補上。回傳清單有沒有變。
    private static var bookmarkTried = Set<String>()

    @MainActor @discardableResult
    static func repairFavorites() -> Bool {
        let list = favorites
        let marks = favoriteBookmarks
        var updated = list
        // 網路磁碟上的路徑在背景檢查（PathCheck），斷線時不會卡住
        for (index, path) in list.enumerated() where !PathCheck.exists(path) {
            guard let data = marks[path], let moved = FavoriteBookmarks.resolve(data),
                  moved != path, !updated.contains(moved) else { continue }
            updated[index] = moved
        }
        // 自訂名稱跟著搬到新路徑
        var names = favoriteNames
        for (old, new) in zip(list, updated) where old != new {
            if let name = names.removeValue(forKey: old) { names[new] = name }
        }
        if names != favoriteNames { favoriteNames = names }   // 沒變就不要每次都重寫設定
        // 別名也跟著搬，否則資料夾改名或搬走後別名就失效
        var aliases = folderAliases
        for (old, new) in zip(list, updated) where old != new {
            if let moved = aliases.removeValue(forKey: old) { aliases[new] = parseAliases(((aliases[new] ?? []) + moved).joined(separator: ",")) }
        }
        if aliases != folderAliases { folderAliases = aliases }
        // 起始資料夾也跟著改，否則那個 App 的對話框從此不再跳轉
        let moves = Dictionary(zip(list, updated).filter { $0 != $1 }, uniquingKeysWith: { first, _ in first })
        if !moves.isEmpty {
            let starts = appStartFolders
            let fixed = starts.mapValues { moves[$0] ?? $0 }
            if fixed != starts { appStartFolders = fixed }
        }
        // 網路磁碟上的我的最愛不建 bookmark；這次執行中試過一次就不再試，免得每次都重寫清單
        let missingMarks = list.contains { marks[$0] == nil && !bookmarkTried.contains($0) }
        if updated != list || missingMarks {
            bookmarkTried.formUnion(updated)
            favorites = updated   // setter 會替新路徑建立 bookmark、清掉舊的
        }
        return updated != list
    }

    /// 不顯示側邊欄的 App（bundle ID）
    static var sidebarHiddenApps: [String] {
        get { defaults.stringArray(forKey: "sidebarHiddenApps") ?? [] }
        set { defaults.set(newValue, forKey: "sidebarHiddenApps") }
    }

    static func toggleSidebarHidden(_ bundleID: String) {
        var list = sidebarHiddenApps
        if list.contains(bundleID) {
            list.removeAll { $0 == bundleID }
        } else {
            list.append(bundleID)
        }
        sidebarHiddenApps = list
        changed()
    }

    /// 每個 App 的固定起始資料夾（bundle ID → 路徑）：這個 App 的存檔／開啟視窗一出現就跳過去
    static var appStartFolders: [String: String] {
        get { defaults.dictionary(forKey: "appStartFolders") as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: "appStartFolders") }
    }

    /// path 是 nil 就取消
    static func setStartFolder(_ path: String?, for bundleID: String) {
        var map = appStartFolders
        map[bundleID] = path
        appStartFolders = map
        changed()
    }

    static func appName(for bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        let name = FileManager.default.displayName(atPath: url.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    static var history: [String] {
        get { defaults.stringArray(forKey: "history") ?? [] }
        set { defaults.set(newValue, forKey: "history") }
    }

    // 一般
    /// 空字串 = 跟隨系統；否則是語言代碼，例如 "ja"
    static var language: String {
        get { defaults.string(forKey: "language") ?? "" }
        set { defaults.set(newValue, forKey: "language") }
    }

    /// 全域快捷鍵；nil = 關閉
    static var shortcut: Shortcut? {
        get {
            if let dict = defaults.dictionary(forKey: "shortcut") {
                if dict["off"] as? Bool == true { return nil }
                return Shortcut(dictionary: dict) ?? .default
            }
            // 2.9 以前的設定
            if defaults.object(forKey: "hotKey") != nil {
                return Shortcut.fromLegacyPreset(defaults.integer(forKey: "hotKey"))
            }
            return .default
        }
        set { defaults.set(newValue?.dictionary ?? ["off": true], forKey: "shortcut") }
    }

    /// 跳到最前面 Finder 視窗的快捷鍵；預設關閉
    static var finderShortcut: Shortcut? {
        get { defaults.dictionary(forKey: "finderShortcut").flatMap { Shortcut(dictionary: $0) } }
        set { defaults.set(newValue?.dictionary, forKey: "finderShortcut") }
    }

    /// 直接打開「搜尋資料夾」的快捷鍵；預設關閉，免得搶走其他 App 的按鍵
    static var searchShortcut: Shortcut? {
        get { defaults.dictionary(forKey: "searchShortcut").flatMap { Shortcut(dictionary: $0) } }
        set { defaults.set(newValue?.dictionary, forKey: "searchShortcut") }
    }

    // 側邊欄
    static var showSidebar: Bool {
        get { bool("showSidebar", true) }
        set { defaults.set(newValue, forKey: "showSidebar") }
    }

    /// 0 = 自動（右邊優先）、1 = 固定右邊、2 = 固定左邊
    static var sidebarPosition: Int {
        get { int("sidebarPosition", 0) }
        set { defaults.set(newValue, forKey: "sidebarPosition") }
    }

    static var sidebarWidth: Int {
        get { min(max(int("sidebarWidth", 230), 180), 360) }
        set { defaults.set(newValue, forKey: "sidebarWidth") }
    }

    static var showFinderSection: Bool {
        get { bool("showFinderSection", true) }
        set { defaults.set(newValue, forKey: "showFinderSection") }
    }

    static var showRecentSection: Bool {
        get { bool("showRecentSection", true) }
        set { defaults.set(newValue, forKey: "showRecentSection") }
    }

    static var showFavoritesSection: Bool {
        get { bool("showFavoritesSection", true) }
        set { defaults.set(newValue, forKey: "showFavoritesSection") }
    }

    /// 側邊欄裡收合起來的區塊
    enum Section: String, CaseIterable { case favorites, recent, finder }

    static var collapsedSections: Set<Section> {
        get { Set((defaults.stringArray(forKey: "collapsedSections") ?? []).compactMap(Section.init(rawValue:))) }
        set { defaults.set(newValue.map(\.rawValue).sorted(), forKey: "collapsedSections") }
    }

    static var recentLimit: Int {
        get { min(max(int("recentLimit", 8), 3), 20) }
        set { defaults.set(newValue, forKey: "recentLimit") }
    }

    static var includeFinderRecent: Bool {
        get { bool("includeFinderRecent", true) }
        set { defaults.set(newValue, forKey: "includeFinderRecent") }
    }

    /// 「最近使用」先列出目前這個 App 用過的資料夾（預設關閉）
    static var recentPerApp: Bool {
        get { bool("recentPerApp", false) }
        set { defaults.set(newValue, forKey: "recentPerApp") }
    }

    // 進階
    /// 0 = 快、1 = 標準、2 = 慢
    static var jumpSpeed: Int {
        get { int("jumpSpeed", 1) }
        set { defaults.set(newValue, forKey: "jumpSpeed") }
    }

    static var jumpDelayFactor: Double {
        [0.6, 1.0, 1.7][min(max(jumpSpeed, 0), 2)]
    }

    /// 對話框開著時點背景的 Finder 視窗，就讓對話框跳到那個資料夾（預設關閉）
    static var clickFinderToJump: Bool {
        get { bool("clickFinderToJump", false) }
        set { defaults.set(newValue, forKey: "clickFinderToJump") }
    }

    /// 存檔／開啟後，把檔案所在的資料夾記進「最近使用」
    static var learnSavedFolders: Bool {
        get { bool("learnSavedFolders", true) }
        set { defaults.set(newValue, forKey: "learnSavedFolders") }
    }

    /// 自動檢查更新（Updater.autoCheck 用）。預設關閉：不主動連網，也不跳出更新提醒
    static var updateAutoCheck: Bool {
        get { bool("updateAutoCheck", false) }
        set { defaults.set(newValue, forKey: "updateAutoCheck") }
    }

    /// 資料夾快捷鍵 ⌘1–⌘0、⌃⌥1–⌃⌥0（我的最愛、最近使用、Finder 視窗，連續編號）
    static var folderShortcuts: Bool {
        get { bool("folderShortcuts", true) }
        set { defaults.set(newValue, forKey: "folderShortcuts") }
    }

    /// 在 Finder 打開資料夾時，已經有視窗就開成新的標籤頁
    static var openInTabs: Bool {
        get { bool("openInTabs", true) }
        set { defaults.set(newValue, forKey: "openInTabs") }
    }

    static var restoreClipboard: Bool {
        get { bool("restoreClipboard", true) }
        set { defaults.set(newValue, forKey: "restoreClipboard") }
    }

    /// 可以調整大小的視窗上次的位置和大小。鍵是 autosave 名稱，值是 macOS 自己存的格式：
    /// 「x y 寬 高 螢幕x 螢幕y 螢幕寬 螢幕高」。換到不同大小的螢幕時，macOS 會自己調整
    static let windowFrameNames = ["HopsheetSearchWindow", "HopsheetHelpWindow", "HopsheetChangelogWindow"]

    static var windowFrames: [String: String] {
        get {
            var frames: [String: String] = [:]
            for name in windowFrameNames { frames[name] = defaults.string(forKey: "NSWindow Frame " + name) }
            return frames
        }
        set {
            for name in windowFrameNames {
                guard let frame = newValue[name] else {
                    // 匯出時還沒調整過大小：回到預設
                    defaults.removeObject(forKey: "NSWindow Frame " + name)
                    continue
                }
                guard isValidWindowFrame(frame) else { continue }
                defaults.set(frame, forKey: "NSWindow Frame " + name)
            }
        }
    }

    static func isValidWindowFrame(_ text: String) -> Bool {
        let parts = text.split(separator: " ")
        let numbers = parts.compactMap { Double($0) }.filter { $0.isFinite && abs($0) < 100_000 }
        return parts.count == 8 && numbers.count == 8 && numbers[2] >= 200 && numbers[3] >= 200
    }

    /// 重設所有設定（保留我的最愛與最近紀錄）
    static func resetSettings() {
        for key in ["language", "hotKey", "shortcut", "showSidebar", "sidebarPosition", "sidebarWidth",
                    "showFinderSection", "showRecentSection", "showFavoritesSection",
                    "recentLimit", "includeFinderRecent", "jumpSpeed", "restoreClipboard", "sidebarHiddenApps", "clickFinderToJump", "hiddenRecent", "finderShortcut", "searchShortcut", "learnSavedFolders", "appStartFolders", "useCounts", "updateAutoCheck", "folderShortcuts", "openInTabs", "recentPerApp", "collapsedSections"]
            + windowFrameNames.map({ "NSWindow Frame " + $0 }) {
            defaults.removeObject(forKey: key)
        }
    }

    /// 每個資料夾跳過幾次（搜尋資料夾用來把常用的排前面）
    static var useCounts: [String: Int] {
        get {
            // 限制範圍：資料損壞成極大的數字時，加總才不會溢位當掉
            (defaults.dictionary(forKey: "useCounts") ?? [:]).compactMapValues { ($0 as? Int).map { min(max($0, 0), 1_000_000) } }
        }
        set { defaults.set(newValue, forKey: "useCounts") }
    }

    /// 每個 App 用過的資料夾：每一列是 [bundle ID, 最近的資料夾, 次近的…]，最近用過的 App 在最前面。
    /// 開關沒打開時也會記，之後打開就馬上有內容
    private static var appHistory: [[String]] {
        get { (defaults.array(forKey: "appHistory") ?? []).compactMap { $0 as? [String] }.filter { $0.count > 1 } }
        set { defaults.set(newValue, forKey: "appHistory") }
    }

    static func recentFolders(of app: String) -> [String] {
        Array(appHistory.first { $0[0] == app }?.dropFirst() ?? [])
    }

    static func clearHistory() {
        history = []
        appHistory = []
        useCounts = [:]   // 搜尋資料夾的「常用」排序也一起清掉
    }

    /// app：在哪個 App 的對話框裡用的（bundle ID）
    static func addHistory(_ path: String, app: String? = nil) {
        if let app {
            let folders = [path] + recentFolders(of: app).filter { $0 != path }
            appHistory = Array(([[app] + folders.prefix(10)] + appHistory.filter { $0[0] != app }).prefix(40))
        }
        var list = history.filter { $0 != path }
        list.insert(path, at: 0)
        history = Array(list.prefix(30))
        var counts = useCounts
        counts[path, default: 0] += 1
        if counts.count > 300 {
            // 超過 300 個時只留最常用的 200 個（一次多清一些，才不會每個新資料夾都讓次數減半）。
            // 這次跳的一定留著；其他的次數減半，新資料夾才有機會排上來
            let others = counts.filter { $0.key != path }.sorted { $0.value > $1.value }.prefix(199)
            counts = Dictionary(uniqueKeysWithValues: others.map { ($0.key, max(1, $0.value / 2)) })
            counts[path] = 1
        }
        useCounts = counts
        // 又跳到這個資料夾了，就讓它重新出現在「最近使用」
        if hiddenRecent.contains(path) { hiddenRecent.removeAll { $0 == path } }
        NotificationCenter.default.post(name: .hopsheetRecentChanged, object: nil)
    }

    /// 使用者從「最近使用」移除的資料夾（也用來藏起 Finder 的最近使用項目）
    static var hiddenRecent: [String] {
        get { defaults.stringArray(forKey: "hiddenRecent") ?? [] }
        set { defaults.set(Array(newValue.suffix(200)), forKey: "hiddenRecent") }
    }

    /// 只是藏起來，使用紀錄留著，「讓移除的最近使用資料夾重新出現」才恢復得回來
    static func removeFromRecent(_ path: String) {
        if !hiddenRecent.contains(path) { hiddenRecent.append(path) }
        changed()
    }

    /// 把 path 移到「第 gap 個空隙」：0 是最前面，count 是最後面。位置沒變時回傳原本的清單
    static func reordered(_ list: [String], moving path: String, toGap gap: Int) -> [String] {
        guard let from = list.firstIndex(of: path) else { return list }
        var result = list
        result.remove(at: from)
        result.insert(path, at: min(max(gap > from ? gap - 1 : gap, 0), result.count))
        return result
    }

    /// 把 folders 放到第 gap 個空隙；已經在清單裡的就移到那裡，不會重複
    static func inserting(_ folders: [String], into list: [String], atGap gap: Int) -> [String] {
        var seen = Set<String>()
        let new = folders.filter { seen.insert($0).inserted }
        let gap = min(max(gap, 0), list.count)
        return list[..<gap].filter { !seen.contains($0) } + new + list[gap...].filter { !seen.contains($0) }
    }

    static func toggleFavorite(_ path: String) {
        var list = favorites
        if list.contains(path) {
            list.removeAll { $0 == path }
        } else {
            list.append(path)
        }
        favorites = list
        changed()
    }
}

// MARK: - 匯出／匯入我的最愛（在多台 Mac 之間搬移）

enum FavoritesFile {
    struct Entry: Codable {
        var path: String
        var name: String?
    }

    struct Payload: Codable {
        var app = "Hopsheet"
        var version = 1
        /// 匯出那台 Mac 的家目錄，匯入時把它換成這台的家目錄
        var home: String
        var favorites: [Entry]
        /// 資料夾別名（4.6 起；舊檔案沒有這一項）
        var aliases: [String: [String]]?
        /// 全部設定（4.13 起；只匯出我的最愛時沒有這一項）
        var settings: Settings?
    }

    /// 可以帶到另一台 Mac 的設定。不包含最近使用、使用次數（屬於個人紀錄），
    /// 也不包含登入時啟動、權限和 Finder 工具列按鈕（每台 Mac 要各自設定）
    struct Settings: Codable {
        var language: String?
        /// 三組快捷鍵：沒有這一項就是停用
        var shortcut: Shortcut?
        var finderShortcut: Shortcut?
        var searchShortcut: Shortcut?
        var folderShortcuts: Bool?
        var openInTabs: Bool?
        var showSidebar: Bool?
        var sidebarPosition: Int?
        var sidebarWidth: Int?
        var showFinderSection: Bool?
        var showRecentSection: Bool?
        var showFavoritesSection: Bool?
        var recentLimit: Int?
        var includeFinderRecent: Bool?
        /// 4.22 起
        var recentPerApp: Bool?
        var collapsedSections: [String]?
        var jumpSpeed: Int?
        var clickFinderToJump: Bool?
        var learnSavedFolders: Bool?
        var restoreClipboard: Bool?
        var sidebarHiddenApps: [String]?
        var appStartFolders: [String: String]?
        /// 自動檢查更新（4.13.3 起）。4.13.2 曾用 updateAutoCheck 這個名稱，那時預設是開啟，
        /// 所以不讀舊名稱，免得匯入舊檔案時把它打開
        var checkUpdatesAutomatically: Bool?
        /// 搜尋資料夾、使用說明、版本更新紀錄視窗的位置和大小（macOS 存的格式，4.13.1 起）
        var windowFrames: [String: String]?

        static func current() -> Settings {
            Settings(language: Store.language, shortcut: Store.shortcut, finderShortcut: Store.finderShortcut,
                     searchShortcut: Store.searchShortcut, folderShortcuts: Store.folderShortcuts,
                     openInTabs: Store.openInTabs, showSidebar: Store.showSidebar,
                     sidebarPosition: Store.sidebarPosition, sidebarWidth: Store.sidebarWidth,
                     showFinderSection: Store.showFinderSection, showRecentSection: Store.showRecentSection,
                     showFavoritesSection: Store.showFavoritesSection, recentLimit: Store.recentLimit,
                     includeFinderRecent: Store.includeFinderRecent, recentPerApp: Store.recentPerApp,
                     collapsedSections: Store.collapsedSections.map(\.rawValue).sorted(), jumpSpeed: Store.jumpSpeed,
                     clickFinderToJump: Store.clickFinderToJump, learnSavedFolders: Store.learnSavedFolders,
                     restoreClipboard: Store.restoreClipboard, sidebarHiddenApps: Store.sidebarHiddenApps,
                     appStartFolders: Store.appStartFolders,
                     checkUpdatesAutomatically: Store.updateAutoCheck, windowFrames: Store.windowFrames)
        }

        /// 套用到這台 Mac。檔案可能被改過，超出範圍的值不採用。回傳找不到的起始資料夾
        func apply(translate: (String) -> String) -> Set<String> {
            if let language, language.isEmpty || Localization.languages.contains(where: { $0.code == language }) {
                Store.language = language
            }
            // 不能用的組合：保留這台原本的；沒有這一項：停用
            if shortcut?.isUsable ?? true { Store.shortcut = shortcut }
            if finderShortcut?.isUsable ?? true { Store.finderShortcut = finderShortcut }
            if searchShortcut?.isUsable ?? true { Store.searchShortcut = searchShortcut }
            if let folderShortcuts { Store.folderShortcuts = folderShortcuts }
            if let openInTabs { Store.openInTabs = openInTabs }
            if let showSidebar { Store.showSidebar = showSidebar }
            if let sidebarPosition, (0...2).contains(sidebarPosition) { Store.sidebarPosition = sidebarPosition }
            if let sidebarWidth { Store.sidebarWidth = min(max(sidebarWidth, 180), 360) }
            if let showFinderSection { Store.showFinderSection = showFinderSection }
            if let showRecentSection { Store.showRecentSection = showRecentSection }
            if let showFavoritesSection { Store.showFavoritesSection = showFavoritesSection }
            if let recentLimit { Store.recentLimit = min(max(recentLimit, 3), 20) }
            if let includeFinderRecent { Store.includeFinderRecent = includeFinderRecent }
            if let recentPerApp { Store.recentPerApp = recentPerApp }
            if let collapsedSections { Store.collapsedSections = Set(collapsedSections.compactMap(Store.Section.init(rawValue:))) }
            if let jumpSpeed, (0...2).contains(jumpSpeed) { Store.jumpSpeed = jumpSpeed }
            if let clickFinderToJump { Store.clickFinderToJump = clickFinderToJump }
            if let learnSavedFolders { Store.learnSavedFolders = learnSavedFolders }
            if let restoreClipboard { Store.restoreClipboard = restoreClipboard }
            if let sidebarHiddenApps { Store.sidebarHiddenApps = sidebarHiddenApps }
            if let checkUpdatesAutomatically { Store.updateAutoCheck = checkUpdatesAutomatically }
            if let windowFrames { Store.windowFrames = windowFrames }
            var missing = Set<String>()
            var folders = Store.appStartFolders
            for (app, oldPath) in appStartFolders ?? [:] {
                let path = translate(oldPath)
                guard isFolder(path) else {
                    missing.insert(path)
                    continue
                }
                folders[app] = path
            }
            Store.appStartFolders = folders
            return missing
        }
    }

    /// 只收完整路徑：像 ../.. 這種相對路徑會隨著 Hopsheet 從哪裡啟動而指到不同的地方
    private static func isFolder(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        return path.hasPrefix("/") && FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    static func hasSettings(at url: URL) throws -> Bool {
        try JSONDecoder().decode(Payload.self, from: Data(contentsOf: url)).settings != nil
    }

    /// includeSettings = true：連同全部設定
    static func export(to url: URL, includeSettings: Bool = false) throws {
        let entries = Store.favorites.map { Entry(path: $0, name: Store.customName(for: $0)) }
        let payload = Payload(home: NSHomeDirectory(), favorites: entries,
                              aliases: Store.folderAliases.isEmpty ? nil : Store.folderAliases,
                              settings: includeSettings ? .current() : nil)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(payload).write(to: url, options: .atomic)
    }

    /// 回傳：加入幾個、這台 Mac 上找不到幾個（已經在清單裡的不算）
    /// includeSettings = true：檔案裡有全部設定時也一起套用
    static func importFavorites(from url: URL, includeSettings: Bool = false) throws -> (added: Int, missing: Int) {
        let payload = try JSONDecoder().decode(Payload.self, from: Data(contentsOf: url))
        func translate(_ path: String) -> String {
            guard path == payload.home || path.hasPrefix(payload.home + "/") else { return path }
            return NSHomeDirectory() + path.dropFirst(payload.home.count)
        }
        // 檔案裡真的有全部設定，才照檔案改掉已經有的名稱和順序
        let replace = includeSettings && payload.settings != nil
        var list = Store.favorites
        var names: [(String, String)] = []
        var fileOrder: [String] = []
        var added = 0
        var missingPaths = Set<String>()   // 同一個資料夾在我的最愛和別名裡都找不到時只算一次
        for entry in payload.favorites {
            let path = translate(entry.path)
            if list.contains(path) {
                // 已經有了：匯入全部設定時，自訂名稱和順序照檔案的
                // 檔案裡沒有自訂名稱的，也要清掉後來取的名稱。重複的只算第一個
                if replace, !fileOrder.contains(path) {
                    fileOrder.append(path)
                    names.append((path, entry.name ?? ""))
                }
                continue
            }
            guard isFolder(path) else {
                missingPaths.insert(path)
                continue
            }
            list.append(path)
            fileOrder.append(path)
            if let name = entry.name { names.append((path, name)) }
            added += 1
        }
        if replace {
            // 檔案裡的照檔案的順序排前面，這台 Mac 自己才有的接在後面
            list = fileOrder + list.filter { !fileOrder.contains($0) }
        }
        Store.favorites = list
        for (path, name) in names { Store.setCustomName(name, for: path) }
        // 別名：換成這台的家目錄，資料夾存在才加，和原有的別名合併
        var aliases = Store.folderAliases
        for (oldPath, list) in payload.aliases ?? [:] {
            let path = translate(oldPath)
            guard isFolder(path) else { missingPaths.insert(path); continue }
            aliases[path] = Store.parseAliases(((aliases[path] ?? []) + list).joined(separator: ","))
        }
        Store.folderAliases = aliases
        if includeSettings, let settings = payload.settings {
            missingPaths.formUnion(settings.apply(translate: translate))
        }
        Store.changed()
        return (added, missingPaths.count)
    }
}

// MARK: - 我的最愛的 bookmark
// 想法參考 right-folder 的 FolderSystem.swift（MIT，見 THIRD_PARTY_NOTICES.md）：
// 只替本機磁碟上的資料夾建立 bookmark（網路磁碟可能卡住），解析時不跳視窗、不自動掛載，
// 跟著資料夾跑進垃圾桶的不算。

enum FavoriteBookmarks {
    static func make(for path: String) -> Data? {
        guard isLocal(path) else { return nil }
        return try? URL(fileURLWithPath: path, isDirectory: true)
            .bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    static func resolve(_ data: Data) -> String? {
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting],
                                 relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        let path = url.path
        if path.contains("/.Trash/") || path.contains("/.Trashes/") { return nil }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return nil }
        return path
    }

    private static func isLocal(_ path: String) -> Bool {
        !Folders.isOnNetworkVolume(path)
    }
}

// MARK: - 語言（可在設定中自選，不必跟隨系統）

enum Localization {
    /// Resources 裡附的語言，用各自的語言顯示名稱
    static let languages: [(code: String, name: String)] = [
        ("en", "English"),
        ("zh-Hant", "繁體中文"),
        ("zh-Hans", "简体中文"),
        ("ja", "日本語"),
        ("ko", "한국어"),
        ("th", "ไทย"),
        ("fil", "Filipino"),
        ("vi", "Tiếng Việt"),
        ("id", "Bahasa Indonesia"),
        ("de", "Deutsch"),
        ("fr", "Français"),
        ("it", "Italiano"),
        ("es", "Español"),
        ("pt", "Português"),
        ("ru", "Русский"),
        ("hi", "हिन्दी"),
        ("ar", "العربية"),
        ("he", "עברית"),
        ("fa", "فارسی"),
        ("tr", "Türkçe")
    ]

    private(set) static var bundle: Bundle = .main

    /// 目前選的是由右到左的語言（阿拉伯文、希伯來文、波斯文）
    static var isRightToLeft: Bool { isRightToLeft(bundle.bundleURL.deletingPathExtension().lastPathComponent) }
    static func isRightToLeft(_ code: String) -> Bool { ["ar", "he", "fa"].contains(code) }

    /// 由右到左的句子裡，把「⌃⌥F」「⌘1–⌘9」這類快捷鍵固定成由左到右，不然會顯示成「1⌘」
    static func isolateShortcuts(_ text: String) -> String {
        guard text.contains(where: { "⌃⌥⇧⌘".contains($0) }) else { return text }
        return text.replacingOccurrences(of: "[⌃⌥⇧⌘]+[A-Za-z0-9]*(?:–[⌃⌥⇧⌘]*[A-Za-z0-9]+)?",
                                         with: "\u{2066}$0\u{2069}", options: .regularExpression)
    }

    /// 依照設定選擇翻譯檔。
    /// 同時寫入 AppleLanguages，讓下次啟動時連系統元件（例如由右到左的版面）也用同一種語言。
    static func apply() {
        let code = Store.language
        if !code.isEmpty,
           let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let selected = Bundle(path: path) {
            bundle = selected
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
            // 只有 AppleLanguages 的話文字會換，版面不會由右到左
            UserDefaults.standard.set(isRightToLeft(code), forKey: "AppleTextDirection")
        } else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            UserDefaults.standard.removeObject(forKey: "AppleTextDirection")
            // Bundle.main 選好的語言到結束前都不會變，所以自己依系統的語言順序再選一次
            let system = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? []
            bundle = Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: system).first
                .flatMap { Bundle.main.path(forResource: $0, ofType: "lproj") }
                .flatMap(Bundle.init(path:)) ?? .main
        }
    }
}

/// 取得介面文字。英文原文就是索引鍵，所以找不到翻譯時會顯示英文。
func L(_ key: String) -> String {
    let text = Localization.bundle.localizedString(forKey: key, value: key, table: nil)
    return Localization.isRightToLeft ? Localization.isolateShortcuts(text) : text
}

// MARK: - 快捷鍵選項


// MARK: - 登入時啟動

enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func set(_ enabled: Bool) throws {
        if enabled {
            guard !AppLocation.isReadOnly() else { throw AppLocation.TemporaryLocation() }
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

// MARK: - 重新啟動 App

@MainActor
enum Relauncher {
    static func relaunch() {
        // 等目前的 App 結束後，再用 open 打開一個新的
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? task.run()
        NSApp.terminate(nil)
    }
}
