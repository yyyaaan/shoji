import Cocoa
import EventKit
import SwiftUI

// The dropdown: a Control Center style glass panel. Built without SwiftUI's macros (`@State`), because the
// Command Line Tools ship no SwiftUI macro plugin; `State` is used directly instead.

/// Me, Team, Own in query order. Groups are told apart by icon, not colour; Team is the unmarked default,
/// so its chips carry no icon.
let groupStyle: [(name: String, symbol: String, chipSymbol: String?)] = [
    ("Me", "person.fill", "person.fill"),
    ("Team", "person.3.fill", nil),
    ("Own", "pencil", "pencil"),
]
let listMaxRows = 9
/// The Keys module: shortcuts that keep slipping the mind. The Mac's own first, then Zed's, then this panel's.
/// Modifiers in Apple's order, ⌃ ⌥ ⇧ ⌘; labels kept to a word or two, so two columns fit.
let shortcutGroups: [(title: String, keys: [(key: String, label: String)])] = [
    ("Mac", [("⌃⌥D", "dogbar"), ("fn⌃F3", "Dock")]),
    ("Zed", [
        ("⇧⌘E", "Files · reveal"), ("⇧⌘G", "Git"), ("⇧⌘A", "Agent"), ("⌘1", "Editor"),
        ("⌘B", "Left dock"), ("⌘R", "Right dock"), ("⇧Esc", "Zoom panel"), ("⌃Tab", "Tabs · threads"),
        ("⌃⇧R", "Agent diff"), ("⌘>", "To agent"), ("⌘P", "Files"), ("⇧⌘P", "Commands"),
        ("⌃-", "Back"), ("⌃_", "Forward"),
    ]),
    ("Panel", [
        ("↑ ↓", "Move"), ("↩", "Open"), ("⌘C", "Copy link"), ("1 2 3", "Filters"), ("W", "Worktrees"),
        ("C 1–9", "Chrome"), ("R", "Refresh"), ("F", "Finder"), ("K", "Keys"), ("M", "Memo"), ("Esc", "Close"),
    ]),
]
/// Offscreen renders (layout checks) drop everything inside a glass effect, so they swap in a flat fill.
let panelGlass = true
/// dogbar copies Control Center's recipe: modules of regular glass drawn in dark appearance (set on the panel in
/// `makePanel`), white ink in three grades, and a soft shade behind them all (`Shade`) that calms whatever the
/// panel opens over, so no module has to cope with a white page alone.
let moduleGlass: Glass = .regular
let shadeStrength = 0.22
/// Titles, detail lines and hints, as Control Center grades its labels. Set once on the root, so `.primary`,
/// `.secondary` and `.tertiary` resolve to these everywhere.
let ink = (title: Color.white, detail: Color.white.opacity(0.85), hint: Color.white.opacity(0.6))

/// Everything the panel shows. The fetches write here and SwiftUI redraws on change.
@MainActor
final class Store: ObservableObject {
    @Published var groups: [[PR]] = [[], [], []]
    @Published var ignored = loadIgnored()
    @Published var error: String?
    @Published var linear: LinearStatus?
    @Published var linearError: String?
    @Published var worktrees: [Worktree] = []
    /// One entry per watched clone, in order, nil where the folder is not a clone, so each keeps its side.
    @Published var branches: [(clone: String, branch: String?, sync: (ahead: Int, behind: Int)?)] = []
    @Published var lastFetch: Date?
    /// Groups shown in the PR list. All on by default; kept while dogbar runs, not across restarts.
    @Published var filter: Set<Int> = [0, 1, 2]
    @Published var showWorktrees = false
    /// Keyboard highlight: an index into PR rows followed by worktrees (while expanded). Nil until an arrow key.
    @Published var cursor: Int?
    /// "C" mode: the Chrome module is open and the digit keys pick a profile instead of toggling filters.
    @Published var choosingProfile = false
    @Published var showKeys = false
    @Published var showMemo = false { didSet { if !showMemo { editingMemo = false } } }
    @Published var editingMemo = false
    /// Saved on every edit; reread whenever the panel opens, so changes made elsewhere show up.
    @Published var memo = loadMemo() { didSet { if editingMemo && memo != oldValue { saveMemo(memo) } } }
    /// The footer's "…" opened into refresh and quit. Closed again whenever the panel opens.
    @Published var showActions = false
    @Published var browser = Browser.current { didSet { Browser.current = browser } }
    @Published var editor = Editor.current { didSet { Editor.current = editor } }
    @Published var countdown = Countdown.current { didSet { Countdown.current = countdown; onChange() } }
    @Published var chromeProfiles: [ChromeProfile] = []
    @Published var meeting: Meeting?
    @Published var calendarAllowed = false
    var onChange: () -> Void = {}
    var dismiss: () -> Void = {}

