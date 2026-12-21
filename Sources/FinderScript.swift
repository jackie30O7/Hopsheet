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
    private static let queue = DispatchQueue(label: "local.folderjump.applescript", qos: .userInitiated)
    private static let log = Logger(subsystem: "local.folderjump", category: "applescript")

    /// 等結果回來（用在打開選單這類本來就要等的地方）
    static func runSync(_ source: String) -> Output {
        queue.sync { execute(source) }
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
