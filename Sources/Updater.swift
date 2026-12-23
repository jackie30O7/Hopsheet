// Updater.swift — 從 GitHub Releases 檢查更新；有新版時可下載、確認簽名後自動替換並重新啟動
// Updater.swift — checks GitHub Releases, downloads the new build, verifies its signature, swaps it in

import Cocoa
import Security

@MainActor
enum Updater {
    nonisolated static let repository = "jackie30O7/Hopsheet"
    private static let lastCheckKey = "updateLastCheck"
    private static var checking = false

    /// 自動檢查更新（預設關閉；開啟後每天最多一次）
    static var autoCheck: Bool {
        get { Store.updateAutoCheck }
        set { Store.updateAutoCheck = newValue }
    }

    static var lastCheck: Date? { UserDefaults.standard.object(forKey: lastCheckKey) as? Date }

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// 啟動時呼叫：超過一天沒檢查就在背景檢查，只有有新版時才出聲
    static func checkInBackgroundIfDue() {
        guard autoCheck else { return }
        if let last = lastCheck, Date().timeIntervalSince(last) < 24 * 3600 { return }
        check(userInitiated: false)
    }

    // MARK: - 檢查

    private struct Release {
        let version: String
        let notes: String
        let page: URL
        let zip: URL?
    }

    static func check(userInitiated: Bool) {
        // 正在下載或安裝時不再檢查：避免同時下載、替換兩次
        guard !checking, progressWindow == nil else {
            if progressWindow != nil { progressWindow?.show() }
            return
        }
        checking = true
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Hopsheet/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        URLSession.shared.dataTask(with: request) { data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let release = data.flatMap(parse)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    checking = false
                    // 沒連上網路不算檢查過，之後會再試
                    if release != nil { UserDefaults.standard.set(Date(), forKey: lastCheckKey) }
                    Store.changed()
                    finish(release: release, status: status, failed: error != nil, userInitiated: userInitiated)
                }
            }
        }.resume()
    }

    nonisolated private static func parse(_ data: Data) -> Release? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let page = (json["html_url"] as? String).flatMap(URL.init(string:)) else { return nil }
        let assets = json["assets"] as? [[String: Any]] ?? []
        let zip = assets.first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
            .flatMap { $0["browser_download_url"] as? String }
            .flatMap(URL.init(string:))
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        return Release(version: version, notes: json["body"] as? String ?? "", page: page, zip: zip)
    }

    /// "4.10.0" 比 "4.9.2" 新
    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    private static func finish(release: Release?, status: Int, failed: Bool, userInitiated: Bool) {
        guard let release else {
            Log.app.notice("Update check failed (HTTP \(status))")
            guard userInitiated else { return }
            alert(L("Couldn't check for updates"),
                  status == 404 ? L("No release has been published on GitHub yet.")
                                : L("Check your internet connection and try again."))
            return
        }
        Log.app.notice("Update check: latest \(release.version, privacy: .public), running \(currentVersion, privacy: .public)")
        guard isNewer(release.version, than: currentVersion) else {
            if userInitiated {
                alert(L("Hopsheet is up to date"), String(format: L("You have the latest version (%@)."), currentVersion))
            }
            return
        }
        offer(release)
    }

    /// Release 的說明是英文在前、中文在後，中間用 --- 隔開（見 release.sh）。
    /// 只取使用者看得懂的那一段，並去掉詢問視窗不會處理的 Markdown 語法
    nonisolated static func readableNotes(_ body: String, chinese: Bool, limit: Int = 800) -> String {
        let sections = body.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n---\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard var text = chinese ? sections.last : sections.first else { return "" }
        text = text.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "(?m)^[-*] ", with: "• ", options: .regularExpression)
            .replacingOccurrences(of: "**", with: "")
        guard text.count > limit else { return text }
        // 太長就在整行的地方截斷，不要切在句子中間
        let head = text.prefix(limit)
        return (head.lastIndex(of: "\n").map { String(head[..<$0]) } ?? String(head)) + "\n…"
    }

    private static func offer(_ release: Release) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = String(format: L("Hopsheet %@ is available"), release.version)
        var info = String(format: L("You have %@."), currentVersion)
        let notes = readableNotes(release.notes, chinese: DocWindow.languageCode.hasPrefix("zh"))
        if !notes.isEmpty { info += "\n\n" + notes }
        alert.informativeText = info
        if release.zip != nil { alert.addButton(withTitle: L("Install and Relaunch")) }
        alert.addButton(withTitle: L("View on GitHub"))
        alert.addButton(withTitle: L("Later"))
        let response = alert.runModal()
        if release.zip != nil {
            if response == .alertFirstButtonReturn { install(release) }
            else if response == .alertSecondButtonReturn { NSWorkspace.shared.open(release.page) }
        } else if response == .alertFirstButtonReturn {
            NSWorkspace.shared.open(release.page)
        }
    }

    // MARK: - 安裝

    private static var progressWindow: UpdateProgressWindow?

    private static func install(_ release: Release) {
        guard let zip = release.zip, progressWindow == nil else { return }
        // 唯讀的位置一定換不掉，不用先下載
        if AppLocation.isReadOnly() {
            return installFailed(release, AppLocation.TemporaryLocation().localizedDescription)
        }
        Log.app.notice("Downloading update \(release.version, privacy: .public)")
        let task = URLSession.shared.downloadTask(with: zip) { file, response, error in
            // 下載的暫存檔在這個 closure 結束後就會被刪掉，先搬走
            var moved: URL?
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            if let file, ok {
                let dest = FileManager.default.temporaryDirectory.appendingPathComponent("Hopsheet-update-\(UUID().uuidString).zip")
                if (try? FileManager.default.moveItem(at: file, to: dest)) != nil { moved = dest }
            }
            let cancelled = (error as? URLError)?.code == .cancelled
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if cancelled {
                        progressWindow?.close(); progressWindow = nil
                        return
                    }
                    guard let moved, error == nil else {
                        progressWindow?.close(); progressWindow = nil
                        return installFailed(release, L("Check your internet connection and try again."))
                    }
                    progressWindow?.showInstalling()
                    // 讓「正在安裝…」先畫出來，再做比較花時間的解壓縮
                    whenNoPromptIsOpen {
                        unpackAndSwap(moved, release)
                        progressWindow?.close(); progressWindow = nil
                    }
                }
            }
        }
        progressWindow = UpdateProgressWindow(version: release.version, progress: task.progress) { task.cancel() }
        progressWindow?.show()
        task.resume()
    }

    /// 有詢問視窗開著時（例如正在編輯別名），macOS 不讓 App 結束，換了新版也不會重新啟動。等它關掉再裝
    private static func whenNoPromptIsOpen(_ install: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            MainActor.assumeIsolated {
                if NSApp.modalWindow == nil, !NSApp.windows.contains(where: { $0.attachedSheet != nil }) {
                    install()
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { MainActor.assumeIsolated { whenNoPromptIsOpen(install) } }
                }
            }
        }
    }

    private static func unpackAndSwap(_ zip: URL, _ release: Release) {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("Hopsheet-update-\(UUID().uuidString)")
        // 不管成功還是失敗，下載和解壓縮的暫存檔都清掉
        defer { try? fm.removeItem(at: zip); try? fm.removeItem(at: work) }
        do {
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
            let ditto = Process()
            ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            ditto.arguments = ["-x", "-k", zip.path, work.path]
            try ditto.run()
            ditto.waitUntilExit()
            guard ditto.terminationStatus == 0,
                  let newApp = try fm.contentsOfDirectory(at: work, includingPropertiesForKeys: nil)
                    .first(where: { $0.pathExtension == "app" }) else {
                return installFailed(release, L("The downloaded file isn't a Hopsheet app."))
            }
            // 內容的版本要和 Release 寫的一樣，免得放錯檔案時裝到舊版
            let newVersion = Bundle(url: newApp)?.infoDictionary?["CFBundleShortVersionString"] as? String
            guard let newVersion, newVersion == release.version, isNewer(newVersion, than: currentVersion) else {
                Log.app.error("Update rejected: its version does not match the release")
                return installFailed(release, L("The downloaded file isn't a Hopsheet app."))
            }
            guard Bundle(url: newApp)?.bundleIdentifier == Bundle.main.bundleIdentifier,
                  signedLikeThisApp(newApp) else {
                Log.app.error("Update rejected: signature does not match this app")
                return installFailed(release, L("The downloaded app isn't signed the same way as this copy, so it wasn't installed. You can download it from GitHub instead."))
            }
            // 先把舊的移到旁邊、新的放到原位；新的放不進去就把舊的搬回來，最後才把舊的丟到垃圾桶
            let current = Bundle.main.bundleURL
            let folder = current.deletingLastPathComponent()
            let staged = folder.appendingPathComponent(".Hopsheet-update.app")
            let backup = folder.appendingPathComponent(".Hopsheet-previous.app")
            try? fm.removeItem(at: staged)
            try? fm.removeItem(at: backup)
            try fm.moveItem(at: newApp, to: staged)
            do {
                try fm.moveItem(at: current, to: backup)
            } catch {
                try? fm.removeItem(at: staged)
                throw error
            }
            do {
                try fm.moveItem(at: staged, to: current)
            } catch {
                try? fm.moveItem(at: backup, to: current)
                try? fm.removeItem(at: staged)
                throw error
            }
            if (try? fm.trashItem(at: backup, resultingItemURL: nil)) == nil { try? fm.removeItem(at: backup) }
            try? fm.removeItem(at: zip)
            try? fm.removeItem(at: work)   // 重新啟動後就不會回到這裡了，先清掉
            Log.app.notice("Installed update \(release.version, privacy: .public); relaunching")
            Relauncher.relaunch()
        } catch {
            installFailed(release, error.localizedDescription)
        }
    }

    /// 新下載的 App 必須通過目前這份 App 的「指定需求」：同一個識別碼、同一張簽名憑證
    private static func signedLikeThisApp(_ url: URL) -> Bool {
        var me: SecCode?
        var myStatic: SecStaticCode?
        var requirement: SecRequirement?
        var other: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
              SecCodeCopyStaticCode(me, [], &myStatic) == errSecSuccess, let myStatic,
              SecCodeCopyDesignatedRequirement(myStatic, [], &requirement) == errSecSuccess, let requirement,
              SecStaticCodeCreateWithPath(url as CFURL, [], &other) == errSecSuccess, let other else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(other, flags, requirement) == errSecSuccess
    }

    private static func installFailed(_ release: Release, _ reason: String) {
        progressWindow?.close(); progressWindow = nil   // 不要一邊說失敗、一邊還顯示「正在安裝…」
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L("Couldn't install the update")
        alert.informativeText = reason
        alert.addButton(withTitle: L("View on GitHub"))
        alert.addButton(withTitle: L("Cancel"))
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(release.page) }
    }

    private static func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
    }
}

