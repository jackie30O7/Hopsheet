// Log.swift — 系統記錄
// Log.swift — unified logging

import os

/// 系統記錄（可用「主控台」App 或 /usr/bin/log show --predicate 'subsystem == "local.folderjump"' 查看）
enum Log {
    static let finderClick = Logger(subsystem: "local.folderjump", category: "finderClick")
    static let jump = Logger(subsystem: "local.folderjump", category: "jump")
}
