import Cocoa
import EventKit
import SwiftUI

/// Me, Team, Own in query order, told apart by icon, not colour; Team, the default, has none.
let groupStyle: [(name: String, symbol: String, chipSymbol: String?)] = [
    ("Me", "person.fill", "person.fill"),
    ("Team", "person.3.fill", nil),
    ("Own", "pencil", "pencil"),
]
let listMaxRows = 9
/// Off only for offscreen renders, which drop everything inside a glass effect.
let panelGlass = true
/// Control Center's recipe: regular glass in dark appearance, white ink in three grades, a soft `Shade` behind.
let moduleGlass: Glass = .regular
let shadeStrength = 0.22
/// Set once on the root, so `.primary`, `.secondary` and `.tertiary` resolve to these everywhere.
let ink = (title: Color.white, detail: Color.white.opacity(0.85), hint: Color.white.opacity(0.6))

@MainActor
final class Store: ObservableObject {
    @Published var groups: [[PR]] = [[], [], []]
    @Published var ignored = loadIgnored()
    @Published var error: String?
    @Published var linear: LinearStatus?
    @Published var linearError: String?
    @Published var worktrees: [Worktree] = []
    /// Per watched clone, nil when not a clone, so each keeps its side.
    @Published var branches: [(clone: String, branch: String?, sync: (ahead: Int, behind: Int)?)] = []
    @Published var lastFetch: Date?
    /// Kept while the dog runs, reset at restart, so a forgotten filter can't hide PRs for long.
    @Published var filter: Set<Int> = [0, 1, 2]
    @Published var showWorktrees = false
    /// Into PR rows, then worktrees while expanded; nil until an arrow key or ⌃⌥P.
    @Published var pick = RowPick()
    var cursor: Int? { pick.index(in: walk) }
    /// "C" mode: digits pick a Chrome profile instead of toggling filters.
    @Published var choosingProfile = false
    @Published var showKeys = false
    @Published var showMemo = false { didSet { if !showMemo { editingMemo = false } } }
    @Published var editingMemo = false
    /// The card at the end of the island's Home, turned by its dots, a click or a scroll.
    @Published var homeCard = HomeCard(saved: UserDefaults.standard.string(forKey: "homeCard"), homeMemo: UserDefaults.standard.object(forKey: "homeMemo") as? Bool) {
        didSet {
            guard homeCard != oldValue else { return }
            UserDefaults.standard.set(homeCard.rawValue, forKey: "homeCard")
            fetchUsage()
        }
    }
    var homePages: [HomeCard] { HomeCard.pages(note: Part.memo.isOn, usage: Part.usage.isOn) }
    /// Alone on Home, the card has nothing to give room to and stays.
    var canHideCard: Bool { Part.linear.isOn || Part.github.isOn || Part.calendar.isOn }
    var shownCard: HomeCard? { homeCard.shown(among: homePages, canHide: canHideCard) }
    var cardPages: [CardPage] { CardPage.pages(of: homePages) }
    var cardPage: CardPage { shownCard == .usage ? .usage(usageDrawing) : .note }
    @Published var usage: UsageReport?
    /// Why there is no usage to show, or none newer.
    @Published var usageNote: String?
    @Published var usageLook = UsageLook(rawValue: UserDefaults.standard.string(forKey: "usageLook") ?? "") ?? .surprise {
        didSet { UserDefaults.standard.set(usageLook.rawValue, forKey: "usageLook") }
    }
    /// The one on show until the island opens again.
    @Published var usageDrawing = UsageLook.walk
    private var lastDrawing: UsageLook?
    private var usageRun: HachiRun?
    private var usageAsked: Date?
    private var usageStopped = false
    /// Reread whenever the panel opens, so edits made in Shoji show up.
    @Published var memo = loadMemo() { didSet { if editingMemo && memo != oldValue { saveMemo(memo) } } }
    @Published var showActions = false
    @Published var browser = Browser.current { didSet { Browser.current = browser } }
    @Published var editor = Editor.current { didSet { Editor.current = editor } }
    @Published var countdown = Countdown.current { didSet { Countdown.current = countdown; onChange() } }
    @Published var form = DogForm.current { didSet { DogForm.current = form; formChanged() } }
    @Published var dogPlace = DogPlace.current { didSet { DogPlace.current = dogPlace; formChanged() } }
    var dogInBar: Bool { dogPlace == .menuBar }
    /// The island's; it rests at `.ears`, where it also stays while the dropdown is in use.
    @Published var stage = NorenStage.ears {
        didSet {
            guard stage != oldValue else { return }
            pick.id = nil
            choosingProfile = false
            showActions = false
            showMemo = stage == .tray(.memo)
            showWorktrees = stage == .tray(.worktrees)
            if oldValue == .ask { leftAsk() }
            if oldValue == .translate { translation = nil }
        }
    }
    @Published var chromeProfiles: [ChromeProfile] = []
    /// Reread whenever the panel opens.
    @Published var keyGroups = PersonalKeys.load()
    @Published var meeting: Meeting?
    @Published var calendarAllowed = false
    /// Whether a token was found at the last fetch.
    @Published var githubConnected = true
    @Published var linearConnected = true
    /// Only while the panel is open from ⌃⌥T.
    @Published var translation: ClipTranslation?
    var onChange: () -> Void = {}
    var dismiss: () -> Void = {}
    var openSettings: (SettingsTab) -> Void = { _ in }
    var formChanged: () -> Void = {}
    var leftAsk: () -> Void = {}
    /// Opens the island at a stage, from a press on the island itself.
    var summon: (NorenStage) -> Void = { _ in }
    /// A press beside the open island, which is a click elsewhere.
    var away: () -> Void = {}