    var visible: [[PR]] { groups.map { $0.filter { !ignored.contains($0.slug) } } }
    var counts: [Int] { visible.map(\.count) }
    var rows: [(group: Int, pr: PR)] {
        visible.enumerated().filter { filter.contains($0.offset) }.flatMap { g in g.element.map { (g.offset, $0) } }
    }

    func fetch() {
        // Deliberately independent of the GitHub fetch: Linear never touches the icon, and a Linear
        // outage must not blank the PR counts.
        fetchLinear { status, error in
            DispatchQueue.main.async { self.linear = status; self.linearError = error }
        }
        fetchPRs { groups, error in
            DispatchQueue.main.async {
                if let groups { self.groups = groups; self.lastFetch = Date() }
                self.error = error
                self.ignored = loadIgnored()
                self.onChange()
            }
        }
    }

    /// Also republishes an unchanged meeting, which is what redraws the countdown every minute.
    func refreshMeeting() {
        calendarAllowed = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        meeting = nextMeeting()
        onChange()
    }

    func refreshBranches() {
        // Counts from the last look stay up while git recounts, as long as the branch is the same, so nothing flickers.
        let old = branches
        let clones = watchedClones
        branches = clones.enumerated().map { i, path in
            let branch = checkedOutBranch(path)
            return ((path as NSString).abbreviatingWithTildeInPath, branch, old.indices.contains(i) && old[i].branch == branch ? old[i].sync : nil)
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let syncs = clones.map(aheadBehind)
            DispatchQueue.main.async {
                for (i, sync) in syncs.enumerated() where self.branches.indices.contains(i) { self.branches[i].sync = sync }
            }
        }
    }

    func open(_ url: String) {
        if let u = URL(string: url) { browser.open(u) }
        dismiss()
    }
    func open(_ tree: Worktree) {
        editor.open(tree.path)
        dismiss()
    }
    func ignore(_ pr: PR) { ignored.insert(pr.slug); saveIgnored(ignored); onChange() }
    func restore(_ slug: String) { ignored.remove(slug); saveIgnored(ignored); onChange() }
    func toggle(_ group: Int) { if filter.contains(group) { filter.remove(group) } else { filter.insert(group) } }
    /// Tapping a count tile shows only that group; tapping it again brings the rest back.
    /// Opens Chrome in the profile with this 1-based number, as listed in the Chrome module and the footer menu.
    func launchProfile(_ number: Int) {
        guard chromeProfiles.indices.contains(number - 1) else { return }
        chromeProfiles[number - 1].launch()
        dismiss()
    }

    /// Finder's own "make new Finder window" is always a fresh window at the folder Finder's settings name;
    /// opening a folder would only raise a window already showing it. The first run asks to control Finder.
    func newFinderWindow() {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\"\nmake new Finder window\nactivate\nend tell")?.executeAndReturnError(&error)
        if error != nil { NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser) }
        dismiss()
    }

    func openMemoInTextEdit() {
        if !FileManager.default.fileExists(atPath: memoPath) { saveMemo(memo) }
        if let textEdit = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit") {
            NSWorkspace.shared.open([URL(fileURLWithPath: memoPath)], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
        }
        dismiss()
    }

    func solo(_ group: Int) { filter = filter == [group] ? [0, 1, 2] : [group] }

    private var cursorCount: Int { rows.count + (showWorktrees ? worktrees.count : 0) }
    func move(_ step: Int) {
        guard cursorCount > 0 else { cursor = nil; return }
        cursor = cursor.map { min(max($0 + step, 0), cursorCount - 1) } ?? (step > 0 ? 0 : cursorCount - 1)
    }
    func openCursor() {
        guard let c = cursor, c < cursorCount else { return }
        if c < rows.count { open(rows[c].pr.url) } else { open(worktrees[c - rows.count]) }
    }
    func copyCursorLink() {
        guard let c = cursor, c < rows.count else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(rows[c].pr.url, forType: .string)
    }
}