/// 下載更新時的小視窗：進度條、已下載多少、取消按鈕
@MainActor
final class UpdateProgressWindow: NSObject {
    private let panel: NSPanel
    private let bar = NSProgressIndicator()
    private let status = NSTextField(labelWithString: "")
    private let cancelButton: NSButton
    private let onCancel: () -> Void
    private var observation: NSKeyValueObservation?

    init(version: String, progress: Progress, onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 130),
                        styleMask: [.titled], backing: .buffered, defer: false)
        cancelButton = NSButton(title: L("Cancel"), target: nil, action: nil)
        super.init()
        panel.title = "Hopsheet"
        panel.isReleasedWhenClosed = false
        panel.level = .floating

        let title = NSTextField(labelWithString: String(format: L("Downloading Hopsheet %@…"), version))
        title.font = .boldSystemFont(ofSize: 13)
        bar.isIndeterminate = true
        bar.minValue = 0
        bar.maxValue = 1
        bar.startAnimation(nil)
        status.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        cancelButton.target = self
        cancelButton.action = #selector(cancel)
        cancelButton.bezelStyle = .rounded

        let stack = NSStackView(views: [title, bar, status, cancelButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 16, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.widthAnchor.constraint(equalToConstant: 340).isActive = true
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        panel.contentView = content

        observation = progress.observe(\.fractionCompleted, options: [.new]) { [weak self] progress, _ in
            let fraction = progress.fractionCompleted
            let done = progress.completedUnitCount
            let total = progress.totalUnitCount
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.update(fraction: fraction, done: done, total: total) }
            }
        }
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        panel.center()
        panel.makeKeyAndOrderFront(nil)
    }

    func showInstalling() {
        observation = nil
        bar.isIndeterminate = true
        bar.startAnimation(nil)
        status.stringValue = L("Installing…")
        cancelButton.isEnabled = false
    }

    func close() {
        observation = nil
        panel.close()
    }

    private func update(fraction: Double, done: Int64, total: Int64) {
        guard total > 0 else { return }
        if bar.isIndeterminate {
            bar.stopAnimation(nil)
            bar.isIndeterminate = false
        }
        bar.doubleValue = fraction
        let format = ByteCountFormatter()
        format.countStyle = .file
        status.stringValue = format.string(fromByteCount: done) + " / " + format.string(fromByteCount: total)
    }

    @objc private func cancel() {
        cancelButton.isEnabled = false
        onCancel()
    }
}
