import Cocoa
import SwiftUI

/// Noren, the island: the dog's modules in a black tray that grows from a MacBook's notch, the dog itself in the ear beside it.

extension DogForm {
    var name: String { self == .dropdown ? "Dropdown under the menu bar dog" : "Island at the notch" }

    static var current: DogForm {
        get { DogForm(saved: UserDefaults.standard.string(forKey: key)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

}

extension DogPlace {
    var name: String {
        switch self {
        case .left: "Left of the notch"
        case .right: "Right of the notch"
        case .menuBar: "In the menu bar"
        }
    }

    static var current: DogPlace {
        // `dogInMenuBar` was v0.17.1's switch for the third place.
        get { DogPlace(saved: UserDefaults.standard.string(forKey: "dogPlace"), inMenuBar: UserDefaults.standard.bool(forKey: "dogInMenuBar")) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "dogPlace") }
    }
}

extension NSScreen {
    var notch: Notch? { Notch(screen: frame, left: auxiliaryTopLeftArea?.size, right: auxiliaryTopRightArea?.size) }
}

extension Store {
    /// The island's tabs: without a part switched off in Settings, or one with nothing to show, as in the dropdown.
    var tabs: [NorenTab] {
        NorenTab.allCases.filter {
            switch $0 {
            case .home, .keys: true
            case .reviews: Part.github.isOn || (Part.branches.isOn && branches.contains { $0.branch != nil })
            case .worktrees: Part.worktrees.isOn && !worktreesDir.isEmpty
            case .memo: Part.memo.isOn
            }
        }
    }
}

extension NorenTab {

    var symbol: String {
        switch self {
        case .home: "square.grid.2x2"
        case .reviews: "arrow.triangle.pull"
        case .worktrees: "arrow.triangle.branch"
        case .memo: "note.text"
        case .keys: "keyboard"
        }
    }

    var help: String {
        switch self {
        case .home: "Home"
        case .reviews: "Reviews (P, 1 2 3, ⌃⌥P)"
        case .worktrees: "Worktrees (W)"
        case .memo: "Memo (M, ⌃⌥M)"
        case .keys: "Shortcuts (K)"
        }
    }
}

// MARK: - Views

/// The island's edge: flared into the screen's top edge as the notch is, round below.
struct NorenOutline: Shape {
    var radius: CGFloat
    /// Without the top, which is the screen's edge: the line to stroke.
    var skipsTop = false
    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let s = NorenShape.shoulder, r = min(radius, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX + s, y: rect.minY + s), control: CGPoint(x: rect.minX + s, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + s, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + s + r, y: rect.maxY), control: CGPoint(x: rect.minX + s, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - s - r, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - s, y: rect.maxY - r), control: CGPoint(x: rect.maxX - s, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - s, y: rect.minY + s))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - s, y: rect.minY))
        if !skipsTop { path.closeSubpath() }
        return path
    }
}

