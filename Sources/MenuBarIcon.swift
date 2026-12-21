// MenuBarIcon.swift — 選單列上的 Hopsheet 圖示：一個存檔面板加一個跳進資料夾的箭頭。
// 用程式畫成「範本圖」，深色／淺色選單列都會自動變色。不使用 SF Symbols。
// MenuBarIcon.swift — the menu bar glyph, drawn as a template image (no SF Symbols)

import Cocoa

enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            NSColor.black.set()
            // 存檔面板（上方的圓角框）
            let sheet = NSBezierPath(roundedRect: NSRect(x: 2.5, y: 8.5, width: 15, height: 6.5), xRadius: 1.8, yRadius: 1.8)
            sheet.lineWidth = 1.4
            sheet.stroke()
            // 面板上的按鈕
            NSBezierPath(roundedRect: NSRect(x: 11.5, y: 10, width: 4.2, height: 1.8), xRadius: 0.9, yRadius: 0.9).fill()
            // 資料夾（左下）
            let folder = NSBezierPath()
            folder.move(to: NSPoint(x: 3, y: 1))
            folder.line(to: NSPoint(x: 3, y: 6.2))
            folder.line(to: NSPoint(x: 5.6, y: 6.2))
            folder.line(to: NSPoint(x: 6.6, y: 5.2))
            folder.line(to: NSPoint(x: 10.5, y: 5.2))
            folder.line(to: NSPoint(x: 10.5, y: 1))
            folder.close()
            folder.lineWidth = 1.4
            folder.lineJoinStyle = .round
            folder.stroke()
            // 從按鈕跳進資料夾的箭頭
            let hop = NSBezierPath()
            hop.move(to: NSPoint(x: 14.6, y: 8.2))
            hop.curve(to: NSPoint(x: 11.6, y: 3.2), controlPoint1: NSPoint(x: 16.2, y: 5.2), controlPoint2: NSPoint(x: 14.2, y: 3.2))
            hop.lineWidth = 1.4
            hop.lineCapStyle = .round
            hop.stroke()
            let head = NSBezierPath()
            head.move(to: NSPoint(x: 10.4, y: 3.2))
            head.line(to: NSPoint(x: 12.6, y: 4.8))
            head.line(to: NSPoint(x: 12.6, y: 1.6))
            head.close()
            head.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Hopsheet"
        return image
    }
}
