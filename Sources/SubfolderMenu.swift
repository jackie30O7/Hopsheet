// SubfolderMenu.swift — 右鍵選單裡一層層瀏覽子資料夾，點一下就跳過去
// SubfolderMenu.swift — browse subfolders level by level from a context menu

import Cocoa
import os

/// 打開時才讀取資料夾內容的選單。沒有子資料夾的項目點一下就跳；
/// 有子資料夾的項目再展開一層，最上面是「跳到這裡」
@MainActor
final class SubfolderMenu: NSMenu, NSMenuDelegate {
    /// 每一層最多列幾個，太多會讓選單又長又慢
    nonisolated static let limit = 100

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

    /// 正在背景讀取（斷線的網路磁碟可能很久才有答案，不要重複讀）
    private var loading = false

    /// 子資料夾，以及它底下還有沒有下一層
    typealias Child = (path: String, expandable: Bool)

    private func rebuild() {
        guard !loading else { return }
        loading = true
        // 一律在背景讀：網路磁碟、睡著的外接硬碟、iCloud 上還沒下載的資料夾都可能很慢。
        // 平常一下子就讀完，直接顯示；讀得慢才先顯示「…」，讀到再填進去
        let children = Self.readInBackground(waitAtMost: 0.1) { [folder] in Self.children(of: folder) } late: { [weak self] in
            self?.loading = false
            self?.fill($0)
        }
        if let children {
            loading = false
            fill(children)
            return
        }
        removeAllItems()
        let wait = NSMenuItem(title: "…", action: nil, keyEquivalent: "")
        wait.isEnabled = false
        addItem(wait)
    }

    /// 在背景執行 work，最多等 seconds 秒。等得到就直接回傳；等不到回傳 nil，之後在主執行緒呼叫 late
    static func readInBackground<T: Sendable>(waitAtMost seconds: Double, _ work: @escaping @Sendable () -> T,
                                              late: @escaping @MainActor (T) -> Void) -> T? {
        let box = OSAllocatedUnfairLock<(value: T?, gaveUp: Bool)>(initialState: (nil, false))
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) let late = late
        DispatchQueue.global(qos: .userInitiated).async {
            let value = work()
            let gaveUp = box.withLock { $0.value = value; return $0.gaveUp }
            done.signal()
            if gaveUp { DispatchQueue.main.async { MainActor.assumeIsolated { late(value) } } }
        }
        _ = done.wait(timeout: .now() + seconds)
        // 剛好在放棄的瞬間讀完，也算等到了，不會又呼叫一次 late
        return box.withLock { if $0.value == nil { $0.gaveUp = true }; return $0.value }
    }

    /// 要列出來的子資料夾。網路磁碟上的不逐一檢查還有沒有下一層，一律可以再展開
    nonisolated private static func children(of folder: String) -> [Child] {
        let local = isLocal(folder)
        return subfolders(of: folder).enumerated().map { index, path in
            (path, index < limit && (!local || hasSubfolders(path)))
        }
    }

    private func fill(_ children: [Child]) {
        removeAllItems()
        if includeSelf {
            let here = ClosureMenuItem(title: String(format: L("Jump to “%@”"), menuText(Store.displayName(for: folder)))) {
                [onPick, folder] in onPick(folder)
            }
            here.image = Self.icon(for: folder)
            addItem(here)
            addItem(.separator())
        }
        if children.isEmpty {
            let none = NSMenuItem(title: L("No Subfolders"), action: nil, keyEquivalent: "")
            none.isEnabled = false
            addItem(none)
            return
        }
        for child in children.prefix(Self.limit) {
            let name = menuText(Folders.displayName(for: child.path))
            let item: NSMenuItem
            if child.expandable {
                item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
                item.submenu = SubfolderMenu(folder: child.path, includeSelf: true, onPick: onPick)
            } else {
                item = ClosureMenuItem(title: name) { [onPick] in onPick(child.path) }
            }
            item.image = Self.icon(for: child.path)
            item.toolTip = child.path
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
        let icon = Folders.icon(for: path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// 直接在這個資料夾裡的子資料夾（不含隱藏的、App 這類套件），依 Finder 的方式排序
    nonisolated static func subfolders(of folder: String) -> [String] {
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

    nonisolated static func isLocal(_ path: String) -> Bool {
        !Folders.isOnNetworkVolume(path)   // 不問伺服器，斷線時也不會卡住
    }

    /// 直接讀目錄清單裡的類型，不逐一查詢每個檔案：資料夾裡有上千張照片時，選單才不會卡住
    nonisolated static func hasSubfolders(_ folder: String) -> Bool {
        // 符號連結（例如 /tmp）打不開，改看 subfolders(of:) 列不列得出來
        let fd = Darwin.open(folder, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return !subfolders(of: folder).isEmpty }
        guard let dir = fdopendir(fd) else { close(fd); return false }
        defer { closedir(dir) }
        while let entry = readdir(dir) {
            let type = Int32(entry.pointee.d_type)
            // DT_UNKNOWN：少數檔案系統不提供類型，才需要另外查
            guard type == DT_DIR || type == DT_UNKNOWN else { continue }
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) { String(cString: $0) }
            }
            guard !name.hasPrefix(".") else { continue }
            let url = URL(fileURLWithPath: folder).appendingPathComponent(name)
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .isHiddenKey])
            if values?.isDirectory == true, values?.isPackage != true, values?.isHidden != true { return true }
        }
        return false
    }
}

/// 選單裡的名稱或路徑太長時從中間截短，選單才不會比螢幕還寬（完整路徑在提示裡看得到）
func menuText(_ text: String, width: CGFloat = 320, font: NSFont = .menuFont(ofSize: 0)) -> String {
    func fits(_ s: String) -> Bool { (s as NSString).size(withAttributes: [.font: font]).width <= width }
    guard !fits(text) else { return text }
    let all = Array(text)
    var low = 0, high = all.count   // 留幾個字：用二分法找放得下的最多字數
    func shortened(_ keep: Int) -> String { String(all.prefix((keep + 1) / 2)) + "…" + String(all.suffix(keep / 2)) }
    while low < high {
        let middle = (low + high + 1) / 2
        if fits(shortened(middle)) { low = middle } else { high = middle - 1 }
    }
    return shortened(low)
}

/// 「上層資料夾」的子選單，由近到遠；已經在最上層就沒有
@MainActor
func enclosingFoldersItem(of path: String, onPick: @escaping (String) -> Void) -> NSMenuItem? {
    let folders = Folders.ancestors(of: path)
    guard !folders.isEmpty else { return nil }
    let menu = NSMenu()
    for folder in folders {
        let item = ClosureMenuItem(title: menuText(Folders.displayName(for: folder))) { onPick(folder) }
        let icon = Folders.icon(for: folder)
        icon.size = NSSize(width: 16, height: 16)
        item.image = icon
        item.toolTip = folder
        menu.addItem(item)
    }
    let item = NSMenuItem(title: L("Enclosing Folders"), action: nil, keyEquivalent: "")
    item.submenu = menu
    return item
}
