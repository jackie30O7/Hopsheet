// FolderJump Toolbar — 放在 Finder 工具列上的小按鈕。
// 被點一下時只做一件事：請 FolderJump 在滑鼠旁跳出 Finder 選單，然後馬上結束。
// FolderJump Toolbar — a tiny app for the Finder toolbar. When clicked it asks FolderJump
// to show its Finder menu next to the pointer, then quits.

import Cocoa

if let url = URL(string: "folderjump://finder-toolbar") {
    NSWorkspace.shared.open(url)
}
exit(0)
