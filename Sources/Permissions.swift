// Permissions.swift — 檢查 FolderJump 需要的兩個權限，並帶使用者打開
// Permissions.swift — checks the two permissions FolderJump needs and helps grant them

import Cocoa
import ApplicationServices

enum Permissions {
    enum State { case granted, denied, notAsked, finderNotRunning }

    static var accessibility: Bool { AXIsProcessTrusted() }

    /// 能不能控制 Finder（「自動化」權限）。askIfNeeded = true 時，第一次會跳出系統詢問視窗（會等使用者回答）
    static func automation(askIfNeeded: Bool) -> State {
        let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
        guard let desc = target.aeDesc else { return .notAsked }
        let status = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, askIfNeeded)
        switch status {
        case noErr: return .granted
        case OSStatus(errAEEventNotPermitted): return .denied
        case OSStatus(procNotFound): return .finderNotRunning
        default: return .notAsked   // errAEEventWouldRequireUserConsent 等
        }
    }

    static var allGranted: Bool {
        accessibility && automation(askIfNeeded: false) == .granted
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    static func openAutomationSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
    }

    private static func open(_ link: String) {
        if let url = URL(string: link) { NSWorkspace.shared.open(url) }
    }
}

/// 權限精靈：每個權限一列，顯示目前狀態和一個按鈕；每秒更新，兩個都好了就顯示「完成」
@MainActor
final class PermissionsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var timer: Timer?
    private let accessibilityStatus = NSTextField(labelWithString: "")
    private let automationStatus = NSTextField(labelWithString: "")
    private let accessibilityButton = NSButton()
    private let automationButton = NSButton()
    private let doneButton = NSButton()
    private var actions: [ButtonAction] = []

    func show() {
        if window == nil { build() }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    private func build() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 300),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = L("FolderJump Permissions")
        window.isReleasedWhenClosed = false
        window.delegate = self

        let title = NSTextField(labelWithString: L("FolderJump needs two permissions"))
        title.font = .boldSystemFont(ofSize: 15)

        let accessibilityRow = row(
            name: L("Accessibility"),
            detail: L("Lets FolderJump see Open/Save dialogs and fill in the folder path."),
            status: accessibilityStatus, button: accessibilityButton) {
                // 第一次會跳出系統提示；之後只能到系統設定裡開
                let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                if !AXIsProcessTrustedWithOptions(options) { Permissions.openAccessibilitySettings() }
            }
        let automationRow = row(
            name: L("Automation → Finder"),
            detail: L("Lets FolderJump read which folders your Finder windows show."),
            status: automationStatus, button: automationButton) { [weak self] in
                switch Permissions.automation(askIfNeeded: false) {
                case .notAsked:
                    // 會跳出系統詢問視窗並等使用者回答，所以放到背景
                    DispatchQueue.global(qos: .userInitiated).async {
                        _ = Permissions.automation(askIfNeeded: true)
                        DispatchQueue.main.async { MainActor.assumeIsolated { self?.refresh() } }
                    }
                case .finderNotRunning:
                    NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory()))
                default:
                    Permissions.openAutomationSettings()
                }
            }

        doneButton.title = L("Done")
        doneButton.bezelStyle = .rounded
        doneButton.keyEquivalent = "\r"
        doneButton.target = window
        doneButton.action = #selector(NSWindow.performClose(_:))

        let note = NSTextField(wrappingLabelWithString: L("You can open this again from the menu bar icon → Permissions…"))
        note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        note.textColor = .secondaryLabelColor

        let stack = NSStackView(views: [title, accessibilityRow, automationRow, note, doneButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
        stack.setCustomSpacing(8, after: note)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 520),
        ])
        window.contentView = content
        window.center()
        self.window = window
    }

    private func row(name: String, detail: String, status: NSTextField, button: NSButton,
                     action: @escaping () -> Void) -> NSView {
        let nameLabel = NSTextField(labelWithString: name)
        nameLabel.font = .boldSystemFont(ofSize: 13)
        let detailLabel = NSTextField(wrappingLabelWithString: detail)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.preferredMaxLayoutWidth = 320
        let text = NSStackView(views: [nameLabel, detailLabel, status])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 3
        button.bezelStyle = .rounded
        let target = ButtonAction(action)
        actions.append(target)
        button.target = target
        button.action = #selector(ButtonAction.run)
        button.setContentHuggingPriority(.required, for: .horizontal)
        let line = NSStackView(views: [text, button])
        line.orientation = .horizontal
        line.alignment = .centerY
        line.spacing = 16
        text.widthAnchor.constraint(equalToConstant: 330).isActive = true
        return line
    }

    private func refresh() {
        let ax = Permissions.accessibility
        set(accessibilityStatus, ok: ax, text: ax ? L("Allowed") : L("Not allowed yet"))
        accessibilityButton.title = L("Open Settings…")
        accessibilityButton.isHidden = ax

        switch Permissions.automation(askIfNeeded: false) {
        case .granted:
            set(automationStatus, ok: true, text: L("Allowed"))
            automationButton.isHidden = true
        case .denied:
            set(automationStatus, ok: false, text: L("Not allowed"))
            automationButton.title = L("Open Settings…")
            automationButton.isHidden = false
        case .notAsked:
            set(automationStatus, ok: false, text: L("Not allowed yet"))
            automationButton.title = L("Allow…")
            automationButton.isHidden = false
        case .finderNotRunning:
            set(automationStatus, ok: false, text: L("Finder isn't running"))
            automationButton.title = L("Open Finder")
            automationButton.isHidden = false
        }
    }

    private func set(_ field: NSTextField, ok: Bool, text: String) {
        field.stringValue = (ok ? "✅ " : "⚠️ ") + text
        field.textColor = ok ? .systemGreen : .systemOrange
    }
}

/// 按鈕的動作（NSButton 的 target 是弱參照，所以由視窗控制器保留）
@MainActor
private final class ButtonAction: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func run() { handler() }
}