// MARK: - Pieces

struct Dog: View {
    var height: CGFloat
    var collar: NSColor?
    @Environment(\.colorScheme) var scheme
    var body: some View {
        let body: NSColor = scheme == .dark ? .white : .black
        if let image = dogImage(body: body, collar: collar ?? body) {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFit().frame(height: height)
        }
    }
}

struct Chip: View {
    let text: String
    var symbol: String?
    var fill: NSColor?
    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.system(size: 8, weight: .bold)) }
            Text(verbatim: text).font(.system(size: 10, weight: .semibold).monospacedDigit())
        }
        .padding(.horizontal, 5).padding(.vertical, 1)
        .foregroundStyle(fill == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.white))
        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(fill.map(Color.init(nsColor:)) ?? .clear))
        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
            .strokeBorder(fill == nil ? Color.secondary.opacity(0.6) : .clear, lineWidth: 1))
    }
}

struct HoverRow<Content: View>: View {
    var highlighted = false
    let action: () -> Void
    @ViewBuilder let content: () -> Content
    private let hover = State(initialValue: false)

    var body: some View {
        Button(action: action) {
            content()
                .padding(.horizontal, 8).padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hover.wrappedValue || highlighted ? Color.primary.opacity(0.12) : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.wrappedValue = $0 }
    }
}

struct CircleButton: View {
    let symbol: String
    var size: CGFloat = 34
    var action: () -> Void = {}
    private let hover = State(initialValue: false)

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.38, weight: .semibold))
                .frame(width: size, height: size)
                .background(Circle().fill(Color.primary.opacity(hover.wrappedValue ? 0.08 : 0)))
                .modifier(Card(shape: Circle()))
        }
        .buttonStyle(.plain)
        .onHover { hover.wrappedValue = $0 }
    }
}

/// A module: there is no panel behind it, so each one is its own piece of clear glass floating over the
/// desktop, with a hairline edge for definition. Outlined more strongly while it is the active filter.
struct Module: ViewModifier {
    var padding: CGFloat
    var selected = false
    func body(content: Content) -> some View {
        content.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(selected ? Color.primary.opacity(0.35) : .clear, lineWidth: 1.5))
            .modifier(Card(shape: RoundedRectangle(cornerRadius: 18, style: .continuous)))
    }
}

struct Card<S: InsettableShape>: ViewModifier {
    let shape: S
    func body(content: Content) -> some View {
        let edged = content.overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
        if panelGlass {
            // Glass as a layer behind the content, not on it: glass applied to a view blends that view's own
            // text and icons into the backdrop, which turned the white icon discs grey and see-through.
            edged.background(Color.clear.glassEffect(moduleGlass, in: shape))
        } else {
            edged.background(shape.fill(Color.white.opacity(0.14)))
        }
    }
}
extension View {
    func module(_ padding: CGFloat = 12, selected: Bool = false) -> some View {
        modifier(Module(padding: padding, selected: selected))
    }
}

/// Control Center's invisible frame: a soft shade behind the modules, darkest in the middle and fading to nothing
/// at the edges, so the panel sits on a calmer patch of whatever it opens over without ever reading as a box.
struct Shade: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(Color.black.opacity(shadeStrength))
            // Inset and blur radius together keep the fade inside the window; any wider and the blur is
            // clipped by the window edge into a visible straight line.
            .padding(14)
            .blur(radius: 6)
    }
}