    private static let time: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()
    var fetchTime: String { lastFetch.map { Self.time.string(from: $0) } ?? "—" }
    /// Amber while you're asked yourself, green for your team, the dog's own colour otherwise.
    var collar: NSColor? { counts[0] > 0 ? collarMine : counts[1] > 0 ? collarTeam : nil }

    var visible: [[PR]] { groups.map { $0.filter { !ignored.contains($0.slug) } } }
    var counts: [Int] { visible.map(\.count) }
    /// Your own PRs with their approval, ready to merge.
    var approved: Int { visible[2].count { $0.reviewDecision == "APPROVED" } }
    var rows: [(group: Int, pr: PR)] {
        visible.enumerated().filter { filter.contains($0.offset) }.flatMap { g in g.element.map { (g.offset, $0) } }
    }

    func fetch() {
        guard !isDemo else { return }
        // Separate from the GitHub fetch, so a Linear outage never blanks the PR counts. Parts switched off aren't fetched.
        if Part.linear.isOn {
            fetchLinear { status, error in
                DispatchQueue.main.async {
                    self.linear = status
                    self.linearError = error
                    self.linearConnected = status != nil || error != nil
                    self.onChange()
                }
            }
        } else {
            linear = nil
            linearError = nil
        }
        guard Part.github.isOn else {
            groups = [[], [], []]
            error = nil
            onChange()
            return
        }
        fetchPRs { groups, error in
            DispatchQueue.main.async {
                self.githubConnected = groups != nil || error != nil
                if let groups { self.groups = groups; self.lastFetch = Date() }
                if !self.githubConnected { self.groups = [[], [], []] }
                self.error = error
                self.ignored = loadIgnored()
                self.onChange()
            }
        }
    }

    func pickUsageDrawing() {
        usageDrawing = usageLook.pick(after: lastDrawing)
        lastDrawing = usageDrawing
    }

    /// A drawing turned to is for this opening only: the choice in Settings stays.
    func turnCard(to page: CardPage) {
        guard case .usage(let look) = page else { homeCard = .note; return }
        usageDrawing = look
        lastDrawing = look
        homeCard = .usage
    }

    /// Asks Claude Code itself, which has the login: `/usage` is answered by the CLI, not the model, so it costs nothing.
    /// Only for an open island, as nothing shows it otherwise, and at most once a minute: Claude limits how often it answers.
    func fetchUsage(evenIfFresh: Bool = false) {
        guard !isDemo, Part.usage.isOn, shownCard != .hidden, stage.isOpen, usageRun == nil, !usageStopped else { return }
        if !evenIfFresh, let usageAsked, Date().timeIntervalSince(usageAsked) < 60, usage?.isOver(now: Date()) != true { return }
        usageAsked = Date()
        do {
            // Safe mode leaves out hooks and MCP servers, which would only slow it down.
            usageRun = try HachiRun(command: "claude -p --safe-mode --no-session-persistence --output-format json", question: "/usage",
                                    environment: ProcessInfo.processInfo.environment.forCommands, timeout: .seconds(30)) { [weak self] code, output in
                self?.usageAnswered(code, output)
            }
        } catch {
            usageNote = error.localizedDescription
        }
    }

    private func usageAnswered(_ code: Int32?, _ output: String) {
        usageRun = nil
        switch UsageAnswer(json: output) {
        case .report(let report):
            usage = report
            usageNote = nil
        case .prompted:
            usageStopped = true
            usageNote = "This Claude Code can't tell its usage"
        case .nothing:
            usageNote = code == 127 ? "Claude Code not found" : code == nil ? "Claude didn't answer" : "No usage from Claude right now"
        }
    }

