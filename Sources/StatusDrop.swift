// StatusDrop.swift — 把 Finder 裡的資料夾拖到選單列圖示上，就加入我的最愛
// StatusDrop.swift — drop folders from Finder onto the menu bar icon to add them to Favorites

import Cocoa

/// 蓋在選單列按鈕上的透明視圖：只接收拖曳，滑鼠點擊照樣交給底下的按鈕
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

    override func hitTest(_ point: NSPoint) -> NSView? { nil }   // 點擊穿透到按鈕

    /// 拖進來的項目裡，真正是資料夾的那些（App 這類套件不算）
    static func folders(from info: NSDraggingInfo) -> [String] {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        return urls.map(\.path).filter { Folders.isFolder($0) && !NSWorkspace.shared.isFilePackage(atPath: $0) }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let ok = !Self.folders(from: sender).isEmpty
        highlighted = ok
        return ok ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { highlighted = false }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlighted = false
        let folders = Self.folders(from: sender)
        guard !folders.isEmpty else { return false }
        onDrop?(folders)
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard highlighted else { return }
        NSColor.controlAccentColor.withAlphaComponent(0.35).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 2), xRadius: 4, yRadius: 4).fill()
    }
}
