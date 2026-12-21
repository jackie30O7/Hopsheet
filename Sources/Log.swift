// Log.swift — 系統記錄
// Log.swift — unified logging

import os

/// 系統記錄（可用「主控台」App 或 /usr/bin/log show --predicate 'subsystem == "local.folderjump"' 查看）
enum Log {
    static let finderClick = Logger(subsystem: "local.folderjump", category: "finderClick")
    static let jump = Logger(subsystem: "local.folderjump", category: "jump")
    static let app = Logger(subsystem: "local.folderjump", category: "app")
}

import OSLog

extension Log {
    /// FolderJump 這次執行最近的記錄（給診斷資訊用）。記錄裡不寫資料夾路徑
    static func recentEntries(limit: Int = 30, within seconds: TimeInterval = 30 * 60) -> [String] {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier) else { return [] }
        let start = store.position(date: Date().addingTimeInterval(-seconds))
        let predicate = NSPredicate(format: "subsystem == %@", "local.folderjump")
        guard let entries = try? store.getEntries(at: start, matching: predicate) else { return [] }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let lines = entries.compactMap { $0 as? OSLogEntryLog }.map {
            "\(formatter.string(from: $0.date)) [\($0.category)] \($0.composedMessage)"
        }
        return Array(lines.suffix(limit))
    }
}
