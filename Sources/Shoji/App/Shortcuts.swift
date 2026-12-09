import SwiftUI

/// One app shortcut. The menu bar and the shortcuts sheet both read these, so they never disagree.
struct Shortcut: Identifiable {
    let title: String
    let key: KeyEquivalent
    var modifiers: EventModifiers = .command
    /// Shown in place of the key where that reads better ("1–9", "+").
    var keyLabel: String?
    /// Extra words for the shortcuts sheet only.
    var hint: String?

    var id: String { title }

    /// Key caps in macOS order: ⌃ ⌥ ⇧ ⌘, then the key.
    var caps: [String] {
        let symbols: [(EventModifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let key = keyLabel ?? (key == .return ? "↩" : key == .tab ? "⇥" : String(key.character).uppercased())
        return symbols.filter { modifiers.contains($0.0) }.map(\.1) + [key]
    }
}

extension Shortcut {
    static let newThread = Shortcut(title: "New Thread", key: "n")
    static let closeThread = Shortcut(title: "Close Thread", key: "w", hint: "twice to close its pane too")
    static let reopenClosed = Shortcut(title: "Reopen Closed Pane or Thread", key: "t", modifiers: [.command, .shift], hint: "the latest first")
    static let jumpToThread = Shortcut(title: "Jump to Thread", key: "1", keyLabel: "1–9", hint: "hold ⌘ to see")
    static let jumpToMoonThread = Shortcut(title: "Jump to Moon Thread", key: "1", modifiers: [.command, .option], keyLabel: "1–9", hint: "hold ⌘ to see")
    static let nextNeedingYou = Shortcut(title: "Next Thread That Needs You", key: "j")
    static let openInVSCode = Shortcut(title: "Open in VS Code", key: "e", modifiers: [.command, .option, .shift])
    static let openInZed = Shortcut(title: "Open in Zed", key: "e", modifiers: [.command, .shift])
    static let quickTerminal = Shortcut(title: "Quick Terminal", key: "k", hint: "in this thread's folder")
    static let scratchpad = Shortcut(title: "Scratchpad", key: "k", modifiers: [.command, .shift], hint: "kept as you type")
    static let showInYourPane = Shortcut(title: "Show a Card in Your Pane", key: " ", modifiers: .option, keyLabel: "Click")
    static let recentThread = Shortcut(title: "Previous Thread", key: .tab, modifiers: .control, hint: "hold ⌃ for more")
    static let recentThreadReversed = Shortcut(title: "Recent Threads, Oldest First", key: .tab, modifiers: [.control, .shift])
    static let nextPane = Shortcut(title: "Next Pane", key: "]")
    static let previousPane = Shortcut(title: "Previous Pane", key: "[")
    static let splitRight = Shortcut(title: "Split Pane Right", key: "d")
    static let splitDown = Shortcut(title: "Split Pane Down", key: "d", modifiers: [.command, .shift])
    static let toggleMaximize = Shortcut(title: "Maximize or Restore Pane", key: .return, modifiers: [.command, .shift])
    static let singlePane = Shortcut(title: "Single Pane", key: "1", modifiers: [.command, .control])
    static let twoColumns = Shortcut(title: "Two Columns", key: "2", modifiers: [.command, .control])
    static let threePanes = Shortcut(title: "Three Panes", key: "3", modifiers: [.command, .control])
    static let grid = Shortcut(title: "Grid of Four", key: "4", modifiers: [.command, .control])
    // ⌘= so no Shift is needed; shown as + like every zoom menu.
    static let zoomIn = Shortcut(title: "Bigger Text", key: "=", keyLabel: "+")
    static let zoomOut = Shortcut(title: "Smaller Text", key: "-", keyLabel: "−")
    static let actualSize = Shortcut(title: "Actual Text Size", key: "0")
    static let paneZoomIn = Shortcut(title: "Bigger Text in Pane", key: "=", modifiers: [.command, .option], keyLabel: "+")
    static let paneZoomOut = Shortcut(title: "Smaller Text in Pane", key: "-", modifiers: [.command, .option], keyLabel: "−")
    static let paneActualSize = Shortcut(title: "Pane Text Like Others", key: "0", modifiers: [.command, .option])
    static let showShortcuts = Shortcut(title: "Keyboard Shortcuts", key: "/")
    static let dogbarSettings = Shortcut(title: "Dogbar Settings…", key: ",")
    static let hub = Shortcut(title: "Hub", key: "h", modifiers: [.command, .shift], hint: "Esc goes back")

    // Handled inside the terminal; listed for reference only.
    static let newline = Shortcut(title: "New Line in an Agent Prompt", key: .return, modifiers: .shift)
    static let copy = Shortcut(title: "Copy Selection", key: "c")
    static let paste = Shortcut(title: "Paste", key: "v")
    static let openLink = Shortcut(title: "Open Link or Path", key: " ", keyLabel: "Click")
}

struct ShortcutSection: Identifiable {
    let title: String
    let symbol: String
    let shortcuts: [Shortcut]

    var id: String { title }

    static let columns: [[ShortcutSection]] = [
        [
            ShortcutSection(title: "Threads", symbol: "rectangle.stack", shortcuts: [.newThread, .jumpToThread, .jumpToMoonThread, .showInYourPane, .recentThread, .recentThreadReversed, .nextNeedingYou, .quickTerminal, .scratchpad, .openInVSCode, .openInZed, .closeThread, .reopenClosed]),
            ShortcutSection(title: "Panes", symbol: "rectangle.split.2x1", shortcuts: [.nextPane, .previousPane, .splitRight, .splitDown, .toggleMaximize]),
        ],
        [
            ShortcutSection(title: "Arrange", symbol: "square.grid.2x2", shortcuts: [.singlePane, .twoColumns, .threePanes, .grid]),
            ShortcutSection(title: "View", symbol: "textformat.size", shortcuts: [.hub, .zoomIn, .zoomOut, .actualSize, .paneZoomIn, .paneZoomOut, .paneActualSize, .showShortcuts, .dogbarSettings]),
            ShortcutSection(title: "In a terminal", symbol: "terminal", shortcuts: [.newline, .copy, .paste, .openLink]),
        ],
    ]
}

extension FocusedValues {
    @Entry var showsShortcuts: Binding<Bool>?
}

struct ShojiCommands: Commands {
    let store: ThreadStore
    let sessions: TerminalSessions
    let scratchpad: Scratchpad
    let notifier: Notifier?
    @AppStorage(TextZoom.storageKey) private var textZoom = 1.0
    @AppStorage(InterfaceSize.storageKey) private var interfaceSize = 1.0
    @AppStorage(TerminalSessions.readsMarkdownKey) private var readsMarkdown = false
    @FocusedBinding(\.showsShortcuts) private var showsShortcuts

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Shoji") { showAbout() }
        }

        CommandGroup(replacing: .appSettings) {
            button(.dogbarSettings) { DogbarHelper.openSettings() }
        }

        CommandGroup(replacing: .newItem) {
            button(.newThread) { store.newThread() }
            button(.quickTerminal) { sessions.togglePopup() }
            button(.scratchpad) { scratchpad.toggle() }
        }

        // Off in the Hub, where the focused pane is out of sight. On an empty pane it closes the pane, the last one excepted;
        // with the quick terminal's or the scratchpad's window at the keyboard, it closes that.
        CommandGroup(replacing: .saveItem) {
            let inPopup = sessions.popup?.isKey == true || scratchpad.isKey
            let emptyPane = store.focusedThreadId == nil ? store.focusedPaneId.flatMap { store.layout.panes.contains($0) ? $0 : nil } : nil
            Button(emptyPane == nil || inPopup ? Shortcut.closeThread.title : "Close Pane") {
                if scratchpad.isKey {
                    scratchpad.close()
                } else if inPopup {
                    sessions.closePopup()
                } else if let emptyPane {
                    store.closePane(emptyPane)
                } else {
                    store.focusedThreadId.map(store.requestClose)
                }
            }
            .keyboardShortcut(Shortcut.closeThread.key, modifiers: Shortcut.closeThread.modifiers)
            .disabled((store.focusedPaneId == nil || store.showsHub || (emptyPane != nil && store.layout.panes.count < 2)) && !inPopup)
            button(.reopenClosed) { store.reopenClosed() }
                .disabled(!store.canReopenClosed)
        }

        CommandMenu("Threads") {
            // A section, not ⌥-alternates: the two lists rarely match in length.
            let unmarked = store.numbered(.command)
            ForEach(Array(unmarked.enumerated()), id: \.element.id) { index, thread in
                Button(store.name(of: thread)) { store.openThread(at: index) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
            let moon = store.numbered(.optionCommand)
            if !moon.isEmpty {
                if !unmarked.isEmpty { Divider() }
                ForEach(Array(moon.enumerated()), id: \.element.id) { index, thread in
                    Button(store.name(of: thread), systemImage: CardMark.moon.symbol) { store.openThread(at: index, keys: .optionCommand) }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.command, .option])
                }
            }
            Divider()
            button(.nextNeedingYou) { if !store.openNextNeedingYou() { NSSound.beep() } }
            // From the keyboard, RecentSwitchKeys takes these first so ⌃ can be held; a click switches at once.
            // RecentSwitchKeys lets ⌃Tab through while a sheet or alert is up, so never switch behind one.
            button(.recentThread) {
                guard NSApp.keyWindow?.sheetParent == nil else { return }
                store.stepRecent(by: 1)
                store.finishRecentSwitch()
            }
            button(.recentThreadReversed) {
                guard NSApp.keyWindow?.sheetParent == nil else { return }
                store.stepRecent(by: -1)
                store.finishRecentSwitch()
            }
            if !Editor.installed.isEmpty {
                Divider()
                ForEach(Editor.installed) { editor in
                    button(editor == .zed ? .openInZed : .openInVSCode) { store.focusedThreadId.flatMap(store.thread).map { editor.open($0.folder) } }
                        .disabled(store.focusedThreadId == nil)
                }
            }
            Divider()
            ForEach([("Copy Claude Code Hooks for Containers", ContainerHooks.claudeSettings), ("Copy Codex Hooks for Containers", ContainerHooks.codexConfig)], id: \.0) { title, text in
                Button(title) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
            }
            Toggle("Show Hachi When an Agent Finishes", isOn: Bindable(store).hachiOnFinish)
            if let notifier {
                if notifier.isDenied {
                    Button("Allow Notifications in System Settings…") {
                        let id = Bundle.main.bundleIdentifier ?? ""
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")!)
                    }
                } else {
                    Toggle("Notify Me When Shoji Is Away", isOn: Binding { notifier.isOn } set: { notifier.setOn($0) })
                }
            }
        }

        CommandMenu("Panes") {
            button(.nextPane) { store.focusPane(offset: 1) }
            button(.previousPane) { store.focusPane(offset: -1) }
            Divider()
            Group {
                button(.splitRight) { if !store.split(side: .right) { NSSound.beep() } }
                    .disabled(store.isCompact)
                button(.splitDown) { if !store.split(side: .down) { NSSound.beep() } }
                Button("Close Pane") { store.focusedPaneId.map(store.closePane) }
                    .disabled(store.layout.panes.count < 2)
                button(.toggleMaximize) { store.focusedPaneId.map(store.toggleMaximize) }
            }
            .disabled(store.focusedPaneId == nil)
            Divider()
            button(.singlePane) { store.arrange(.single) }
            Group {
                button(.twoColumns) { store.arrange(.twoColumns) }
                button(.threePanes) { store.arrange(.threePanes) }
                button(.grid) { store.arrange(.grid) }
            }
            .disabled(store.isCompact)
        }

        CommandGroup(before: .toolbar) {
            Toggle(Shortcut.hub.title, isOn: Bindable(store).showsHub)
                .keyboardShortcut(Shortcut.hub.key, modifiers: Shortcut.hub.modifiers)
                .disabled(store.isCompact || store.threads.isEmpty)
            Divider()
            Section("Interface Size") {
                Picker("Interface Size", selection: $interfaceSize) {
                    ForEach(InterfaceSize.allCases) { Text($0.name).tag($0.rawValue) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Divider()
            button(.zoomIn) { textZoom = TextZoom.step(textZoom, by: 1) }
            button(.zoomOut) { textZoom = TextZoom.step(textZoom, by: -1) }
            button(.actualSize) { textZoom = 1 }
            Group {
                button(.paneZoomIn) { store.focusedThreadId.map { store.stepTextSize(of: $0, by: 1, global: textZoom) } }
                button(.paneZoomOut) { store.focusedThreadId.map { store.stepTextSize(of: $0, by: -1, global: textZoom) } }
                button(.paneActualSize) { store.focusedThreadId.map { store.stepTextSize(of: $0, by: nil, global: textZoom) } }
            }
            .disabled(store.focusedThreadId == nil)
            Divider()
            // ⌘-click a .md path; greyed out until the login shell finds mdv.
            Toggle("Read Markdown with mdv", isOn: $readsMarkdown)
                .disabled(!sessions.markdownReaderFound)
            Divider()
        }

        CommandGroup(replacing: .help) {
            button(.showShortcuts) { showsShortcuts?.toggle() }
                .disabled(showsShortcuts == nil)
        }
    }

    private func showAbout() {
        let notices = Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let credits = NSMutableAttributedString(
            string: "Hachi no Shoji (ハチの障子)\nLicensed under the Apache License 2.0\n\n",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor, .paragraphStyle: centered]
        )
        credits.append(NSAttributedString(string: notices, attributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.secondaryLabelColor]))
        // An empty build number drops the "(1)" after the version; releases never bump it.
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .version: ""])
    }

    private func button(_ shortcut: Shortcut, action: @escaping () -> Void) -> some View {
        Button(shortcut.title, action: action)
            .keyboardShortcut(shortcut.key, modifiers: shortcut.modifiers)
    }
}