/// A button of the island's top row, beside the notch.
private struct WingButton: View {
    let symbol: String
    var icon: NSImage?
    var isOn = false
    let help: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().frame(width: 17, height: 17)
                } else {
                    Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundStyle(isOn ? .primary : .secondary)
            .frame(width: 28, height: 24)
            .background(Capsule().fill(Color.white.opacity(isOn ? 0.2 : hover ? 0.1 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Drawn on a canvas as wide as the open island and centred on the notch; the window shows the part the island covers.
struct NorenView: View {
    @ObservedObject var s: Store
    let hachi: AskHachi
    let notch: CGSize
    /// The furthest the tray may hang below the notch.
    let maxDrop: CGFloat
    /// The island's shape whenever it changes, for the window to hold.
    let onShape: (NorenShape) -> Void
    @State private var contentHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let auroraColors = [(1, 0.42, 0.55), (1, 0.7, 0.36), (0.31, 0.88, 0.72), (0.36, 0.61, 1), (0.77, 0.48, 1), (1, 0.42, 0.55)]
        .map { Color(red: $0.0, green: $0.1, blue: $0.2) }

    private var countdown: NSImage? {
        guard Part.calendar.isOn, let meeting = s.meeting else { return nil }
        return s.countdown.image(for: meeting, ink: .white)
    }

    private var isWorking: Bool { s.stage == .ask && hachi.stage == .working }
    private var dogOnRight: Bool { s.dogPlace == .right }

    private var shape: NorenShape {
        s.stage.isOpen ? .open(drop: min(contentHeight, maxDrop))
            : s.dogInBar ? .bare : .ears(countdownWidth: countdown?.size.width, dogOnRight: dogOnRight)
    }

    var body: some View {
        let shape = shape, isOpen = s.stage.isOpen
        let outline = NorenOutline(radius: isOpen ? 22 : 10)
        // The dog rides the island's outer edge as it grows, the countdown stays at the notch.
        let hold: Alignment = dogOnRight ? .trailing : .leading
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                leftWing.frame(width: shape.left, alignment: hold).clipped()
                Color.clear.frame(width: notch.width)
                rightWing.frame(width: shape.right, alignment: hold).clipped()
            }
            .frame(height: notch.height)
            if isOpen {
                // A tray taller than the screen allows scrolls, following the cursor.
                ScrollViewReader { proxy in
                    ScrollView {
                        content
                            .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 12)
                            .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
                    }
                    .scrollIndicators(.never)
                    .scrollDisabled(contentHeight <= maxDrop)
                    .onChange(of: s.cursor) { _, cursor in
                        if s.stage == .tray(.worktrees), let cursor, s.worktrees.indices.contains(cursor) { proxy.scrollTo(s.worktrees[cursor].path) }
                    }
                }
                .frame(width: notch.width + 2 * NorenShape.wing, height: min(contentHeight, maxDrop))
                // Centred on the notch, not on an island still growing to one side.
                .offset(x: (shape.left - shape.right) / 2)
            }
        }
        .frame(width: shape.left + notch.width + shape.right, height: notch.height + shape.drop, alignment: .top)
        .padding(.horizontal, NorenShape.shoulder)
        .background(outline.fill(.black))
        .clipShape(outline)
        .background { aurora(radius: outline.radius, isOn: isOpen) }
        // With the dog in the menu bar, the notch is bare at rest: no shoulders beside it either.
        .opacity(isOpen || !s.dogInBar ? 1 : 0)
        .offset(x: (shape.right - shape.left) / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // No bounce on the way back: an ear narrower than its mark for a moment would blink it.
        .animation(isOpen ? .spring(duration: 0.38, bounce: 0.18) : .smooth(duration: 0.3), value: shape)
        .onChange(of: shape, initial: true) { onShape($1) }
        .foregroundStyle(ink.title, ink.detail, ink.hint)
        .environment(\.onIsland, true)
        .environment(\.colorScheme, .dark)
    }

    /// The open island's edge, behind its black: without one it melts into a dark window. The ears stay bare, as the
    /// notch is, and their window has no room around them that wouldn't take the menu bar's clicks.
    private func aurora(radius: CGFloat, isOn: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isOn || reduceMotion)) { time in
            let edge = NorenOutline(radius: radius, skipsTop: true)
            let turn = Angle.degrees(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 12) * 30)
            let light = AngularGradient(colors: Self.auroraColors, center: .center, angle: turn)
            ZStack {
                // Inside the window's slack around the island.
                edge.stroke(light, lineWidth: 5).blur(radius: 5).opacity(0.7)
                edge.stroke(light, lineWidth: 1.5)
            }
        }
        .opacity(isOn ? 1 : 0)
        .accessibilityHidden(true)
    }

    /// The dog with its collar, as in the menu bar.
    private var dog: some View {
        Button { s.stage.isOpen ? s.dismiss() : s.summon(.tray(.home)) } label: {
            Group {
                if s.error != nil {
                    Image(systemName: "exclamationmark.circle").font(.system(size: 15, weight: .semibold))
                } else {
                    Dog(height: 19, collar: s.collar)
                }
            }
            .frame(width: NorenShape.ear, height: notch.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dogbar")
        .help(s.error ?? "Dogbar (⌃⌥D)")
    }

    /// A near meeting's countdown, in the ear across from the dog.
    @ViewBuilder private var countdownMark: some View {
        if let countdown {
            Image(nsImage: countdown).padding(.horizontal, 10)
                .accessibilityLabel(s.meeting.map { "\($0.title) in \(untilText($0.start))" } ?? "")
        }
    }

    /// Once open, the tabs and Ask Hachi, after the dog when it is on this side.
    private var leftWing: some View {
        HStack(spacing: 2) {
            if !dogOnRight { dog }
            if s.stage.isOpen {
                ForEach(s.tabs.filter { $0 != .keys }, id: \.self) { tabButton($0) }
                WingButton(symbol: "pawprint.fill", isOn: s.stage == .ask, help: "Ask Hachi (A, ⌃⌥L)") { s.summon(.ask) }
            }
            if dogOnRight {
                if s.stage.isOpen { Spacer(minLength: 0) }
                countdownMark
            }
        }
        .padding(.leading, dogOnRight && s.stage.isOpen ? 8 : 0)
    }

    private func tabButton(_ tab: NorenTab) -> some View {
        WingButton(symbol: tab.symbol, isOn: s.stage == .tray(tab) && !s.choosingProfile, help: tab.help) { s.stage = .tray(tab) }
            // Leaving the field would stop its command; Esc does that.
            .disabled(isWorking)
    }

    /// Once open, Keys and the dropdown's footer, before the dog when it is on this side.
    private var rightWing: some View {
        HStack(spacing: 2) {
            if !dogOnRight { countdownMark }
            if s.stage.isOpen {
                Spacer(minLength: 0)
                if s.showActions {
                    WingButton(symbol: "gearshape", help: "Settings (⌘,)") { s.openSettings(.dogbar) }
                    WingButton(symbol: "arrow.clockwise", help: "Refresh (R)") { s.fetch(); s.fetchUsage(evenIfFresh: true) }
                    WingButton(symbol: "power", help: "Quit Dogbar and Shoji") { s.dismiss(); quitAll() }
                } else {
                    Text(verbatim: s.fetchTime).font(.system(size: 10).monospacedDigit()).foregroundStyle(.tertiary)
                        .help("Last updated").padding(.trailing, 4)
                    tabButton(.keys)
                    if Browser.chrome.installed {
                        WingButton(symbol: "person.crop.circle", isOn: s.choosingProfile, help: "Open Chrome in a profile (C)") {
                            if case .tray = s.stage {} else { s.stage = .tray(.home) }
                            s.choosingProfile.toggle()
                        }
                        .disabled(isWorking)
                    }
                    WingButton(symbol: "macwindow", icon: shojiMark, help: "Shoji (S)") { s.openShoji() }
                }
                WingButton(symbol: "ellipsis", isOn: s.showActions, help: "Settings, refresh, quit") { s.showActions.toggle() }
            }
            if dogOnRight { dog }
        }
        .padding(.trailing, !dogOnRight && s.stage.isOpen ? 8 : 0)
    }

    @ViewBuilder private var content: some View {
        switch s.stage {
        case .ears: EmptyView()
        case .tray(let tab): PanelView(s: s, tab: tab)
        case .translate: if let t = s.translation { TranslationSection(s: s, t: t) }
        case .ask: AskTray(hachi: hachi) { s.openSettings(.shoji) }
        }
    }
}

/// Ask Hachi in the island: Shoji's ⌘L field, from anywhere.
struct AskTray: View {
    @Bindable var hachi: AskHachi
    let openSettings: () -> Void
    @FocusState private var focused: Bool
    @State private var replyHeight: CGFloat = 18

    private var isEditable: Bool {
        switch hachi.stage {
        case .typing, .notDone: true
        case .working, .done: false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Image(nsImage: shojiMark).resizable().frame(width: 26, height: 26).accessibilityHidden(true)
                if hachi.command.isEmpty {
                    Text("Set the command Hachi runs").foregroundStyle(.secondary).lineLimit(1).padding(.top, 3)
                    Spacer(minLength: 8)
                    Button(action: openSettings) { Text("Settings…").underline() }.buttonStyle(.plain).padding(.top, 3)
                } else {
                    TextField("Ask Hachi", text: $hachi.text, axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(1...7)
                        .focused($focused)
                        .disabled(!isEditable)
                        .opacity(isEditable ? 1 : 0.6)
                        .padding(.top, 3)
                }
            }
            .font(.system(size: 16))
            .padding(.horizontal, 8).padding(.vertical, 6)
            ForEach(Array(hachi.suggestions.enumerated()), id: \.element) { index, question in
                HoverRow(highlighted: index == hachi.selected, action: { hachi.send(question) }) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock").font(.system(size: 10, weight: .medium))
                        Text(verbatim: question.replacing("\n", with: " ")).lineLimit(1)
                    }
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .accessibilityAddTraits(index == hachi.selected ? .isSelected : [])
            }
            switch hachi.stage {
            case .typing: EmptyView()
            case .working: status("Looking… Esc stops it") { ProgressView().controlSize(.small) }
            case .done(let reply): status(reply) { Image(systemName: "checkmark") }
            case .notDone(let reply, let code): status(reply) { Image(systemName: code == 3 ? "questionmark.circle" : "exclamationmark.triangle") }
            }
        }
        .module(6)
        .onAppear(perform: focus)
        .onChange(of: isEditable) { if isEditable { focus() } }
        // Back at an answer that waited, the island takes the keyboard again and the field with it.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in focus() }
    }

    /// A tick later: focus asked for while the field is still being put in its window, or enabled again, is dropped.
    private func focus() {
        DispatchQueue.main.async { focused = true }
    }

    private func status(_ reply: String, @ViewBuilder icon: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            icon().frame(width: 26).foregroundStyle(.secondary)
                .accessibilityElement().accessibilityLabel(hachi.stage.label)
            // Measured, as the memo is, so a long reply scrolls.
            ScrollView {
                Text(AskHachi.styled(reply)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { replyHeight = $0 }
            }
            .scrollIndicators(.never)
            .frame(height: min(replyHeight, 240))
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 8).padding(.vertical, 8)
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5) }
    }
}

