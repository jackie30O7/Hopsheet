// Watcher.swift — 用輔助使用 API 的事件通知，讓側邊欄在對話框出現時立刻反應
// Watcher.swift — Accessibility notifications from the front app, so the sidebar reacts at once
//
// 做法（只監看最前面那個 App 的視窗事件、把一連串通知合併成一次檢查）改寫自 right-folder：
//   https://github.com/stanczykwyatt/right-folder
//   Copyright (c) 2026 stanczykwyatt — MIT License（全文見 THIRD_PARTY_NOTICES.md）
// 參考的原始檔：Sources/RightFolder/DialogWatcher.swift
// 調整：只負責「通知有變化」，判斷是不是對話框仍交給 Hopsheet 原本的 DialogFinder
//       （它也認得系統 openAndSavePanelService 裡的對話框）。

import Cocoa

@MainActor
final class FrontAppWatcher {
    /// 前面的 App 換了、或它的視窗有變化時呼叫（已合併成每 80 毫秒最多一次）
    var onChange: (() -> Void)?

    private var observer: AXObserver?
    private var watchedPID: pid_t?
    private var pending = false
    private var activation: NSObjectProtocol?

    private static let notifications = [
        kAXFocusedWindowChangedNotification, kAXWindowCreatedNotification, kAXSheetCreatedNotification,
        kAXMainWindowChangedNotification, kAXFocusedUIElementChangedNotification,
        kAXWindowMovedNotification, kAXWindowResizedNotification
    ]

    func start() {
        guard activation == nil else { return }
        activation = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.watchFrontApp()
                self?.scheduleChange()
            }
        }
        watchFrontApp()
    }

    /// 定時檢查時順便呼叫：剛拿到輔助使用權限、或前面的 App 換了卻沒收到通知時補掛上
    func ensureWatching() {
        // 權限被關掉後，原本的監看就失效了；先拆掉，重新開啟權限時才會再掛上
        guard AXIsProcessTrusted() else { unwatch(); return }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if observer == nil || front != watchedPID { watchFrontApp() }
    }

    private func scheduleChange() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            MainActor.assumeIsolated {
                self?.pending = false
                self?.onChange?()
            }
        }
    }

    private func watchFrontApp() {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            unwatch()
            return
        }
        let pid = app.processIdentifier
        if pid == watchedPID, observer != nil { return }
        unwatch()
        guard pid != getpid(), AXIsProcessTrusted(), AX.shouldAsk(pid) else { return }

        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            let watcher = Unmanaged<FrontAppWatcher>.fromOpaque(refcon).takeUnretainedValue()
            MainActor.assumeIsolated { watcher.scheduleChange() }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else { return }
        let element = AX.app(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for name in Self.notifications {
            // App 沒有回應：先不監看，等它恢復後由 ensureWatching 補上
            guard AX.note(AXObserverAddNotification(created, element, name as CFString, refcon), from: pid) else { return }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
        watchedPID = pid
    }

    private func unwatch() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        watchedPID = nil
    }
}
