import AppKit
import SwiftUI

/// A temporary window above Shoji's own (a child window): moved by its header, resizable, never minimized,
/// and left open while the panes beneath take clicks and typing.
final class FloatingPanel: NSPanel {
    /// Every key-down, as `charactersIgnoringModifiers` and whether it was unmodified, before the content sees it; true takes the key.
    var onKey: (_ key: String, _ plain: Bool) -> Bool = { _, _ in false }
    var onKeyChange: (Bool) -> Void = { _ in }

    /// `isBare`: no title bar or background; the content draws its own shape.
    init(content: NSView, frame: CGRect, isBare: Bool = false) {
        super.init(contentRect: frame, styleMask: isBare ? [.borderless] : [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        // Shoji is dark-only; MainView's colour scheme doesn't reach other windows.
        appearance = NSAppearance(named: .darkAqua)
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .utilityWindow
        backgroundColor = isBare ? .clear : NSColor(Palette.terminalBackground)
        if isBare {
            isOpaque = false
            hasShadow = true
        } else {
            minSize = CGSize(width: 360, height: 160)
        }
        contentView = content
    }

    override var canBecomeKey: Bool { true }
    // Shoji's window stays main, so its menus and window buttons stay active.
    override var canBecomeMain: Bool { false }

    // NSPanel closes itself on Esc; Shoji decides in `sendEvent`, else the key belongs to the content.
    override func cancelOperation(_ sender: Any?) {}

    override func sendEvent(_ event: NSEvent) {
        // While an input method composes, its keys (Esc cancels) are its own.
        if event.type == .keyDown, (firstResponder as? NSTextInputClient)?.hasMarkedText() != true,
           let key = event.charactersIgnoringModifiers,
           onKey(key, event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock).isEmpty) {
            // A held arrow keeps moving through a list.
            if event.specialKey != .upArrow, event.specialKey != .downArrow { Self.swallowRepeats(of: event.keyCode) }
            return
        }
        super.sendEvent(event)
    }

    private static var repeatMonitor: Any?

    /// A key that closed something keeps repeating while held; the repeats would reach whatever has the keyboard next
    /// (Esc interrupting Claude Code in a pane, ⌘W closing the thread behind a window), so they're dropped until the key comes up.
    static func swallowRepeats(of keyCode: UInt16) {
        repeatMonitor.map(NSEvent.removeMonitor)
        repeatMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
            guard event.keyCode == keyCode else { return event }
            if event.type == .keyUp {
                MainActor.assumeIsolated {
                    repeatMonitor.map(NSEvent.removeMonitor)
                    repeatMonitor = nil
                }
                return event
            }
            return event.isARepeat ? nil : event
        }
    }

    override func becomeKey() {
        super.becomeKey()
        onKeyChange(true)
    }

    override func resignKey() {
        super.resignKey()
        onKeyChange(false)
    }
}

/// Shows `content` in a `FloatingPanel` over this view's window while the view is in the hierarchy.
/// Every opening starts fresh at `place(parentFrame)`; nothing about the frame is remembered.
struct FloatingPanelHost: NSViewRepresentable {
    let content: AnyView
    let place: (CGRect) -> CGRect
    var onKey: (_ key: String, _ plain: Bool) -> Bool = { _, _ in false }
    var onKeyChange: (Bool) -> Void = { _ in }
    /// A change brings the window back to the keyboard.
    var focusRequest = 0
    var isBare = false
    /// A bare window's stage: a change of height follows the content at once, `isGrown` animates it to its full, resizable size.
    var height: CGFloat = 0
    var isGrown = false

    func makeNSView(context: Context) -> Anchor {
        Anchor(host: self)
    }

    func updateNSView(_ anchor: Anchor, context: Context) {
        anchor.update(self)
    }

    static func dismantleNSView(_ anchor: Anchor, coordinator: ()) {
        anchor.closePanel()
    }

    final class Anchor: NSView {
        private let hosting: NSHostingView<AnyView>
        private var place: (CGRect) -> CGRect
        private var panel: FloatingPanel?
        private var onKey: (String, Bool) -> Bool
        private var onKeyChange: (Bool) -> Void
        private var focusRequest: Int
        private let isBare: Bool
        private var height: CGFloat
        private var isGrown: Bool

        init(host: FloatingPanelHost) {
            hosting = NSHostingView(rootView: host.content)
            // The window's size is the user's to drag, not the content's.
            hosting.sizingOptions = []
            place = host.place
            onKey = host.onKey
            onKeyChange = host.onKeyChange
            focusRequest = host.focusRequest
            isBare = host.isBare
            height = host.height
            isGrown = host.isGrown
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        // Only a placeholder behind MainView; clicks and window drags go past it.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func update(_ host: FloatingPanelHost) {
            hosting.rootView = host.content
            onKey = host.onKey
            onKeyChange = host.onKeyChange
            place = host.place
            if isBare { resize(for: host) }
            if host.focusRequest != focusRequest {
                focusRequest = host.focusRequest
                panel?.makeKey()
            }
        }

        private func resize(for host: FloatingPanelHost) {
            guard host.isGrown != isGrown || (!isGrown && host.height != height) else { return }
            let grows = host.isGrown && !isGrown
            isGrown = host.isGrown
            height = host.height
            guard let panel, let parent = panel.parent else { return }
            let frame = place(parent.frame)
            if isGrown { panel.styleMask.insert(.resizable) } else { panel.styleMask.remove(.resizable) }
            panel.minSize = isGrown ? CGSize(width: 360, height: 160) : .zero
            // Later, never inside the SwiftUI update that asked for it.
            Task { @MainActor in
                if grows, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = AskView.growth
                        context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
                        panel.animator().setFrame(frame, display: true)
                    } completionHandler: {
                        MainActor.assumeIsolated { panel.invalidateShadow() }
                    }
                } else {
                    panel.setFrame(frame, display: true)
                    panel.invalidateShadow()
                }
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard panel == nil, let parent = window else { return }
            let panel = FloatingPanel(content: hosting, frame: place(parent.frame), isBare: isBare)
            if isBare, isGrown { panel.styleMask.insert(.resizable) }
            panel.onKey = { [weak self] in self?.onKey($0, $1) ?? false }
            // Later, never inside the SwiftUI update that opened it.
            panel.onKeyChange = { [weak self] isKey in Task { @MainActor in self?.onKeyChange(isKey) } }
            parent.addChildWindow(panel, ordered: .above)
            panel.makeKeyAndOrderFront(nil)
            self.panel = panel
        }

        func closePanel() {
            guard let panel else { return }
            self.panel = nil
            panel.onKeyChange = { _ in }
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
            panel.close()
        }
    }
}