    /// Republishing an unchanged meeting is what redraws the countdown every minute.
    func refreshMeeting() {
        guard !isDemo else { return onChange() }
        calendarAllowed = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        meeting = nextMeeting()
        onChange()
    }

    func refreshBranches() {
        guard !isDemo else { return }
        // The last counts stay while git recounts, if the branch is the same, so nothing flickers.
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
    /// 1-based, as numbered in the Chrome module and the footer's profile menu.
    func launchProfile(_ number: Int) {
        guard chromeProfiles.indices.contains(number - 1) else { return }
        chromeProfiles[number - 1].launch()
        dismiss()
    }

    /// A fresh window; opening a folder would only raise one already showing it. The first run asks to control Finder.
    func newFinderWindow() {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\"\nmake new Finder window\nactivate\nend tell")?.executeAndReturnError(&error)
        if error != nil { NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser) }
        dismiss()
    }

    /// macOS brings Shoji forward only if the dog yields to it.
    func openShoji() {
        dismiss()
        if let shojiID { NSApp.yieldActivation(toApplicationWithBundleIdentifier: shojiID) }
        NSWorkspace.shared.openApplication(at: shojiURL, configuration: NSWorkspace.OpenConfiguration())
    }

    func openMemoInTextEdit() {
        if !FileManager.default.fileExists(atPath: SharedFiles.memo.path(percentEncoded: false)) { saveMemo(memo) }
        SharedFiles.openInTextEdit(SharedFiles.memo)
        dismiss()
    }

    func solo(_ group: Int) { filter = filter == [group] ? [0, 1, 2] : [group] }

    /// Each result checks its press's id, so a late answer never covers a newer press.
    /// Password managers mark what they copy as concealed or transient; that is never shown nor sent.
    func translateClipboard() {
        let types = NSPasteboard.general.types ?? []
        if types.contains(.init("org.nspasteboard.ConcealedType")) || types.contains(.init("org.nspasteboard.TransientType")) {
            translation = ClipTranslation(note: "The clipboard holds a hidden item, such as a password")
            return
        }
        translate(NSPasteboard.general.string(forType: .string) ?? "")
    }

    func translate(_ clipboard: String) {
        var text = clipboard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { translation = ClipTranslation(note: "Nothing to translate: copy some text first"); return }
        let clipped = text.count > translateLimit
        if clipped { text = String(text.prefix(translateLimit)) }
        let press = ClipTranslation(source: text, clipped: clipped)
        translation = press
        Task {
            let result = await translateOnDevice(text)
            guard translation?.id == press.id else { return }
            translation?.language = result.language
            translation?.text = result.text
            translation?.note = result.note
        }
    }

    func askGoogle() {
        guard let t = translation, !t.source.isEmpty, t.google == nil, !t.askingGoogle else { return }
        translation?.askingGoogle = true
        translation?.googleNote = nil
        Task {
            let result = await translateWithGoogle(t.source)
            guard translation?.id == t.id else { return }
            translation?.askingGoogle = false
            translation?.google = result.text
            translation?.googleNote = result.error
        }
    }

    /// Opened empty with the text on the clipboard, so it stays out of the browser's history.
    func openGoogleTranslate() {
        if let t = translation {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(t.source, forType: .string)
        }
        browser.open(googleTranslateURL)
        dismiss()
    }

    /// Apple's, else Google's.
    func copyTranslation() {
        guard let text = translation?.text ?? translation?.google else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// The PR rows the arrows walk before any worktrees; a tab of the island walks its own list only, and a failed fetch hides them.
    var cursorPRs: Int { error != nil ? 0 : stage == .ears || stage == .tray(.reviews) ? rows.count : 0 }
    private var walk: [String] { (cursorPRs > 0 ? rows.map(\.pr.slug) : []) + (showWorktrees ? worktrees.map(\.path) : []) }
    func move(_ step: Int) { pick.move(step, in: walk) }
    func openCursor() {
        guard let c = cursor else { return }
        if c < cursorPRs { open(rows[c].pr.url) } else { open(worktrees[c - cursorPRs]) }
    }
    func copyCursorLink() {
        guard let c = cursor, c < cursorPRs else { return }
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
    var size: CGFloat = 10
    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.system(size: 8, weight: .bold)) }
            Text(verbatim: text).font(.system(size: size, weight: .semibold).monospacedDigit()).lineLimit(1)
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
    var icon: NSImage?
    var size: CGFloat = 34
    var action: () -> Void = {}
    private let hover = State(initialValue: false)

    var body: some View {
        Button(action: action) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().frame(width: size * 0.62, height: size * 0.62)
                } else {
                    Image(systemName: symbol).font(.system(size: size * 0.38, weight: .semibold))
                }
            }
                .frame(width: size, height: size)
                .background(Circle().fill(Color.primary.opacity(hover.wrappedValue ? 0.08 : 0)))
                .modifier(Card(shape: Circle()))
        }
        .buttonStyle(.plain)
        .onHover { hover.wrappedValue = $0 }
    }
}

