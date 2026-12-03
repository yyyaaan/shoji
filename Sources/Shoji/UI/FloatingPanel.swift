import AppKit
import SwiftUI

/// A temporary window above Shoji's own (a child window): moved by its header, resizable, never minimized,
/// and left open while the panes beneath take clicks and typing.
final class FloatingPanel: NSPanel {
    /// Unmodified key-downs, as `charactersIgnoringModifiers`, before the content sees them; true takes the key.
    var onKey: (String) -> Bool = { _ in false }
    var onKeyChange: (Bool) -> Void = { _ in }

    init(content: NSView, frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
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
        backgroundColor = NSColor(Palette.terminalBackground)
        minSize = CGSize(width: 360, height: 160)
        contentView = content
    }

    override var canBecomeKey: Bool { true }
    // Shoji's window stays main, so its menus and window buttons stay active.
    override var canBecomeMain: Bool { false }

    // NSPanel closes itself on Esc; Shoji decides in `sendEvent`, else the key belongs to the content.
    override func cancelOperation(_ sender: Any?) {}

    override func sendEvent(_ event: NSEvent) {
        // While an input method composes, its keys (Esc cancels) are its own.
        if event.type == .keyDown, event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock).isEmpty,
           (firstResponder as? NSTextInputClient)?.hasMarkedText() != true,
           let key = event.charactersIgnoringModifiers, onKey(key) {
            return
        }
        super.sendEvent(event)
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
    var onKey: (String) -> Bool = { _ in false }
    var onKeyChange: (Bool) -> Void = { _ in }
    /// A change brings the window back to the keyboard.
    var focusRequest = 0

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
        private var onKey: (String) -> Bool
        private var onKeyChange: (Bool) -> Void
        private var focusRequest: Int

        init(host: FloatingPanelHost) {
            hosting = NSHostingView(rootView: host.content)
            // The window's size is the user's to drag, not the content's.
            hosting.sizingOptions = []
            place = host.place
            onKey = host.onKey
            onKeyChange = host.onKeyChange
            focusRequest = host.focusRequest
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        func update(_ host: FloatingPanelHost) {
            hosting.rootView = host.content
            onKey = host.onKey
            onKeyChange = host.onKeyChange
            if host.focusRequest != focusRequest {
                focusRequest = host.focusRequest
                panel?.makeKey()
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard panel == nil, let parent = window else { return }
            let panel = FloatingPanel(content: hosting, frame: place(parent.frame))
            panel.onKey = { [weak self] in self?.onKey($0) ?? false }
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