// MARK: - Window

/// Takes the keyboard only while the island is open: at rest it is a mark in the menu bar.
final class NorenPanel: NSPanel {
    var takesKeys = false
    /// A press at a point of the screen, before the content; true takes it.
    var onPress: (NSPoint) -> Bool = { _ in false }
    override var canBecomeKey: Bool { takesKeys }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .rightMouseDown, onPress(convertPoint(toScreen: event.locationInWindow)) { return }
        super.sendEvent(event)
    }
}

/// The island's window: above the menu bar, on every Space, and never larger than the island needs, so the menus and
/// status items beside it keep their clicks.
@MainActor
final class Noren {
    let panel = NorenPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let store: Store
    private let hachi: AskHachi
    private var host: NSView?
    private(set) var screen: NSScreen?
    private var notch: Notch?
    private var canvas = CGRect.zero
    /// What the island last asked for, and what the window holds: both while one becomes the other.
    private var shape = NorenShape.ears(countdownWidth: nil)
    private var held = NorenShape.ears(countdownWidth: nil)
    private var settling: DispatchWorkItem?

    var isOpen: Bool { store.stage.isOpen }

    init(store: Store, hachi: AskHachi) {
        self.store = store
        self.hachi = hachi
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        // Folding orders it out and in again; a fade there would blink the ears.
        panel.animationBehavior = .none
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentView = NSView()
        panel.onPress = { [weak self] in self?.pressed(at: $0) ?? false }
    }

