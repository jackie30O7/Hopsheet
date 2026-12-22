// SingleInstance.swift — 同時只留一份 Hopsheet，以及判斷這份是不是放在暫時的位置
// SingleInstance.swift — keeps one copy running, and detects copies that run from a disk image

import Cocoa

/// 「應用程式」裡一份、磁碟映像檔裡又打開一份時，會有兩個側邊欄和兩個選單列圖示，點一次跳兩次。
/// 留下版本較新的；版本一樣就留先打開的
@MainActor
enum SingleInstance {
    struct Copy {
        let version: String
        let launched: Date
        let pid: pid_t
    }

    /// 兩份都會各自判斷，所以結果必須一致，不能兩份都讓或都不讓
    nonisolated static func shouldYield(_ mine: Copy, to other: Copy) -> Bool {
        if Updater.isNewer(other.version, than: mine.version) { return true }
        if Updater.isNewer(mine.version, than: other.version) { return false }
        if other.launched != mine.launched { return other.launched < mine.launched }
        return other.pid < mine.pid
    }

    /// 啟動時呼叫。false：已經有另一份在執行，這一份應該直接結束
    static func claim() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return true }
        let mine = copy(of: .current)
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: id)
        where app.processIdentifier != mine.pid {
            let yields = shouldYield(mine, to: copy(of: app))
            if !yields { app.terminate() }
            // 更新或重新啟動時，舊的那份可能正在結束，等一下就好
            if waitForExit(app.processIdentifier, seconds: 4) { continue }
            Log.app.notice("Another copy of Hopsheet is already running; quitting this one")
            // 請留下的那份打開設定，使用者才看得到它已經在執行
            if let url = app.bundleURL {
                let done = DispatchSemaphore(value: 0)
                NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, _ in done.signal() }
                _ = done.wait(timeout: .now() + 3)
            }
            return false
        }
        return true
    }

    private static func copy(of app: NSRunningApplication) -> Copy {
        let version = app.bundleURL.flatMap { NSDictionary(contentsOf: $0.appendingPathComponent("Contents/Info.plist")) }?["CFBundleShortVersionString"] as? String
        return Copy(version: version ?? "0", launched: app.launchDate ?? .distantPast, pid: app.processIdentifier)
    }

    private static func waitForExit(_ pid: pid_t, seconds: Double) -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + seconds
        while kill(pid, 0) == 0 {
            guard ProcessInfo.processInfo.systemUptime < deadline else { return false }
            usleep(50_000)
        }
        return true
    }
}

/// 直接在磁碟映像檔裡打開，或 macOS 把剛下載的 App 放到唯讀的暫時位置執行時，
/// 不能更新自己；登入時啟動也會記到一個之後就不存在的位置
enum AppLocation {
    struct TemporaryLocation: LocalizedError {
        var errorDescription: String? {
            L("Hopsheet is running from a disk image or a temporary location. Move it to the Applications folder, open it from there, and try again.")
        }
    }

    static func isReadOnly(_ url: URL = Bundle.main.bundleURL) -> Bool {
        (try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true
    }
}
