// StatusDrop.swift — 從 Finder 拖資料夾進來就加入我的最愛：選單列圖示、設定裡的我的最愛清單
// StatusDrop.swift — drop folders from Finder onto the menu bar icon or the Favorites list

import Cocoa

/// 拖進來的項目裡，真正是資料夾的那些（App 這類套件不算）
@MainActor
enum FolderDrop {
    static func folders(from info: NSDraggingInfo) -> [String] {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        // 在背景檢查、最多等一下子：從睡著的硬碟或斷線的伺服器拖東西經過時，不會卡住
        return SubfolderMenu.readInBackground(waitAtMost: 0.3) {
            urls.prefix(200).filter {
                let values = try? $0.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                return values?.isDirectory == true && values?.isPackage != true
            }.map(\.path)
        } late: { _ in } ?? []
    }

    static func highlight(_ rect: NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
    }
}

/// 蓋在選單列按鈕上的視圖：接收拖曳；滑鼠點擊轉給底下的按鈕（打開選單）
@MainActor
final class StatusDropView: NSView {
    var onDrop: (([String]) -> Void)?
    private var highlighted = false { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
        autoresizingMask = [.width, .height]
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func mouseDown(with event: NSEvent) { (superview as? NSButton)?.performClick(nil) }
    override func rightMouseDown(with event: NSEvent) { (superview as? NSButton)?.performClick(nil) }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let ok = !FolderDrop.folders(from: sender).isEmpty
        highlighted = ok
        return ok ? .copy : []
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { highlighted = false }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlighted = false
        let folders = FolderDrop.folders(from: sender)
        guard !folders.isEmpty else { return false }
        onDrop?(folders)
        return true
    }
    override func draw(_ dirtyRect: NSRect) {
        if highlighted { FolderDrop.highlight(bounds.insetBy(dx: 1, dy: 2)) }
    }
}

/// 側邊欄的底：接收從 Finder 或存檔視窗拖過來的資料夾
@MainActor
final class SidebarDropView: NSVisualEffectView {
    /// 拖到這個位置（視窗座標）；folders 是拖著的資料夾。回傳 false 代表這裡不收
    var onHover: ((_ folders: [String], NSPoint) -> Bool)?
    var onDrop: ((_ folders: [String], NSPoint) -> Bool)?
    var onLeave: (() -> Void)?
    /// 進來時讀一次就好，不要每次移動都去檢查磁碟
    private var folders: [String] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func hover(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !folders.isEmpty, onHover?(folders, sender.draggingLocation) == true else { return [] }
        // 來源不一定允許「拷貝」（例如只允許連結），挑一個它接受的；檔案本身都不會動
        let allowed = sender.draggingSourceOperationMask
        return [.copy, .link, .generic].first { allowed.contains($0) } ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        folders = FolderDrop.folders(from: sender)
        return hover(sender)
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { hover(sender) }
    override func draggingExited(_ sender: NSDraggingInfo?) { folders = []; onLeave?() }
    override func draggingEnded(_ sender: NSDraggingInfo) { folders = []; onLeave?() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { onLeave?() }
        return !folders.isEmpty && onDrop?(folders, sender.draggingLocation) == true
    }
}

/// 設定裡我的最愛的清單：整個捲動區都可以放資料夾，裡面的按鈕照常可以點
@MainActor
final class FolderDropScrollView: NSScrollView {
    var onDrop: (([String]) -> Void)?
    private let overlay = HighlightOverlay()

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
        overlay.autoresizingMask = [.width, .height]
        overlay.frame = bounds
        overlay.isHidden = true
        addSubview(overlay)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let ok = !FolderDrop.folders(from: sender).isEmpty
        overlay.frame = bounds
        overlay.isHidden = !ok
        return ok ? .copy : []
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { overlay.isHidden = true }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        overlay.isHidden = true
        let folders = FolderDrop.folders(from: sender)
        guard !folders.isEmpty else { return false }
        onDrop?(folders)
        return true
    }

    /// 只負責畫出拖曳時的強調色，不攔截滑鼠
    private final class HighlightOverlay: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func draw(_ dirtyRect: NSRect) { FolderDrop.highlight(bounds.insetBy(dx: 2, dy: 2)) }
    }
}