    func show(on screen: NSScreen, notch: Notch) {
        self.screen = screen
        guard notch != self.notch else { return panel.orderFrontRegardless() }
        self.notch = notch
        let width = notch.rect.width + 2 * (NorenShape.wing + NorenShape.shoulder + NorenShape.slack)
        let height = min(screen.frame.height, notch.rect.height + 640)
        canvas = CGRect(x: notch.rect.midX - width / 2, y: notch.rect.maxY - height, width: width, height: height)
        let view = NSHostingView(rootView: NorenView(s: store, hachi: hachi, notch: notch.rect.size, maxDrop: height - notch.rect.height - NorenShape.slack) { [weak self] in
            self?.reshape($0)
        })
        // Its size is the canvas's; the window is what changes.
        view.sizingOptions = []
        host?.removeFromSuperview()
        panel.contentView?.addSubview(view)
        host = view
        held = shape
        place()
        panel.orderFrontRegardless()
    }

    func hide() {
        settling?.cancel()
        panel.orderOut(nil)
    }

    func open(_ stage: NorenStage) {
        store.stage = stage
        panel.ignoresMouseEvents = false
        panel.takesKeys = true
        // A demo is for pictures: it leaves the keyboard where it is.
        if isDemo { panel.orderFrontRegardless() } else { panel.makeKeyAndOrderFront(nil) }
    }

