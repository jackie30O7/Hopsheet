// WindowParking.swift — 跳出選單或詢問視窗時，先把開著的設定等視窗收起來，之後放回原位
// WindowParking.swift — hides open Hopsheet windows while a menu or prompt is up, then puts them back

import Cocoa

/// 要跳出選單或詢問視窗，得先讓 Hopsheet 變成作用中，這會把開著的設定視窗一起帶到前面，
/// 蓋住使用者正在用的東西
@MainActor
enum WindowParking {
    static func park() -> [NSWindow] {
        let windows = NSApp.windows.filter { $0.isVisible && !($0 is NSPanel) }
        windows.forEach { $0.orderOut(nil) }
        return windows
    }

    /// 放回 app 最前面那個視窗的後面
    static func putBack(_ windows: [NSWindow], behind app: NSRunningApplication?) {
        guard !windows.isEmpty else { return }
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let front = list.first {
            ($0[kCGWindowOwnerPID as String] as? pid_t) == app?.processIdentifier
                && ($0[kCGWindowLayer as String] as? Int) == 0
        }?[kCGWindowNumber as String] as? Int
        for window in windows.reversed() {
            if let front {
                window.order(.below, relativeTo: front)
            } else {
                window.orderBack(nil)
            }
        }
    }
}
