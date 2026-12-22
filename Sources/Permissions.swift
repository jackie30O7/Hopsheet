// Permissions.swift — 檢查 Hopsheet 需要的兩個權限，並帶使用者打開
// Permissions.swift — checks the two permissions Hopsheet needs and helps grant them

import Cocoa
import ApplicationServices
import ServiceManagement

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

/// 設定精靈：第一次打開時置中顯示，由上到下依重要性列出所有權限和設定，
/// 每一項有狀態和一個按鈕；每秒更新
@MainActor
final class PermissionsWindowController: NSObject, NSWindowDelegate {
    /// 一項設定：標題、必要／選用、說明、目前狀態、按鈕
    private struct Step {
        let title: String
        let required: Bool
        let detail: String
        /// (完成了嗎, 狀態文字, 按鈕文字；nil = 不需要按鈕)
        let state: @MainActor () -> (Bool, String, String?)
        let action: @MainActor (PermissionsWindowController) -> Void
    }

    private var window: NSWindow?
    private var closed = false
    private var timer: Timer?
    private var steps: [Step] = []
    private var statusFields: [NSTextField] = []
    private var buttons: [NSButton] = []
    private var actions: [ButtonAction] = []

    func show() {
        // 重開時重建：關掉的期間可能換過語言
        if window == nil || closed {
            closed = false
            statusFields = []; buttons = []; actions = []
            build()
        }
        refresh()
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        closed = true
        timer?.invalidate()
        timer = nil
    }