/// The lower half of the worktree module. Collapsed it is one row with the memo's first line as a hint;
/// open, Markdown inline only (bold, italic, code, links, line breaks kept) while reading, the raw text while
/// editing. Lean on purpose: anything bigger goes to TextEdit, one click away.
struct MemoSection: View {
    @ObservedObject var s: Store
    private let focused = FocusState<Bool>()
    private let textHeight = State(initialValue: CGFloat(18))
    private let maxHeight: CGFloat = 200   // about twelve lines, then it scrolls

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HoverRow(action: { withAnimation(.snappy(duration: 0.2)) { s.showMemo.toggle() } }) {
                HStack(spacing: 6) {
                    Text("Memo").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                    if !s.showMemo, let first = firstLine {
                        Text(verbatim: first).font(.system(size: 11.5)).foregroundStyle(.tertiary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(s.showMemo ? 90 : 0))
                }
            }
            if s.showMemo {
                VStack(alignment: .leading, spacing: 6) {
                    if s.editingMemo {
                        TextEditor(text: $s.memo)
                            .font(.system(size: 12, design: .monospaced))
                            .scrollContentBackground(.hidden)
                            .focused(focused.projectedValue)
                            .frame(height: min(max(CGFloat(visualLines + 1) * 15 + 8, 64), maxHeight))
                            .onAppear { DispatchQueue.main.async { focused.wrappedValue = true } }
                    } else {
                        // Measured rather than ViewThatFits, which judged the text before it wrapped and cut it short.
                        ScrollView {
                            rendered.onGeometryChange(for: CGFloat.self, of: \.size.height) { textHeight.wrappedValue = $0 }
                        }
                        .scrollIndicators(.never)
                        .frame(height: min(textHeight.wrappedValue, maxHeight))
                            .contentShape(Rectangle())
                            .onTapGesture { withAnimation(.snappy(duration: 0.2)) { s.editingMemo = true } }
                    }
                    HStack {
                        Text(s.editingMemo ? "esc to finish" : "click or ↩ to edit").foregroundStyle(.tertiary)
                        Spacer()
                        Button { s.openMemoInTextEdit() } label: {
                            Label("TextEdit", systemImage: "arrow.up.forward.square").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain).help("Open memo.md in TextEdit")
                    }
                    .font(.system(size: 10.5))
                }
                .padding(.horizontal, 8).padding(.top, 2).padding(.bottom, 5)
            }
        }
    }

    private var firstLine: String? {
        s.memo.split(separator: "\n").lazy.map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
    }

    /// Lines as drawn, counting wraps: about 38 monospaced characters fit across the module.
    private var visualLines: Int {
        s.memo.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, ($1.count + 37) / 38) }
    }

    private var rendered: some View {
        Group {
            if s.memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("Nothing yet").foregroundStyle(.tertiary)
            } else {
                Text((try? AttributedString(markdown: s.memo, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                     ?? AttributedString(s.memo))
            }
        }
        .font(.system(size: 12.5))
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Panel

struct PanelView: View {
    @ObservedObject var s: Store

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                hero
                VStack(spacing: 10) { stat(0); stat(1) }
            }
            meetingTile
            prList
            worktreeList
            if s.choosingProfile { profileList.transition(.opacity.combined(with: .move(edge: .bottom))) }
            if s.showKeys { keysList.transition(.opacity.combined(with: .move(edge: .bottom))) }
            footer.padding(.top, 2)
        }
        .foregroundStyle(ink.title, ink.detail, ink.hint)
        // The margin holds the shade's soft edge; the modules themselves stay 316pt wide.
        .padding(20)
        .frame(width: 356)
        .background(Shade())
    }

    /// The big tile: the dog, whose collar still tells the PR state at a glance, over Linear's inbox count, with
    /// assigned work underneath in Linear's own status glyphs. Tapping it opens the inbox.
    private var hero: some View {
        let l = s.linear
        let label = l == nil && s.linearError != nil ? "Linear error" : "Linear"
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Dog(height: 34, collar: s.counts[0] > 0 ? collarMine : s.counts[1] > 0 ? collarTeam : nil)
                Spacer(minLength: 0)
                Text(s.lastFetch.map { Self.time.string(from: $0) } ?? "—")
                    .font(.system(size: 10).monospacedDigit()).foregroundStyle(.tertiary)
                    .help("Last updated")
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: l.map { "\($0.unread)" } ?? "—").font(.system(size: 30, weight: .semibold, design: .rounded))
                Text(verbatim: label).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            if let l { workload(l) }
        }
        .frame(maxHeight: .infinity, alignment: .leading)
        .module()
        .contentShape(Rectangle())
        .onTapGesture { if let url = linearInboxURL { s.open(url) } }
        .help(s.linearError ?? "Linear inbox")
    }

    /// In progress, todo and backlog as Linear draws them: half-filled, empty and dashed circles. Always all three, so
    /// each number keeps its place; zeros fade. Snoozed joins as a fourth only while something is snoozed.
    private func workload(_ l: LinearStatus) -> some View {
        let items = [("circle.lefthalf.filled", l.started), ("circle", l.todo), ("circle.dashed", l.backlog)]
            + (l.snoozed > 0 ? [("moon.zzz", l.snoozed)] : [])
        return HStack(spacing: items.count > 3 ? 7 : 10) {
            ForEach(items, id: \.0) { glyph, n in
                HStack(spacing: 3) {
                    Image(systemName: glyph).font(.system(size: 9, weight: .bold))
                    Text(verbatim: "\(n)").font(.system(size: 11, weight: .medium).monospacedDigit())
                }
                .foregroundStyle(n > 0 ? .secondary : .tertiary)
            }
        }
        .help("\(l.started) in progress · \(l.todo) todo · \(l.backlog) backlog" + (l.snoozed > 0 ? " · \(l.snoozed) snoozed" : ""))
    }

    private func stat(_ group: Int) -> some View {
        let n = s.counts[group], style = groupStyle[group]
        return HStack(spacing: 10) {
            Image(systemName: style.symbol).font(.system(size: 12, weight: .semibold))
                // Control Center draws an enabled toggle as a white disc with a coloured glyph.
                .foregroundStyle(n > 0 ? Color.accentColor : ink.detail)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color.white.opacity(n > 0 ? 0.95 : 0.14)))
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "\(n)").font(.system(size: 17, weight: .semibold, design: .rounded))
                Text(style.name).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 41)
        .module(10, selected: s.filter == [group])
        .contentShape(Rectangle())
        .onTapGesture { s.solo(group) }
    }

    /// Full width, so title and countdown both get room: what on the left, when on the right.
    private var meetingTile: some View {
        let m = s.meeting, stage = MeetingStage(m)
        // Lit from the bone's first stage, in the bone's colour; the outline stage gets a plain dark glyph.
        let tint = stage?.color.map { Color(nsColor: $0) }
        return HStack(spacing: 10) {
            Image(systemName: "calendar").font(.system(size: 13, weight: .semibold))
                .foregroundStyle(stage == nil ? ink.detail : tint ?? Color.black.opacity(0.75))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(stage == nil ? 0.14 : 0.95)))
            Text(verbatim: m?.title ?? (s.calendarAllowed ? "No meetings in the next 24 h" : "No calendar access"))
                .font(.system(size: 13, weight: m == nil ? .regular : .semibold))
                .foregroundStyle(m == nil ? .secondary : .primary)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if let m {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(verbatim: untilText(m.start)).font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
                    Text(verbatim: (Calendar.current.isDateInToday(m.start) ? "" : "tomorrow ")
                        + m.start.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                }
                .fixedSize()
            }
        }
        .frame(minHeight: 36)
        .module(10)
        .contentShape(Rectangle())
        .onTapGesture {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app"))
            s.dismiss()
        }
        .help(m?.title ?? "Calendar")
    }

    private var prList: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { filterPill($0) }
                Spacer(minLength: 0)
                if !s.ignored.isEmpty {
                    Menu {
                        ForEach(s.ignored.sorted(), id: \.self) { slug in Button("Restore \(slug)") { s.restore(slug) } }
                    } label: {
                        Text("\(s.ignored.count) ignored").font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .padding(.trailing, 6)
                }
            }
            .padding(.bottom, 2)

            if let error = s.error {
                Label(error, systemImage: "exclamationmark.circle").font(.system(size: 12)).foregroundStyle(.secondary).padding(8)
            } else if s.rows.isEmpty {
                Text(s.filter.isEmpty ? "All filters are off" : "Nothing to review")
                    .font(.system(size: 12)).foregroundStyle(.secondary).padding(8)
            } else if s.rows.count > listMaxRows {
                ScrollViewReader { proxy in
                    ScrollView { rowStack }
                        .frame(height: CGFloat(listMaxRows) * 27)
                        .onChange(of: s.cursor) { _, c in
                            if let c, c < s.rows.count { withAnimation { proxy.scrollTo(s.rows[c].pr.slug) } }
                        }
                }
            } else {
                rowStack
            }
            if s.branches.contains(where: { $0.branch != nil }) { branchLine }
        }
        .module(8)
    }

    /// What the local clones have checked out, in one quiet line under a hairline: the first clone from the left, the
    /// second from the right, each trimmed as needed, with ↑ ahead and ↓ behind origin. `main` is dimmer, so a
    /// forgotten feature branch stands out.
    private var branchLine: some View {
        HStack(spacing: 10) {
            ForEach(Array(s.branches.prefix(2).enumerated()), id: \.offset) { index, b in
                if index == 1 { Spacer(minLength: 0) }
                if let branch = b.branch {
                    // The counts never trim and stay bright even beside a dim main: being behind is the news.
                    HStack(spacing: 4) {
                        Text(verbatim: branch).foregroundStyle(branch == "main" ? .tertiary : .secondary).lineLimit(1)
                        if let sync = syncText(b.sync) {
                            Text(verbatim: sync).monospacedDigit().foregroundStyle(.secondary).fixedSize()
                        }
                    }
                    .help("\(b.clone) is on \(branch)" + (syncText(b.sync).map { ", \($0) against origin as of its last fetch" } ?? ""))
                }
            }
        }
        .font(.system(size: 10.5))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.top, 6)
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5) }
        .padding(.top, 2)
    }

    private func filterPill(_ group: Int) -> some View {
        let on = s.filter.contains(group), style = groupStyle[group]
        return HStack(spacing: 4) {
            if let symbol = style.chipSymbol { Image(systemName: symbol).font(.system(size: 9, weight: .semibold)) }
            Text(verbatim: "\(style.name)  \(s.counts[group])").font(.system(size: 11.5, weight: on ? .semibold : .regular))
        }
        // Reads like a checklist: an outlined pill is included, a greyed-out filled one is left out.
        .foregroundStyle(on ? .primary : .tertiary)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Capsule().fill(on ? .clear : Color.primary.opacity(0.10)))
        .overlay(Capsule().strokeBorder(on ? Color.secondary.opacity(0.45) : .clear, lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture { s.toggle(group) }
    }

    private var rowStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(s.rows.enumerated()), id: \.element.pr.slug) { index, row in
                HoverRow(highlighted: s.cursor == index, action: { s.open(row.pr.url) }) {
                    HStack(spacing: 7) {
                        // Approval state only matters on PRs you own; elsewhere it is noise.
                        Chip(text: row.pr.chipText, symbol: groupStyle[row.group].chipSymbol,
                             fill: row.group == 2 ? row.pr.approvalFill : nil)
                        Text(verbatim: row.pr.title).lineLimit(1).truncationMode(.tail)
                    }
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .help(row.pr.title)
                .contextMenu {
                    Button("Ignore this PR") { s.ignore(row.pr) }
                    Button("Copy link") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(row.pr.url, forType: .string)
                    }
                }
            }
            // Only worth offering when the fetch limit may have truncated a list.
            ForEach(Array(s.filter.sorted().filter { s.groups[$0].count >= perQueryLimit }), id: \.self) { group in
                HoverRow(action: {
                    let q = queries[group].1.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                    s.open("https://github.com/search?q=\(q)&type=pullrequests")
                }) {
                    Text("All \(groupStyle[group].name) PRs on github.com").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var worktreeList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HoverRow(action: { withAnimation(.snappy(duration: 0.2)) { s.showWorktrees.toggle() } }) {
                HStack(spacing: 6) {
                    Text("Worktrees").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                    Text(verbatim: "\(s.worktrees.count)").font(.system(size: 11.5)).foregroundStyle(.tertiary)
                    Spacer()
                    // Always shown, even at 0; with nothing to expand there is no chevron to promise a list.
                    if !s.worktrees.isEmpty {
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(s.showWorktrees ? 90 : 0))
                    }
                }
            }
            if s.showWorktrees {
                ForEach(Array(s.worktrees.enumerated()), id: \.element.path) { index, tree in
                    HoverRow(highlighted: s.cursor == s.rows.count + index, action: { s.open(tree) }) {
                        HStack(spacing: 7) {
                            Image(systemName: "arrow.triangle.branch").font(.system(size: 10, weight: .medium))
                            if let n = tree.chipText { Text(verbatim: n).font(.system(size: 10.5, weight: .medium).monospacedDigit()) }
                            Text(verbatim: tree.title).lineLimit(1)
                        }
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    .help(tree.path)
                }
            }
            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5).padding(.horizontal, 8).padding(.vertical, 2)
            MemoSection(s: s)
        }
        .module(6)
    }

    /// Shown while "C" mode is on: the profiles numbered for the digit keys, each also clickable.
    private var profileList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("Chrome").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                Text("press a number").font(.system(size: 11.5)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            if s.chromeProfiles.isEmpty {
                Text("Run tools/dogbar/sync-chrome-profiles to list profiles")
                    .font(.system(size: 12)).foregroundStyle(.secondary).padding(8)
            }
            ForEach(Array(s.chromeProfiles.prefix(9).enumerated()), id: \.element) { index, profile in
                HoverRow(action: { s.launchProfile(index + 1) }) {
                    HStack(spacing: 8) {
                        Text(verbatim: "\(index + 1)").font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                            .frame(width: 16, height: 16)
                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.primary.opacity(0.4), lineWidth: 1))
                        Text(verbatim: profile.name).lineLimit(1)
                    }
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
        .module(6)
    }

    /// Each group in two columns of key cap and label, the caps in a fixed lane so the labels line up.
    private var keysList: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(shortcutGroups, id: \.title) { group in
                VStack(alignment: .leading, spacing: 5) {
                    Text(group.title).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.tertiary)
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                        ForEach(Array(stride(from: 0, to: group.keys.count, by: 2)), id: \.self) { i in
                            GridRow {
                                ForEach(group.keys[i..<min(i + 2, group.keys.count)], id: \.key) { item in
                                    HStack(spacing: 7) {
                                        Text(verbatim: item.key).font(.system(size: 10.5, weight: .medium))
                                            .padding(.horizontal, 5).padding(.vertical, 1.5)
                                            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.white.opacity(0.12)))
                                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                                            .frame(width: 46, alignment: .leading)
                                        Text(verbatim: item.label).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                }
            }
        }
        .module(12)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if Browser.chrome.installed {
                Menu {
                    if s.chromeProfiles.isEmpty {
                        Text("Run tools/dogbar/sync-chrome-profiles to list profiles")
                    }
                    ForEach(Array(s.chromeProfiles.enumerated()), id: \.element) { index, profile in
                        Button(index < 9 ? "\(index + 1)   \(profile.name)" : profile.name) { s.launchProfile(index + 1) }
                    }
                } label: { CircleButton(symbol: "person.crop.circle") }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .help("Open Chrome in a profile")
            }
            // Every preference in one menu; the Chrome button before it is an action, so it stays its own.
            Menu {
                Section("Open links in") {
                    Picker("Open links in", selection: $s.browser) {
                        ForEach(Browser.allCases.filter(\.installed), id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                Section("Open worktrees in") {
                    Picker("Open worktrees in", selection: $s.editor) {
                        ForEach(Editor.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                Section("Meeting countdown") {
                    Picker("Meeting countdown", selection: $s.countdown) {
                        ForEach(Countdown.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
            } label: { CircleButton(symbol: "slider.horizontal.3") }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                .help("Links in \(s.browser.name), worktrees in \(s.editor.name), countdown \(s.countdown.name.lowercased())")
            CircleButton(symbol: "keyboard") { withAnimation(.snappy(duration: 0.2)) { s.showKeys.toggle() } }
                .help("Shortcuts (K)")
            Spacer()
            // Refresh and quit are rare (R refreshes, and the panel refreshes itself), so they fold behind one button,
            // which also makes quitting a deliberate two clicks.
            if s.showActions {
                CircleButton(symbol: "arrow.clockwise") { s.fetch() }.help("Refresh")
                    .transition(.scale.combined(with: .opacity))
                CircleButton(symbol: "power") { s.dismiss(); quitAll() }.help("Quit Dogbar and Shoji")
                    .transition(.scale.combined(with: .opacity))
            } else {
                CircleButton(symbol: "ellipsis") { withAnimation(.snappy(duration: 0.2)) { s.showActions = true } }
                    .help("Refresh, quit")
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 4)
    }

    private static let time: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()
}
