import SwiftUI

struct MainView: View {
    @Environment(ThreadStore.self) private var store
    @Environment(TerminalSessions.self) private var sessions: TerminalSessions?
    @Environment(Scratchpad.self) private var scratchpad: Scratchpad?
    @Environment(AskBox.self) private var askBox: AskBox?
    /// Interface size (chrome); terminal text is `textZoom`.
    @AppStorage(InterfaceSize.storageKey) private var zoom = 1.0
    @AppStorage(TextZoom.storageKey) private var textZoom = 1.0
    @State private var showsShortcuts = false
    @State private var zoomToast: Double?
    @State private var showsRecentSwitch = false
    @State private var draftTitle = ""

    var body: some View {
        let inHub = store.showsHub && !store.isCompact
        VStack(spacing: store.isCompact || inHub ? 6 : 14) {
            if store.shelfOrder.isEmpty {
                welcome
            } else {
                if store.isCompact {
                    // Seated at the bottom, so the count badge above Hachi stays inside the window.
                    HStack(spacing: 0) {
                        HachiCorner()
                            .padding(.leading, 78)
                        Spacer()
                    }
                    .frame(height: 44 * zoom, alignment: .bottom)
                } else if inHub {
                    HubHeader()
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        // Clear of the window buttons.
                        HachiCorner()
                            .frame(width: 78)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(.bottom, 6 * zoom)
                        ShelfView()
                        CornerControls()
                            .padding(.trailing, 18)
                    }
                    .frame(height: 120 * zoom)
                }
                ZStack {
                    // Same place in both forms and under the Hub, so terminals stay hosted.
                    PaneGrid()
                        .padding(.horizontal, store.isCompact ? 10 : 18)
                        .padding(.bottom, store.isCompact ? 10 : 16)
                        .opacity(inHub ? 0 : 1)
                        .allowsHitTesting(!inHub)
                        .accessibilityHidden(inHub)
                    if inHub {
                        HubView()
                    }
                }
                .alert("Rename Thread", isPresented: Binding { store.renameRequest != nil } set: { if !$0 { store.renameRequest = nil } }, presenting: store.renameRequest.flatMap(store.thread)) { thread in
                    TextField("Name", text: $draftTitle, prompt: Text(thread.folderName))
                    Button("Rename") { store.rename(thread.id, to: draftTitle) }
                    Button("Cancel", role: .cancel) {}
                } message: { _ in
                    Text("Leave it empty to show the folder’s name.")
                }
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .environment(\.zoom, zoom)
        // The Split View divider sets the width; a margin either side of 700 pt keeps a drag from flickering.
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if width < 680, !store.isCompact { store.isCompact = true } else if width > 720, store.isCompact { store.isCompact = false }
        }
        .frame(minWidth: 480, minHeight: 480)
        .background(Backdrop())
        .overlay(alignment: .top) { zoomBadge }
        .overlayPreferenceValue(CardPeek.Key.self) { peek in
            if let peek {
                CardPeek.Label(peek: peek)
                    .environment(\.zoom, zoom)
            }
        }
        .background {
            if let sessions, let popup = sessions.popup {
                FloatingPanelHost(
                    content: AnyView(QuickTerminal(popup: popup).environment(\.zoom, zoom)),
                    place: { QuickTerminal.place(in: $0, zoom: zoom) },
                    onKey: { sessions.popupKey($0, plain: $1) },
                    onKeyChange: sessions.popupKeyChanged
                )
                // A fresh window for each opening.
                .id(popup.thread.id)
            }
        }
        .background {
            if let scratchpad, scratchpad.isOpen {
                FloatingPanelHost(
                    content: AnyView(ScratchpadView(scratchpad: scratchpad).environment(\.zoom, zoom)),
                    place: { Scratchpad.place(in: $0, zoom: zoom) },
                    onKey: { key, plain in
                        guard plain, key == "\u{1b}" else { return false }
                        scratchpad.close()
                        return true
                    },
                    onKeyChange: { scratchpad.isKey = $0 },
                    focusRequest: scratchpad.focusRequest
                )
            }
        }
        .background {
            if let askBox, askBox.isOpen {
                FloatingPanelHost(
                    content: AnyView(AskView(box: askBox, terminal: store.askId.flatMap { sessions?.terminal(for: $0) }).environment(\.zoom, zoom)),
                    place: { askBox.place(in: $0, zoom: zoom) },
                    onKey: { askBox.key($0, plain: $1) },
                    onKeyChange: askBox.keyChanged,
                    focusRequest: askBox.focusRequest + store.askFocusRequest,
                    isBare: true,
                    height: askBox.fieldHeight,
                    isGrown: askBox.showsChat
                )
            }
        }
        .overlay {
            if showsRecentSwitch, let recentSwitch = store.recentSwitch {
                RecentSwitchPanel(recentSwitch: recentSwitch)
                    .environment(\.zoom, zoom)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsShortcuts) { ShortcutsSheet() }
        .focusedSceneValue(\.showsShortcuts, $showsShortcuts)
        .alert(
            "Close “\(closing.map(store.name) ?? "")”?",
            isPresented: Binding { store.closeRequest != nil } set: { if !$0 { store.closeRequest = nil } },
            presenting: closing
        ) { thread in
            Button("Close Thread", role: .destructive) { store.close(thread.id) }
            Button("Cancel", role: .cancel) {}
        } message: { thread in
            Text(closeMessage(for: thread))
        }
        .onChange(of: textZoom, initial: true) { old, textZoom in
            sessions?.textZoom = textZoom
            if old != textZoom { withAnimation(.snappy) { zoomToast = textZoom } }
        }
        .onChange(of: store.threads.map(\.textSteps)) { sessions?.applyTextSizes() }
        .onChange(of: store.renameRequest) { _, id in draftTitle = id.flatMap(store.thread)?.title ?? "" }
        // A hidden terminal mustn't keep the keyboard. The main window, never the quick terminal's (it can't be main).
        .onChange(of: inHub) { _, inHub in
            if inHub { NSApp.mainWindow?.makeFirstResponder(nil) }
        }
        .onAppear {
            RecentSwitchKeys.install(store: store)
            CardNumberKeys.install(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            store.cancelRecentSwitch()
            store.isAppActive = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.isAppActive = true
        }
        // Like ⌘Tab: a quick ⌃Tab switches without flashing the list.
        .task(id: store.recentSwitch != nil) {
            showsRecentSwitch = false
            guard store.recentSwitch != nil, (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
            showsRecentSwitch = true
        }
        .task(id: zoomToast) {
            guard zoomToast != nil, (try? await Task.sleep(for: .seconds(1.2))) != nil else { return }
            withAnimation(.easeOut) { zoomToast = nil }
        }
    }

    private var closing: ShojiThread? {
        store.closeRequest.flatMap(store.thread)
    }

    private func closeMessage(for thread: ShojiThread) -> String {
        switch (store.activity(for: thread.id).agent, thread.command) {
        case (.claude?, _): "Claude is running here. The conversation stays in Claude's history (claude --resume)."
        case (_, let command?): "“\(command)” is still running and will be stopped."
        default: "Its shell and anything running in it will be stopped."
        }
    }

    private var welcome: some View {
        VStack(spacing: 18) {
            // Not Hachi: the mascot is reserved for needs-you cards (docs/design/hachi/README.md).
            Image(systemName: "terminal")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Palette.working)
                .frame(width: 84, height: 84)
                .glassEffect(.regular.tint(Palette.working.opacity(0.18)), in: .rect(cornerRadius: 22))
            VStack(spacing: 6) {
                Text("Welcome to Shoji")
                    .font(.system(size: 24, weight: .semibold))
                Text("Each thread is a shell: cd anywhere, run claude, codex or a dev server.\nThreads come back every time you open Shoji.")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
            }
            Button("New Thread", systemImage: "plus") { store.newThread() }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            Text("⌘N")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
        }
        .foregroundStyle(Palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var zoomBadge: some View {
        if let zoomToast {
            Label {
                Text(zoomToast, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            } icon: {
                Image(systemName: "textformat.size")
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .padding(.top, 8)
            .transition(.opacity.combined(with: .scale(scale: 0.9)))
            .accessibilityLabel("Text size \(Int((zoomToast * 100).rounded())) percent")
        }
    }
}

#Preview {
    MainView()
        .environment(Mock.store())
        .frame(width: 1360, height: 860)
}

#Preview("Welcome") {
    MainView()
        .environment(ThreadStore(threads: []))
        .frame(width: 1100, height: 700)
}