    // 依靠度由上到下：輔助使用 → 自動化（Finder）→ Finder 工具列按鈕（要用到自動化）→ 登入時啟動
    private func makeSteps() -> [Step] {
        [
            Step(title: L("Accessibility"), required: true,
                 detail: L("Lets Hopsheet see Open/Save dialogs and fill in the folder path. Hopsheet can't work without it."),
                 state: {
                     Permissions.accessibility ? (true, L("Allowed"), nil) : (false, L("Not allowed yet"), L("Open Settings…"))
                 },
                 action: { _ in
                     // 第一次會跳出系統提示；之後只能到系統設定裡開
                     let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                     if !AXIsProcessTrustedWithOptions(options) { Permissions.openAccessibilitySettings() }
                 }),
            Step(title: L("Automation → Finder"), required: true,
                 detail: L("Lets Hopsheet read which folders your Finder windows show. Needed for the Finder windows in the sidebar, clicking a Finder window to jump, and the Finder toolbar button."),
                 state: {
                     switch Permissions.automation(askIfNeeded: false) {
                     case .granted: return (true, L("Allowed"), nil)
                     case .denied: return (false, L("Not allowed"), L("Open Settings…"))
                     case .notAsked: return (false, L("Not allowed yet"), L("Allow…"))
                     case .finderNotRunning: return (false, L("Finder isn't running"), L("Open Finder"))
                     }
                 },
                 action: { controller in
                     switch Permissions.automation(askIfNeeded: false) {
                     case .notAsked:
                         // 會跳出系統詢問視窗並等使用者回答，所以放到背景
                         DispatchQueue.global(qos: .userInitiated).async {
                             _ = Permissions.automation(askIfNeeded: true)
                             DispatchQueue.main.async { MainActor.assumeIsolated { controller.refresh() } }
                         }
                     case .finderNotRunning:
                         NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory()))
                     default:
                         Permissions.openAutomationSettings()
                     }
                 }),
            Step(title: L("Finder Toolbar Button"), required: false,
                 detail: L("Adds a Hopsheet button to Finder's toolbar: add the current folder to Favorites, copy its path, or go to a recent or favorite folder. Finder restarts once to show it; your Finder windows reopen. Wait until any Finder copy has finished."),
                 state: {
                     FinderToolbar.isInFinderToolbar ? (true, L("Added"), nil) : (false, L("Not added"), L("Add to Finder Toolbar…"))
                 },
                 action: { controller in controller.confirmFinderRestart() }),
            Step(title: L("Open at Login"), required: false,
                 detail: L("Starts Hopsheet in the menu bar when you log in, so it's always ready."),
                 state: {
                     switch SMAppService.mainApp.status {
                     case .enabled: return (true, L("On"), nil)
                     case .requiresApproval: return (false, L("Needs your approval in System Settings"), L("Open Settings…"))
                     default: return (false, L("Off"), L("Turn On"))
                     }
                 },
                 action: { controller in
                     if SMAppService.mainApp.status == .requiresApproval {
                         SMAppService.openSystemSettingsLoginItems()
                     } else {
                         do {
                             try LoginItem.set(true)
                         } catch {
                             NSAlert(error: error).runModal()
                         }
                         Store.changed()
                         controller.refresh()
                     }
                 }),
        ]
    }

    private func confirmFinderRestart() {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = L("Restart Finder to add the button?")
        alert.informativeText = L("Finder reads its toolbar only when it starts, so it will quit and open again. Your Finder windows will reopen.")
        alert.addButton(withTitle: L("Restart Finder"))
        alert.addButton(withTitle: L("Cancel"))
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            if !FinderToolbar.addToFinderToolbar() { NSSound.beep() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.refresh() }
        }
    }

    private func build() {
        steps = makeSteps()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 400),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = L("Set Up Hopsheet")
        window.isReleasedWhenClosed = false
        window.delegate = self

        let title = NSTextField(labelWithString: L("Set Up Hopsheet"))
        title.font = .boldSystemFont(ofSize: 17)
        let intro = NSTextField(wrappingLabelWithString: L("Work from top to bottom. The first two are required; the others are optional and can wait."))
        intro.textColor = .secondaryLabelColor
        intro.preferredMaxLayoutWidth = 560

        var views: [NSView] = [title, intro]
        for (index, step) in steps.enumerated() {
            views.append(row(step, number: index + 1))
        }

        let done = NSButton(title: L("Done"), target: window, action: #selector(NSWindow.performClose(_:)))
        done.bezelStyle = .rounded
        done.keyEquivalent = "\r"
        let note = NSTextField(wrappingLabelWithString: L("You can open this again from the menu bar icon → Permissions…"))
        note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        note.textColor = .secondaryLabelColor
        views += [note, done]

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 22, left: 28, bottom: 22, right: 28)
        stack.setCustomSpacing(8, after: title)
        stack.setCustomSpacing(8, after: note)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 620),
        ])
        let limit = ScreenFit.availableHeight(for: self.window) - 32   // 32：標題列
        let view = ScreenFit.wrap(content, maxHeight: limit)
        window.contentView = view
        if view !== content { window.setContentSize(NSSize(width: view.fittingSize.width, height: limit)) }
        self.window = window
    }

    private func row(_ step: Step, number: Int) -> NSView {
        let name = NSTextField(labelWithString: "\(number). " + step.title)
        name.font = .boldSystemFont(ofSize: 13)
        let tag = NSTextField(labelWithString: step.required ? L("Required") : L("Optional"))
        tag.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        tag.textColor = step.required ? .systemRed : .secondaryLabelColor
        let heading = NSStackView(views: [name, tag])
        heading.orientation = .horizontal
        heading.spacing = 8

        let detail = NSTextField(wrappingLabelWithString: step.detail)
        detail.textColor = .secondaryLabelColor
        detail.preferredMaxLayoutWidth = 400
        let status = NSTextField(labelWithString: "")
        statusFields.append(status)

        let text = NSStackView(views: [heading, detail, status])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 3
        text.widthAnchor.constraint(equalToConstant: 410).isActive = true

        let button = NSButton()
        button.bezelStyle = .rounded
        let index = buttons.count
        let target = ButtonAction { [weak self] in
            guard let self else { return }
            self.steps[index].action(self)
        }
        actions.append(target)
        button.target = target
        button.action = #selector(ButtonAction.run)
        button.setContentHuggingPriority(.required, for: .horizontal)
        buttons.append(button)

        let line = NSStackView(views: [text, button])
        line.orientation = .horizontal
        line.alignment = .centerY
        line.spacing = 16
        return line
    }

    private func refresh() {
        for (index, step) in steps.enumerated() {
            let (ok, text, buttonTitle) = step.state()
            statusFields[index].stringValue = (ok ? "✅ " : (step.required ? "⚠️ " : "○ ")) + text
            statusFields[index].textColor = ok ? .systemGreen : (step.required ? .systemOrange : .secondaryLabelColor)
            buttons[index].title = buttonTitle ?? ""
            buttons[index].isHidden = buttonTitle == nil
        }
    }
}

/// 按鈕的動作（NSButton 的 target 是弱參照，所以由視窗控制器保留）
@MainActor
private final class ButtonAction: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func run() { handler() }
}