/// Each module is its own glass over the desktop, with a hairline edge; outlined more while it's the only filter.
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
    @Environment(\.onIsland) private var onIsland
    func body(content: Content) -> some View {
        let edged = content.overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
        if panelGlass && !onIsland {
            // Glass behind the content, not on it, which would blend the content's own text and icons into the backdrop.
            edged.background(Color.clear.glassEffect(moduleGlass, in: shape))
        } else {
            edged.background(shape.fill(Color.white.opacity(onIsland ? 0.1 : 0.14)))
        }
    }
}
extension EnvironmentValues {
    /// Inside Noren, which is black like the notch it grows from: its modules are raised surfaces, with no glass to see through.
    @Entry var onIsland = false
}
extension View {
    func module(_ padding: CGFloat = 12, selected: Bool = false) -> some View {
        modifier(Module(padding: padding, selected: selected))
    }
}

/// A soft shade behind the modules, so the panel sits on a calmer patch of whatever it opens over.
struct Shade: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(Color.black.opacity(shadeStrength))
            // Inset and blur keep the fade inside the window, or its edge clips it into a straight line.
            .padding(14)
            .blur(radius: 6)
    }
}

/// Home's card: its pages slide inside it, by a scroll, a click or its dots.
struct CardPages<Page: View>: View {
    @ObservedObject var s: Store
    let shown: CardPage
    let pages: [CardPage]
    @ViewBuilder let page: (CardPage) -> Page
    @State private var position = ScrollPosition()
    /// Only the user's scroll turns the saved page; layout moves the content too.
    @State private var isScrolled = false
    /// The page the scroll is at: a turn it made itself needs no following.
    @State private var index: Int?

    var body: some View {
        GeometryReader { box in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(pages, id: \.self) { item in
                        page(item)
                            .frame(width: box.size.width, height: box.size.height)
                            .accessibilityHidden(item != shown)
                    }
                }
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.never)
            .scrollDisabled(pages.count < 2)
            .scrollPosition($position)
            // The page it opens on; the position alone is ignored until the first scroll.
            .defaultScrollAnchor(UnitPoint(x: 0.5, y: CGFloat(pages.firstIndex(of: shown) ?? 0) / CGFloat(max(pages.count - 1, 1))))
            .onScrollPhaseChange { _, phase in
                if phase == .interacting || phase == .tracking { isScrolled = true }
                if phase == .idle { isScrolled = false }
            }
            .onScrollGeometryChange(for: Int.self) { Int(($0.contentOffset.y / max($0.containerSize.height, 1)).rounded()) } action: { _, new in
                index = new
                if isScrolled, pages.indices.contains(new) { s.turnCard(to: pages[new]) }
            }
            .onChange(of: shown) { _, shown in
                // A click while a scroll still settles is followed too.
                guard let page = pages.firstIndex(of: shown), !(isScrolled && page == index) else { return }
                withAnimation(.snappy(duration: 0.25)) { position.scrollTo(y: CGFloat(page) * box.size.height) }
            }
        }
    }
}

/// Inline Markdown while reading, raw text while editing; anything bigger goes to TextEdit.
struct MemoSection: View {
    @ObservedObject var s: Store
    private let focused = FocusState<Bool>()
    private let textHeight = State(initialValue: CGFloat(18))
    private let maxHeight: CGFloat = 200   // about twelve lines, then it scrolls
    /// Monospaced characters that fit across: the dropdown's width, or the island's.
    var columns = 38
    /// The island's Memo tab: always open, with no row to fold it.
    var isBare = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isBare { header }
            if s.showMemo { text }
        }
    }

    private var header: some View {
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
    }

    private var text: some View {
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
        .padding(.horizontal, 8).padding(.top, isBare ? 6 : 2).padding(.bottom, 5)
    }

    private var firstLine: String? {
        s.memo.split(separator: "\n").lazy.map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
    }

    /// Lines as drawn, counting wraps.
    private var visualLines: Int {
        s.memo.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, ($1.count + columns - 1) / columns) }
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

