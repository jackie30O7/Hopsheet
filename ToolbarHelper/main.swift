// FolderJump Toolbar — 放在 Finder 工具列上的小按鈕。
// 被點一下時只做一件事：請 FolderJump 在滑鼠旁跳出 Finder 選單，然後馬上結束。
// FolderJump Toolbar — a tiny app for the Finder toolbar. When clicked it asks FolderJump
// to show its Finder menu next to the pointer, then quits.

import Cocoa

// 不要把 FolderJump 叫到前面（不然它會當成「再次打開」而顯示設定視窗）；選單由 FolderJump 自己跳出
if let url = URL(string: "folderjump://finder-toolbar") {
    let config = NSWorkspace.OpenConfiguration()
    config.activates = false
    let done = DispatchSemaphore(value: 0)
    NSWorkspace.shared.open(url, configuration: config) { _, _ in done.signal() }
    _ = done.wait(timeout: .now() + 3)
}
exit(0)
