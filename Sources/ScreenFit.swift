import Cocoa

/// 內容比螢幕高的視窗（小螢幕，或把顯示調成「放大文字」）改成可以捲動，底部的項目才按得到。
@MainActor
enum ScreenFit {
    /// 視窗（含標題列）最高可以到多少
    static func availableHeight(for window: NSWindow?) -> CGFloat {
        (window?.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.height ?? .greatestFiniteMagnitude
    }

    private final class TopDownView: NSView {
        override var isFlipped: Bool { true }
    }

    /// content 放得進 maxHeight 就原樣回傳，放不下才包進捲動區域
    static func wrap(_ content: NSView, maxHeight: CGFloat) -> NSView {
        let size = content.fittingSize
        guard size.height > maxHeight else { return content }
        let document = TopDownView()
        document.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(content)
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = document
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: document.topAnchor),
            content.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: document.bottomAnchor),
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            // 捲軸一直顯示時會佔寬度，先留出來，內容才不會被切到
            scroll.widthAnchor.constraint(greaterThanOrEqualToConstant:
                size.width + NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)),
        ])
        return scroll
    }
}