/// Apple's translation of the clipboard on top, the original below, and Google's only after a click.
struct TranslationSection: View {
    @ObservedObject var s: Store
    let t: ClipTranslation
    private let textHeight = State(initialValue: CGFloat(18))
    private let maxHeight: CGFloat = 220

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "character.bubble").font(.system(size: 11, weight: .semibold))
                Text(verbatim: t.text != nil ? "\(t.language ?? "") → English" : t.language ?? "Translate")
                Spacer()
                if t.text != nil || t.google != nil {
                    Button { s.copyTranslation() } label: { Text("Copy  ⌘C") }.buttonStyle(.plain).help("Copy the translation")
                }
            }
            .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)

            if let text = t.text {
                // Measured, as the memo is, so a long translation scrolls instead of growing past the screen.
                ScrollView {
                    Text(verbatim: text).font(.system(size: 13.5)).frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { textHeight.wrappedValue = $0 }
                }
                .scrollIndicators(.never)
                .frame(height: min(textHeight.wrappedValue, maxHeight))
            } else {
                Text(verbatim: t.note ?? "Translating…").font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !t.source.isEmpty {
                Text(verbatim: t.source).font(.system(size: 11)).foregroundStyle(.tertiary).lineLimit(3)
                    .help(t.clipped ? "The first \(translateLimit) characters" : "")
                Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5)
                google
            }
        }
        .module(12)
    }

    @ViewBuilder private var google: some View {
        if let text = t.google {
            VStack(alignment: .leading, spacing: 3) {
                Text("Google").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.tertiary)
                Text(verbatim: text).font(.system(size: 12.5)).foregroundStyle(.secondary).lineLimit(12)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if let error = t.googleNote {
            HStack(spacing: 6) {
                Text(verbatim: error).foregroundStyle(.tertiary).lineLimit(1)
                Spacer()
                Button { s.openGoogleTranslate() } label: { Text("Open Google Translate, ⌘V there").underline() }.buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 10.5))
        } else {
            HStack {
                Spacer()
                Button { s.askGoogle() } label: { Text(t.askingGoogle ? "Asking Google…" : "Translate using Google").underline(!t.askingGoogle) }
                    .buttonStyle(.plain).disabled(t.askingGoogle)
                    .help("Sends this text to Google")
            }
            .font(.system(size: 10.5)).foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Panel

struct PanelView: View {
    @ObservedObject var s: Store
    /// A tab of the island; nil in the dropdown.
    var tab: NorenTab?

    var body: some View {
        if let tab { tray(tab) } else { dropdown }
    }

    /// The same modules across the island, whose top row has the dog, the time and the footer's buttons.
    @ViewBuilder private func tray(_ tab: NorenTab) -> some View {
        if s.choosingProfile {
            profileList
        } else {
            switch tab {
            case .home: home
            case .reviews: prList
            case .worktrees:
                VStack(alignment: .leading, spacing: 0) {
                    worktreeItems
                    if s.worktrees.isEmpty { Text("No worktrees").font(.system(size: 12)).foregroundStyle(.secondary).padding(8) }
                }
                .module(6)
            case .memo: MemoSection(s: s, columns: 96, isBare: true).module(6)
            case .keys: keysList(columns: 4)
            }
        }
    }

    private var home: some View {
        let github = Part.github.isOn, calendar = Part.calendar.isOn
        let card = s.shownCard
        return HStack(alignment: .top, spacing: 10) {
            if Part.linear.isOn { hero.frame(width: 168) }
            if github || calendar {
                VStack(spacing: 10) {
                    if github && s.githubConnected {
                        HStack(spacing: 10) { ForEach(0..<3, id: \.self) { stat($0) } }
                    } else if github {
                        HoverRow(action: { s.openSettings(.connections) }) { notConnected("GitHub").font(.system(size: 12)) }
                            .module(8)
                            .help("Connect GitHub in Settings")
                    }
                    if calendar { meetingTile }
                }
            } else if !Part.linear.isOn && s.homePages.isEmpty {
                Text("Nothing here is switched on in Settings").font(.system(size: 12)).foregroundStyle(.secondary).padding(8)
            }
            // The island keeps its width: the tiles give the card its room.
            if let card, card != .hidden { homeCard.frame(width: 168).transition(.opacity) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .trailing) {
            if let card {
                let dots = s.homePages + (s.canHideCard ? [.hidden] : [])
                if dots.count > 1 { cardDots(dots, card).offset(x: 11) }
            }
        }
    }

    private var homeCard: some View {
        let pages = s.cardPages, turns = pages.count > 1
        // A click turns the card as a scroll does; a memo with no other page is edited instead.
        let turn = {
            if turns {
                let isDrawn = s.usage.map { !$0.isOver(now: Date()) } ?? false
                withAnimation(.snappy(duration: 0.25)) { s.turnCard(to: s.cardPage.next(among: pages, only: isDrawn ? nil : s.usageDrawing)) }
            } else {
                s.stage = .tray(.memo)
                s.editingMemo = true
            }
        }
        return CardPages(s: s, shown: s.cardPage, pages: pages) { page in
            Group {
                if case .usage(let look) = page { UsageCard(s: s, look: look) } else { memoPage.help(turns ? "Memo (M)" : "Memo (M): click to edit") }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: turn)
            .accessibilityAddTraits(.isButton).accessibilityHint(turns ? "Shows the next page" : "").accessibilityAction(.default, turn)
        }
        .frame(minHeight: s.homePages.contains(.usage) ? UsageCard.height : 61)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .module(0)
    }

    /// In the island's margin, where they stay whether the card shows or not. The page on show is the longer dot; the
    /// hollow one tucks the card away.
    private func cardDots(_ dots: [HomeCard], _ card: HomeCard) -> some View {
        VStack(spacing: 0) {
            ForEach(dots, id: \.self) { dot in
                let isOn = dot == card
                let name = dot == .note ? "Memo" : dot == .usage ? "Claude usage" : "Hide the card"
                Button { withAnimation(.snappy(duration: 0.25)) { s.homeCard = dot } } label: {
                    Group {
                        if dot == .hidden {
                            Circle().strokeBorder(Color.white.opacity(isOn ? 0.85 : 0.4), lineWidth: 1).frame(width: 5, height: 5)
                        } else {
                            Capsule().fill(Color.white.opacity(isOn ? 0.8 : 0.3)).frame(width: 4, height: isOn ? 10 : 4)
                        }
                    }
                    .frame(width: 10, height: 14).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(name)
                .accessibilityLabel(name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    /// The memo's first lines, as many as the tiles beside it are tall.
    private var memoPage: some View {
        let text = s.memo.trimmingCharacters(in: .whitespacesAndNewlines)
        return GeometryReader { box in
            Group {
                if text.isEmpty {
                    Text("Nothing yet").foregroundStyle(.tertiary)
                } else {
                    Text((try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                         ?? AttributedString(text))
                        .foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 11.5))
            .lineLimit(max(1, Int(box.size.height / 14)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(10)
        .accessibilityElement().accessibilityLabel("Memo").accessibilityValue(text)
    }

    private var dropdown: some View {
        VStack(spacing: 10) {
            if let t = s.translation { TranslationSection(s: s, t: t) }
            HStack(spacing: 10) {
                hero
                if Part.github.isOn && s.githubConnected { VStack(spacing: 10) { stat(0); stat(1) } }
            }
            if Part.calendar.isOn { meetingTile }
            if Part.github.isOn || (Part.branches.isOn && s.branches.contains { $0.branch != nil }) { prList }
            if showsWorktrees || Part.memo.isOn { worktreeList }
            if s.choosingProfile { profileList.transition(.opacity.combined(with: .move(edge: .bottom))) }
            if s.showKeys { keysList(columns: 2).transition(.opacity.combined(with: .move(edge: .bottom))) }
            footer.padding(.top, 2)
        }
        .foregroundStyle(ink.title, ink.detail, ink.hint)
        // The margin holds the shade's soft edge; the modules themselves stay 316pt wide.
        .padding(20)
        .frame(width: 356)
        .background(Shade())
    }

    /// The dog, its collar telling the PR state, over Linear's inbox count and assigned work.
    private var hero: some View {
        let l = s.linear, linearOn = Part.linear.isOn
        let label = l == nil && s.linearError != nil ? "Linear error" : "Linear"
        return VStack(alignment: .leading, spacing: 2) {
            if tab == nil {
                HStack(alignment: .top) {
                    Dog(height: 34, collar: s.collar)
                    Spacer(minLength: 0)
                    Text(verbatim: s.fetchTime).font(.system(size: 10).monospacedDigit()).foregroundStyle(.tertiary)
                        .help("Last updated")
                }
            }
            Spacer(minLength: 0)
            if linearOn && !s.linearConnected {
                notConnected("Linear")
            } else if linearOn {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: l.map { "\($0.unread)" } ?? "—").font(.system(size: 30, weight: .semibold, design: .rounded))
                    Text(verbatim: label).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                if let l { workload(l) }
            }
        }
        .frame(maxHeight: .infinity, alignment: .leading)
        .module()
        .contentShape(Rectangle())
        .onTapGesture {
            if linearOn && !s.linearConnected { s.openSettings(.connections) } else if linearOn, let url = linearInboxURL { s.open(url) }
        }
        .help(linearOn ? s.linearConnected ? s.linearError ?? "Linear inbox" : "Connect Linear in Settings" : "")
    }

    /// What an unconnected part leaves in its place; a click opens Settings.
    private func notConnected(_ name: String) -> some View {
        Text("\(name) not connected").font(.system(size: 11)).foregroundStyle(.tertiary).lineLimit(1)
    }

    private var showsWorktrees: Bool { Part.worktrees.isOn && !worktreesDir.isEmpty }

    /// Linear's own status glyphs. All three always show, so numbers keep their place; snoozed only when non-zero.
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
                HStack(spacing: 4) {
                    Text(style.name).font(.system(size: 11)).foregroundStyle(.secondary)
                    if group == 2, s.approved > 0 {
                        Chip(text: "\(s.approved)", fill: .systemGreen, size: 11)
                            // Its padding would lift this tile's number above the other two's.
                            .padding(.vertical, -1)
                            .help("\(s.approved) approved").accessibilityLabel("\(s.approved) approved")
                    }
                }
                .fixedSize()
            }
        }
        // From zero, so the tiles share the row equally whatever the chip adds to one.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .frame(height: 41)
        .module(10, selected: s.filter == [group])
        .contentShape(Rectangle())
        .onTapGesture {
            guard tab != nil else { return s.solo(group) }
            s.filter = [group]
            s.stage = .tray(.reviews)
        }
    }

    private var meetingTile: some View {
        let m = s.meeting, stage = MeetingStage(m)
        // Lit in the countdown's colour from its first stage, which has a plain dark glyph.
        let tint = stage?.color.map { Color(nsColor: $0) }
        return HStack(spacing: 10) {
            Image(systemName: "calendar").font(.system(size: 13, weight: .semibold))
                .foregroundStyle(stage == nil ? ink.detail : tint ?? Color.black.opacity(0.75))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(stage == nil ? 0.14 : 0.95)))
            Text(verbatim: m?.title ?? (s.calendarAllowed ? "No meetings in the next 24 h" : "Calendar not allowed"))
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
            guard s.calendarAllowed else { return s.openSettings(.connections) }
            CalendarClick.open()
            s.dismiss()
        }
        .help(m?.title ?? (s.calendarAllowed ? "Calendar" : "Allow calendar access in Settings"))
    }

    private var prList: some View {
        VStack(alignment: .leading, spacing: 4) {
            if Part.github.isOn && !s.githubConnected {
                HoverRow(action: { s.openSettings(.connections) }) { notConnected("GitHub").font(.system(size: 12)) }
                    .help("Connect GitHub in Settings")
            } else if Part.github.isOn {
                prContent
            }
            if Part.branches.isOn && s.branches.contains(where: { $0.branch != nil }) { branchLine }
        }
        .module(8)
    }

    @ViewBuilder private var prContent: some View {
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
    }

    /// The first two clones' branches, left and right; `main` dimmer, so a forgotten feature branch stands out.
    private var branchLine: some View {
        HStack(spacing: 10) {
            ForEach(Array(s.branches.prefix(2).enumerated()), id: \.offset) { index, b in
                if index == 1 { Spacer(minLength: 0) }
                if let branch = b.branch {
                    // Never trimmed and always bright: being behind is the news.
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
        // A checklist: outlined is in, greyed out is left out.
        .foregroundStyle(on ? .primary : .tertiary)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Capsule().fill(on ? .clear : Color.primary.opacity(0.10)))
        .overlay(Capsule().strokeBorder(on ? Color.secondary.opacity(0.45) : .clear, lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture { s.toggle(group) }
    }

    private var rowStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(s.rows, id: \.pr.slug) { row in
                prRow(row, highlighted: s.pick.id == row.pr.slug)
            }
            // Only when the fetch limit may have cut a list short.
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

    private func prRow(_ row: (group: Int, pr: PR), highlighted: Bool) -> some View {
        HoverRow(highlighted: highlighted, action: { s.open(row.pr.url) }) {
            HStack(spacing: 7) {
                // Approval only matters on your own PRs.
                Chip(text: row.pr.chipText, symbol: groupStyle[row.group].chipSymbol,
                     fill: row.group == 2 ? row.pr.approvalFill : nil)
                    // The title gives way, never the chip: one sharing the row's width wraps onto a second line.
                    .layoutPriority(1)
                Text(verbatim: row.pr.title).lineLimit(1).truncationMode(.tail)
                // The island has the width for the lines it changes; the dropdown keeps them for the tooltip.
                if tab != nil, let added = row.pr.additions, let removed = row.pr.deletions, added + removed > 0 {
                    Spacer(minLength: 4)
                    HStack(spacing: 5) {
                        Text(verbatim: "+\(added)").foregroundStyle(Color.green.opacity(0.75))
                        Text(verbatim: "−\(removed)").foregroundStyle(Color.red.opacity(0.75))
                    }
                    .font(.system(size: 10.5).monospacedDigit()).fixedSize()
                    .accessibilityElement().accessibilityLabel("\(added) lines added, \(removed) removed")
                }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .help([row.pr.title, row.pr.sizeText].compactMap { $0 }.joined(separator: "  "))
        .contextMenu {
            Button("Ignore this PR") { s.ignore(row.pr) }
            Button("Copy link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(row.pr.url, forType: .string)
            }
        }
    }

    private var worktreeList: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsWorktrees { worktreeRows }
            if showsWorktrees && Part.memo.isOn {
                Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5).padding(.horizontal, 8).padding(.vertical, 2)
            }
            if Part.memo.isOn { MemoSection(s: s) }
        }
        .module(6)
    }

    @ViewBuilder private var worktreeRows: some View {
        HoverRow(action: { withAnimation(.snappy(duration: 0.2)) { s.showWorktrees.toggle() } }) {
            HStack(spacing: 6) {
                Text("Worktrees").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                Text(verbatim: "\(s.worktrees.count)").font(.system(size: 11.5)).foregroundStyle(.tertiary)
                Spacer()
                // No chevron with nothing to expand.
                if !s.worktrees.isEmpty {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(s.showWorktrees ? 90 : 0))
                }
            }
        }
        if s.showWorktrees { worktreeItems }
    }

    private var worktreeItems: some View {
        ForEach(s.worktrees, id: \.path) { tree in
            HoverRow(highlighted: s.pick.id == tree.path, action: { s.open(tree) }) {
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

    private var profileList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("Chrome").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                Text("press a number").font(.system(size: 11.5)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            if s.chromeProfiles.isEmpty {
                Text("Run scripts/sync-chrome-profiles to list profiles")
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

    /// Caps in a fixed lane, so the labels line up.
    private func keysList(columns: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array((s.keyGroups.groups + [DogbarKeys.panel]).enumerated()), id: \.offset) { _, group in
                VStack(alignment: .leading, spacing: 5) {
                    Text(group.title).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.tertiary)
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                        ForEach(Array(stride(from: 0, to: group.keys.count, by: columns)), id: \.self) { i in
                            GridRow {
                                ForEach(Array(group.keys[i..<min(i + columns, group.keys.count)].enumerated()), id: \.offset) { _, item in
                                    HStack(spacing: 7) {
                                        Text(verbatim: item.caps).font(.system(size: 10.5, weight: .medium))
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
            if s.keyGroups.hidden > 0 {
                Text("\(s.keyGroups.hidden) more in your lists").font(.system(size: 10.5)).foregroundStyle(.tertiary)
            }
        }
        .module(12)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if Browser.chrome.installed {
                Menu {
                    if s.chromeProfiles.isEmpty {
                        Text("Run scripts/sync-chrome-profiles to list profiles")
                    }
                    ForEach(Array(s.chromeProfiles.enumerated()), id: \.element) { index, profile in
                        Button(index < 9 ? "\(index + 1)   \(profile.name)" : profile.name) { s.launchProfile(index + 1) }
                    }
                } label: { CircleButton(symbol: "person.crop.circle") }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .help("Open Chrome in a profile")
            }
            CircleButton(symbol: "macwindow", icon: shojiMark) { s.openShoji() }
                .help("Shoji (S)")
            CircleButton(symbol: "keyboard") { withAnimation(.snappy(duration: 0.2)) { s.showKeys.toggle() } }
                .help("Shortcuts (K)")
            Spacer()
            // Rare (the panel refreshes itself), so folded behind one button, which makes quitting two deliberate clicks.
            if s.showActions {
                CircleButton(symbol: "gearshape") { s.openSettings(.dogbar) }.help("Settings (⌘,)")
                    .transition(.scale.combined(with: .opacity))
                CircleButton(symbol: "arrow.clockwise") { s.fetch() }.help("Refresh")
                    .transition(.scale.combined(with: .opacity))
                CircleButton(symbol: "power") { s.dismiss(); quitAll() }.help("Quit Dogbar and Shoji")
                    .transition(.scale.combined(with: .opacity))
            } else {
                CircleButton(symbol: "ellipsis") { withAnimation(.snappy(duration: 0.2)) { s.showActions = true } }
                    .help("Settings, refresh, quit")
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 4)
    }
}