    func fold() {
        store.stage = .ears
        panel.takesKeys = false
        // A panel that only stops wanting the keyboard keeps it; leaving the screen gives it back to the app in front.
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }

    private func pressed(at point: NSPoint) -> Bool {
        guard let notch else { return false }
        // The window's margin around the island isn't the island.
        let onIsland = notch.body(of: shape).contains(point)
        if !isOpen {
            if onIsland { store.summon(.tray(.home)) }
            return true
        }
        if !onIsland { store.away() }
        return !onIsland
    }

    /// The window holds the old and the new shape while the island moves between them, then only the new one.
    private func reshape(_ new: NorenShape) {
        shape = new
        let wanted = isOpen ? new.loose : new
        settling?.cancel()
        held = held.union(wanted)
        place()
        // A folding island still fills its window: until that shrinks, clicks go through it to what is below.
        // A bare notch never takes them: its window is the notch and the shoulders beside it.
        panel.ignoresMouseEvents = !isOpen && (held != wanted || store.dogInBar)
        guard held != wanted else { return }
        let settle = DispatchWorkItem { [weak self] in
            guard let self else { return }
            held = wanted
            place()
            panel.ignoresMouseEvents = !isOpen && store.dogInBar
        }
        settling = settle
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: settle)
    }

    private func place() {
        guard let notch, let host else { return }
        let frame = notch.frame(for: held)
        host.frame = canvas.offsetBy(dx: -frame.minX, dy: -frame.minY)
        panel.setFrame(frame, display: true)
    }
}

#if DEBUG
#Preview("Home") {
    let store = Store()
    store.showDemo()
    store.stage = .tray(.home)
    return NorenView(s: store, hachi: AskHachi(refocus: {}, environment: [:], defaults: nil), notch: CGSize(width: 220, height: 38), maxDrop: 600) { _ in }
        .frame(width: 768, height: 300)
        .background(Color.gray)
}

#Preview("Ears") {
    let store = Store()
    store.showDemo()
    return NorenView(s: store, hachi: AskHachi(refocus: {}, environment: [:], defaults: nil), notch: CGSize(width: 220, height: 38), maxDrop: 600) { _ in }
        .frame(width: 768, height: 80)
        .background(Color.gray)
}
#endif
