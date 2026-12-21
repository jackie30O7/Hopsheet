// Settings.swift — 設定值、語言切換、快捷鍵選項、登入時啟動
// Settings storage, in-app language selection, shortcut presets, launch at login

import Cocoa
import Carbon
import ServiceManagement

extension Notification.Name {
    /// 任何設定改變時發出；側邊欄、快捷鍵、設定視窗會各自更新
    static let folderJumpSettingsChanged = Notification.Name("FolderJumpSettingsChanged")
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
        NotificationCenter.default.post(name: .folderJumpSettingsChanged, object: nil)
    }

    // 資料
    static var favorites: [String] {
        get { defaults.stringArray(forKey: "favorites") ?? [] }
        set { defaults.set(newValue, forKey: "favorites") }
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

    static var hotKey: Int {
        get { int("hotKey", HotKeyPreset.controlOptionF.rawValue) }
        set { defaults.set(newValue, forKey: "hotKey") }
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

    static var recentLimit: Int {
        get { min(max(int("recentLimit", 8), 3), 20) }
        set { defaults.set(newValue, forKey: "recentLimit") }
    }

    static var includeFinderRecent: Bool {
        get { bool("includeFinderRecent", true) }
        set { defaults.set(newValue, forKey: "includeFinderRecent") }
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

    static var restoreClipboard: Bool {
        get { bool("restoreClipboard", true) }
        set { defaults.set(newValue, forKey: "restoreClipboard") }
    }

    /// 重設所有設定（保留我的最愛與最近紀錄）
    static func resetSettings() {
        for key in ["language", "hotKey", "showSidebar", "sidebarPosition", "sidebarWidth",
                    "showFinderSection", "showRecentSection", "showFavoritesSection",
                    "recentLimit", "includeFinderRecent", "jumpSpeed", "restoreClipboard"] {
            defaults.removeObject(forKey: key)
        }
    }

    static func addHistory(_ path: String) {
        var list = history.filter { $0 != path }
        list.insert(path, at: 0)
        history = Array(list.prefix(30))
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

    /// 依照設定選擇翻譯檔。
    /// 同時寫入 AppleLanguages，讓下次啟動時連系統元件（例如由右到左的版面）也用同一種語言。
    static func apply() {
        let code = Store.language
        if !code.isEmpty,
           let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let selected = Bundle(path: path) {
            bundle = selected
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        } else {
            bundle = .main
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
    }
}

/// 取得介面文字。英文原文就是索引鍵，所以找不到翻譯時會顯示英文。
func L(_ key: String) -> String {
    Localization.bundle.localizedString(forKey: key, value: key, table: nil)
}

// MARK: - 快捷鍵選項

enum HotKeyPreset: Int, CaseIterable {
    case off, controlOptionF, controlOptionJ, controlOptionG, controlOptionSpace

    static var current: HotKeyPreset { HotKeyPreset(rawValue: Store.hotKey) ?? .controlOptionF }

    var label: String {
        switch self {
        case .off: return L("Off")
        case .controlOptionF: return "⌃⌥F"
        case .controlOptionJ: return "⌃⌥J"
        case .controlOptionG: return "⌃⌥G"
        case .controlOptionSpace: return "⌃⌥Space"
        }
    }

    /// 快捷鍵的字母（依鍵盤配置找實際按鍵用）；空白鍵沒有
    var letter: Character? {
        switch self {
        case .controlOptionF: return "f"
        case .controlOptionJ: return "j"
        case .controlOptionG: return "g"
        case .off, .controlOptionSpace: return nil
        }
    }

    var keyCode: Int? {
        switch self {
        case .off: return nil
        case .controlOptionF: return kVK_ANSI_F
        case .controlOptionJ: return kVK_ANSI_J
        case .controlOptionG: return kVK_ANSI_G
        case .controlOptionSpace: return kVK_Space
        }
    }
}

// MARK: - 登入時啟動

enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func set(_ enabled: Bool) throws {
        if enabled {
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
