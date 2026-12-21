// SubfolderMenu.swift — 右鍵選單裡一層層瀏覽子資料夾，點一下就跳過去
// SubfolderMenu.swift — browse subfolders level by level from a context menu

import Cocoa

/// 打開時才讀取資料夾內容的選單。沒有子資料夾的項目點一下就跳；
/// 有子資料夾的項目再展開一層，最上面是「跳到這裡」
@MainActor
final class SubfolderMenu: NSMenu, NSMenuDelegate {
    /// 每一層最多列幾個，太多會讓選單又長又慢
    static let limit = 100

    private let folder: String
    private let includeSelf: Bool
    private let onPick: (String) -> Void

    init(folder: String, includeSelf: Bool, onPick: @escaping (String) -> Void) {
        self.folder = folder
        self.includeSelf = includeSelf
        self.onPick = onPick
        super.init(title: "")
        delegate = self
        // 先放一個占位，讓上一層的項目顯示成可展開
        addItem(NSMenuItem(title: "…", action: nil, keyEquivalent: ""))
    }

    required init(coder: NSCoder) { fatalError() }

    nonisolated func menuNeedsUpdate(_ menu: NSMenu) {
        MainActor.assumeIsolated { rebuild() }
    }

    private func rebuild() {
        removeAllItems()
        if includeSelf {
            let here = ClosureMenuItem(title: String(format: L("Jump to “%@”"), Store.displayName(for: folder))) {
                [onPick, folder] in onPick(folder)
            }
            here.image = Self.icon(for: folder)
            addItem(here)
            addItem(.separator())
        }
        let children = Self.subfolders(of: folder)
        // 網路磁碟：不逐一檢查每個子資料夾還有沒有下一層，一律可以再展開
        let local = Self.isLocal(folder)
        if children.isEmpty {
            let none = NSMenuItem(title: L("No Subfolders"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            addItem(none)
            return
        }
        for child in children.prefix(Self.limit) {
            let name = FileManager.default.displayName(atPath: child)
            let item: NSMenuItem
            if !local || Self.hasSubfolders(child) {
                item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
                item.submenu = SubfolderMenu(folder: child, includeSelf: true, onPick: onPick)
            } else {
                item = ClosureMenuItem(title: name) { [onPick] in onPick(child) }
            }
            item.image = Self.icon(for: child)
            item.toolTip = child
            addItem(item)
        }
        if children.count > Self.limit {
            let more = NSMenuItem(title: String(format: L("%d more…"), children.count - Self.limit),
                                  action: nil, keyEquivalent: "")
            more.isEnabled = false
            addItem(more)
        }
    }

    private static func icon(for path: String) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// 直接在這個資料夾裡的子資料夾（不含隱藏的、App 這類套件），依 Finder 的方式排序
    static func subfolders(of folder: String) -> [String] {
        let url = URL(fileURLWithPath: folder)
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        return items.filter { item in
            guard let values = try? item.resourceValues(forKeys: Set(keys)) else { return false }
            return values.isDirectory == true && values.isPackage != true
        }
        .map(\.path)
        .sorted { ($0 as NSString).lastPathComponent.localizedStandardCompare(($1 as NSString).lastPathComponent) == .orderedAscending }
    }

    static func isLocal(_ path: String) -> Bool {
        var info = statfs()
        guard statfs(path, &info) == 0 else { return false }
        return (info.f_flags & UInt32(MNT_LOCAL)) != 0
    }

    static func hasSubfolders(_ folder: String) -> Bool {
        guard let enumerator = FileManager.default.enumerator(
            at: URL(fileURLWithPath: folder), includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants, .skipsPackageDescendants]) else { return false }
        for case let item as URL in enumerator {
            let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if values?.isDirectory == true, values?.isPackage != true { return true }
        }
        return false
    }
}
