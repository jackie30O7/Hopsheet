// FinderScript.swift — 在專用的背景佇列執行 AppleScript，避免 Finder 反應慢時卡住畫面
// FinderScript.swift — runs AppleScript on one background queue so a slow Finder can't freeze the UI

import Foundation
import os

enum FinderScript {
    struct Output: Sendable {
        let text: String?
        /// 0 = 成功
        let errorNumber: Int
        let errorMessage: String?
    }

    /// 所有 AppleScript 都排在同一個佇列，一次只跑一個（NSAppleScript 不適合同時從多個執行緒使用）
    private static let queue = DispatchQueue(label: "app.hopsheet.applescript", qos: .userInitiated)
    private static let log = Logger(subsystem: "app.hopsheet", category: "applescript")

    /// 等結果回來，但最多等 wait 秒：Finder 很忙（例如正在拷貝到網路磁碟）時不讓畫面卡住。
    /// 等不到就回傳 nil；之後結果回來時，在主執行緒呼叫 late（如果有給）
    static func run(_ source: String, waitAtMost wait: TimeInterval,
                    late: (@MainActor @Sendable (Output) -> Void)? = nil) -> Output? {
        let box = ResultBox()
        queue.async {
            let output = execute(source)
            if box.finish(output) == false, let late {
                DispatchQueue.main.async { MainActor.assumeIsolated { late(output) } }
            }
        }
        if box.semaphore.wait(timeout: .now() + wait) == .success { return box.output }
        if box.giveUp() { return box.output }   // 剛好在放棄的同時完成
        log.notice("Finder did not answer within \(wait, format: .fixed(precision: 1)) s")
        return nil
    }

    /// 背景執行緒和等待的一方之間交換結果（用鎖保護）
    private final class ResultBox: @unchecked Sendable {
        let semaphore = DispatchSemaphore(value: 0)
        private let lock = NSLock()
        private var waiting = true
        private(set) var output: Output?
        /// 背景執行緒完成時呼叫。回傳 true 表示等待的一方還在等
        func finish(_ value: Output) -> Bool {
            lock.lock(); defer { lock.unlock() }
            output = value
            if waiting { semaphore.signal(); return true }
            return false
        }
        /// 等待的一方放棄時呼叫。回傳 true 表示結果其實已經到了
        func giveUp() -> Bool {
            lock.lock(); defer { lock.unlock() }
            waiting = false
            return output != nil
        }
    }

    /// 在背景執行，完成後在主執行緒呼叫 done
    static func runAsync(_ source: String, _ done: @escaping @MainActor (Output) -> Void) {
        queue.async {
            let output = execute(source)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { done(output) }
            }
        }
    }

    private static func execute(_ source: String) -> Output {
        let start = ProcessInfo.processInfo.systemUptime
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        let seconds = ProcessInfo.processInfo.systemUptime - start
        if seconds > 0.1 {
            log.notice("AppleScript took \(seconds, format: .fixed(precision: 3)) s")
        }
        if let error {
            return Output(text: nil,
                          errorNumber: error[NSAppleScript.errorNumber] as? Int ?? -1,
                          errorMessage: error[NSAppleScript.errorMessage] as? String)
        }
        return Output(text: result?.stringValue, errorNumber: 0, errorMessage: nil)
    }
}
