// StatusDrop.swift — 從 Finder 拖資料夾進來就加入我的最愛：選單列圖示、設定裡的我的最愛清單
// StatusDrop.swift — drop folders from Finder onto the menu bar icon or the Favorites list

import Cocoa

/// 拖進來的項目裡，真正是資料夾的那些（App 這類套件不算）
@MainActor
enum FolderDrop {
    static func folders(from info: NSDraggingInfo) -> [String] {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        return urls.map(\.path).filter { Folders.isFolder($0) && !NSWorkspace.shared.isFilePackage(atPath: $0) }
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
