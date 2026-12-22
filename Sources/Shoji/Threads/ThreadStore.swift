import CoreGraphics
import Foundation
import Observation
import OSLog

@MainActor @Observable
final class ThreadStore {
    private(set) var threads: [ShojiThread] {
        didSet { scheduleSave() }
    }
    private(set) var activities: [UUID: ThreadActivity]
    private(set) var fullLayout: PaneLayout {
        didSet { scheduleSave() }
    }
    /// One column of at most two rows. Not saved: each time the window narrows, it starts from the full form's right edge.
    private(set) var compactLayout = PaneLayout()
    /// The narrow form (Split View beside an editor), with its own panes.
    var isCompact = false {
        didSet {
            guard isCompact != oldValue else { return }
            if isCompact {
                showsHub = false
                let ids = fullLayout.rightEdge
                compactLayout.root = ids.count < 2 ? ids.first.map { .pane(id: $0) } : .split(axis: .rows, ratio: 0.5, first: .pane(id: ids[0]), second: .pane(id: ids[1]))
                compactLayout.maximizedPaneId = nil
            }
            if layout.root == nil {
                layout.show(focusedThreadId ?? (recentThreadIds + shelfOrder.map(\.id)).first ?? UUID(), replacing: nil)
            }
            let visible = layout.visiblePanes
            focusRequest = focusedPaneId.flatMap { visible.contains($0) ? $0 : nil } ?? visible.first
        }
    }
    /// The panes of the form on screen.
    var layout: PaneLayout {
        get { isCompact ? compactLayout : fullLayout }
        set { if isCompact { compactLayout = newValue } else { fullLayout = newValue } }
    }
    /// A thread's pane or an empty one.
    private(set) var focusedPaneId: UUID?
    var focusedThreadId: UUID? {
        focusedPaneId.flatMap { activities[$0] == nil ? nil : $0 }
    }
    /// Most recently focused first.
    private(set) var recentThreadIds: [UUID] = []
    /// A pane that should take keyboard focus once it is on screen; asking for one leaves the Hub.
    private(set) var focusRequest: UUID? {
        didSet { if focusRequest != nil, showsHub { showsHub = false } }
    }
    /// Full form only. No terminal has focus while it shows; leaving gives it back.
    var showsHub = false {
        didSet {
            guard showsHub != oldValue else { return }
            if showsHub {
                focusRequest = nil
            } else if focusRequest == nil {
                let visible = layout.visiblePanes
                focusRequest = focusedPaneId.flatMap { visible.contains($0) ? $0 : nil } ?? visible.first
            }
        }
    }
    /// The last go-to that landed on a pane already on screen; that pane glows.
    private(set) var paneGlow: PaneGlow?
    /// A busy thread the user asked to close; the window confirms before `close` runs.
    var closeRequest: UUID?
    /// A card's Rename…; the window asks for the name.
    var renameRequest: UUID?
    /// ⌃Tab in progress (⌃ still held).
    private(set) var recentSwitch: RecentSwitch?
    /// ⌘ (or ⌥⌘) held on its own: every card with a key shows it.
    var showsCardNumbers = false
    /// An unseen finished turn wants you too, not just its quiet tick.
    var hachiOnFinish = true
    /// Agents unused for `sleepAfter` are put to sleep (Settings › Shoji).
    var sleepsIdleAgents = true
    /// Three days, so a weekend away doesn't put everything to sleep.
    static let sleepAfter: TimeInterval = 3 * 24 * 60 * 60
    /// `lastActive` moves in steps, so typing doesn't rewrite `threads.json` and redraw the cards per key.
    static let activeStep: TimeInterval = 10 * 60
    /// False while another app is in front, when even the focused pane is out of sight.
    var isAppActive = true {
        didSet {
            guard isAppActive, !oldValue else { return }
            if let focusedThreadId { focus(focusedThreadId) }
            if askIsKey, let askId { focus(askId) }
        }
    }
    /// The Ask box's chat (⌘L): a thread like any other but in its own window, off the shelf and the panes until kept.
    private(set) var askId: UUID?
    /// The chat's window has the keyboard.
    var askIsKey = false {
        didSet { if askIsKey, !oldValue, let askId { focus(askId) } }
    }
    /// Claude's command line has run; until then the chat's shell sits at a prompt that isn't its end.
    private var askHasStarted = false
    /// Bumped to bring the chat's window to the keyboard.
    private(set) var askFocusRequest = 0

    /// Kept current by `PaneGrid` so splits stay usable; zero (tests) allows any split.
    @ObservationIgnored var paneAreaSize = CGSize.zero
    static let minimumPaneSize = CGSize(width: 320, height: 160)

    /// Where `threads.json` lives; nil keeps everything in memory (tests, previews).
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init(threads: [ShojiThread], layout: PaneLayout = PaneLayout(), now: Date = .now, fileURL: URL? = nil) {
        var layout = layout
        if layout.root == nil { layout.root = .pane(id: UUID()) }
        self.threads = threads
        fullLayout = layout
        self.fileURL = fileURL
        activities = Dictionary(uniqueKeysWithValues: threads.map { ($0.id, ThreadActivity(launchedAt: now)) })
    }

    func thread(_ id: UUID) -> ShojiThread? {
        threads.first { $0.id == id }
    }

    func activity(for id: UUID) -> ThreadActivity {
        activities[id] ?? ThreadActivity(launchedAt: .now)
    }

    func apply(_ event: StatusEvent, at now: Date = .now) {
        guard let index = threads.firstIndex(where: { $0.id == event.threadId }),
              let current = activities[event.threadId]
        else { return }
        var activity = current
        let hadSession = threads[index].resumeId != nil
        if let agent = event.agent { activity.agent = agent }

        switch event.signal {
        case .launched:
            activity = ThreadActivity(launchedAt: now)
            if threads[index].lastActive == nil { threads[index].lastActive = now }
            // The launch already carried it to the prompt; nothing runs until the user presses Return.
            if threads[index].command != nil { threads[index].command = nil }
        case .directory(let path):
            activity.isIntegrated = true
            let folder = (path as NSString).abbreviatingWithTildeInPath
            if threads[index].folder != folder { threads[index].folder = folder }
        case .commandStarted(let line):
            activity.isIntegrated = true
            threads[index].command = line
            if event.threadId == askId { askHasStarted = true }
            // Only its own resume wakes it; anything else (`git pull`, `claude --version`) keeps its session to resume.
            if threads[index].isAsleep != nil, let resumeId = threads[index].resumeId, line.contains(resumeId) { threads[index].isAsleep = nil }
            activity.agent = Agent(commandLine: line)
            activity.detail = nil
            // An earlier agent's topic mustn't stick.
            activity.terminalTitle = nil
            // An agent waits at its own prompt until a hook says otherwise; anything else is running.
            activity.transition(to: activity.agent == nil ? .running : .idle, at: now)
        case .commandFinished(let code):
            // Whatever ran has ended, an agent included, so there is nothing left to resume, unless it sleeps.
            if threads[index].command != nil { threads[index].command = nil }
            if threads[index].resumeId != nil, threads[index].isAsleep != true {
                threads[index].resumeId = nil
                threads[index].resumeAgent = nil
            }
            activity.agent = nil
            activity.detail = nil
            activity.attention = 0
            // 130 is Ctrl-C: stopping a dev server on purpose isn't an error.
            activity.transition(to: code == 0 || code == 130 ? .idle : .exited(code: code), at: now)
        case .working(let sessionId, let step):
            activity.agent = activity.agent ?? .claude
            // Woken through an alias, which the command line doesn't name.
            if threads[index].isAsleep != nil { threads[index].isAsleep = nil }
            // Prompt and tool hooks only come from a session with content, so its id is safe to resume.
            if let sessionId, threads[index].resumeId != sessionId || threads[index].resumeAgent != activity.agent {
                threads[index].resumeId = sessionId
                threads[index].resumeAgent = activity.agent
            }
            activity.transition(to: .working, at: now)
            activity.detail = step
        case .needsYou(let message):
            activity.agent = activity.agent ?? .claude
            activity.transition(to: .needsYou, at: now)
            activity.detail = message
            activity.attention += 1
        case .finished:
            activity.transition(to: .done, at: now)
            activity.detail = nil
            activity.isUnseen = !isAtKeyboard(event.threadId)
        case .userInput where activity.status == .needsYou:
            // Typing into a waiting agent answers it; no hook fires until the approved tool finishes.
            activity.transition(to: .working, at: now)
            activity.detail = nil
        case .bell where activity.agent != nil && activity.status == .working:
            activity.transition(to: .needsYou, at: now)
            activity.attention += 1
        case .title(let title):
            // Agents prefix titles with spinner glyphs; keep the words so cards don't redraw per frame.
            activity.terminalTitle = String(title.drop { !$0.isLetter && !$0.isNumber })
        case .exited(let code):
            activity.isAlive = false
            activity.agent = nil
            activity.detail = nil
            activity.attention = 0
            if threads[index].command != nil { threads[index].command = nil }
            activity.transition(to: .exited(code: code), at: now)
        case .userInput, .bell:
            break
        }

        if activity != current {
            activities[event.threadId] = activity
        }
        switch event.signal {
        case .working, .needsYou, .finished:
            markActive(index, at: now)
        // The terminal's own replies to an agent's queries arrive as input too; keys need the pane at the keyboard.
        case .userInput where isAtKeyboard(event.threadId):
            markActive(index, at: now)
        case .commandFinished(let code) where event.threadId == askId && current.agent != nil && hadSession && [0, 130].contains(code),
             .exited(let code?) where event.threadId == askId && hadSession && [0, 130].contains(code):
            // Claude was quit after answering. After a crash, or with no session (a no to trusting the folder, no `claude`),
            // the window stays to show why.
            removeAsk()
        default:
            break
        }
    }

    private func isAtKeyboard(_ id: UUID) -> Bool {
        isAppActive && (id == askId ? askIsKey : focusedThreadId == id)
    }

    private func markActive(_ index: Int, at now: Date) {
        guard now.timeIntervalSince(threads[index].lastActive ?? .distantPast) >= Self.activeStep else { return }
        threads[index].lastActive = now
    }

    /// Agents with a session to resume and no use for `sleepAfter` are marked asleep, so a launch leaves their resume
    /// at the prompt. Returns those whose agent runs now, for `TerminalSessions` to stop by relaunching the thread.
    @discardableResult
    func putForgottenAgentsToSleep(at now: Date = .now) -> [UUID] {
        guard sleepsIdleAgents else { return [] }
        var running: [UUID] = []
        for index in threads.indices {
            let thread = threads[index]
            let activity = activity(for: thread.id)
            // Not by status: Claude sends no hook when interrupted, so a forgotten one can read Working.
            guard thread.resumeId != nil, thread.isAsleep != true,
                  let lastActive = thread.lastActive, now.timeIntervalSince(lastActive) >= Self.sleepAfter
            else { continue }
            threads[index].isAsleep = true
            if activity.agent != nil, activity.isAlive { running.append(thread.id) }
        }
        return running
    }

    /// Needs you, or (with `hachiOnFinish`) finished unseen: Hachi and ⌘J.
    func wantsYou(_ id: UUID) -> Bool {
        let activity = activity(for: id)
        return activity.status == .needsYou || (hachiOnFinish && activity.isUnseen)
    }

    /// What quitting would stop. An agent idle at its prompt resumes on relaunch, so it doesn't count.
    var busyThreads: [ShojiThread] {
        shelfAndAsk.filter { [.working, .needsYou, .running].contains(activity(for: $0.id).status) }
    }

    /// Shelf order, needs-you first: Hachi's count, the Dock badge and notifications.
    var wantingYou: [ShojiThread] {
        let waiting = shelfAndAsk.filter { wantsYou($0.id) }
        let asking = waiting.filter { activity(for: $0.id).status == .needsYou }
        return asking + waiting.filter { activity(for: $0.id).status != .needsYou }
    }

    /// Called when a pane (a thread's terminal, or an empty pane) takes keyboard focus.
    func focus(_ id: UUID, at now: Date = .now) {
        if id != askId, focusedPaneId != id { focusedPaneId = id }
        if focusRequest == id { focusRequest = nil }
        guard var activity = activities[id], let index = threads.firstIndex(where: { $0.id == id }) else { return }
        markActive(index, at: now)
        if id != askId, recentThreadIds.first != id { recentThreadIds = [id] + recentThreadIds.filter { $0 != id } }
        let current = activity
        activity.attention = 0
        if activity.status == .done { activity.transition(to: .idle, at: now) }
        // A failed command has been seen once its pane is focused; a dead shell stays marked until restarted.
        if case .exited = activity.status, activity.isAlive { activity.transition(to: .idle, at: now) }
        if activity != current { activities[id] = activity }
    }

    // MARK: Adding and removing

    /// After the focused card and opened like a click; with `target`, after that card and in its pane.
    @discardableResult
    func newThread(inPaneOf target: UUID? = nil, folder: String? = nil, at now: Date = .now) -> UUID {
        let neighbour = [target, focusedThreadId, recentThreadIds.first].compactMap(\.self).first { thread($0) != nil }
        let id = addThread(after: neighbour, folder: folder, at: now)
        if let target { show(id, inPaneOf: target) } else { open(id) }
        return id
    }

    /// A fresh shell right after `neighbour`'s card, in `folder` or else the neighbour's (home without one).
    private func addThread(after neighbour: UUID?, folder: String? = nil, at now: Date = .now) -> UUID {
        let thread = ShojiThread(folder: folder ?? neighbour.flatMap(thread)?.folder ?? "~")
        insert(thread, after: neighbour, at: now)
        return thread.id
    }

    /// A quick terminal closed while running something joins the shelf after the focused card, without a pane.
    func adopt(_ thread: ShojiThread, running command: String, at now: Date = .now) {
        insert(thread, after: focusedThreadId ?? recentThreadIds.first, at: now)
        apply(StatusEvent(threadId: thread.id, signal: .directory(thread.folder)), at: now)
        apply(StatusEvent(threadId: thread.id, signal: .commandStarted(command)), at: now)
    }

    private func insert(_ thread: ShojiThread, after neighbour: UUID?, at now: Date) {
        var groups = shelfIds
        if let neighbour, let place = position(of: neighbour, in: groups) {
            groups[place.group].insert(thread.id, at: place.index + 1)
        } else if groups.isEmpty {
            groups = [[thread.id]]
        } else {
            groups[groups.count - 1].append(thread.id)
        }
        activities[thread.id] = ThreadActivity(launchedAt: now)
        threads.append(thread)
        arrange(groups)
    }

    /// Your rename, else the agent's topic, else the folder's name. Same-named folders are numbered oldest first, so a `cd` and back changes nothing.
    func name(of thread: ShojiThread) -> String {
        if let title = thread.title { return title }
        if let topic = activities[thread.id]?.topic { return topic }
        let twins = threads.filter { $0.title == nil && activities[$0.id]?.topic == nil && $0.folderName == thread.folderName }
        let place = twins.firstIndex { $0.id == thread.id } ?? 0
        return place == 0 ? thread.folderName : "\(thread.folderName) \(place + 1)"
    }

    /// An empty name goes back to showing the folder.
    func rename(_ id: UUID, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = threads.firstIndex(where: { $0.id == id }), threads[index].title != title else { return }
        threads[index].title = title.isEmpty ? nil : title
    }

    /// Closes at once when nothing would be lost; otherwise asks the window to confirm.
    func requestClose(_ id: UUID) {
        let activity = activity(for: id)
        let atPrompt = activity.isIntegrated && activity.agent == nil && thread(id)?.command == nil
        if !activity.isAlive || atPrompt {
            close(id)
        } else {
            closeRequest = id
        }
    }

    /// `TerminalSessions.sync` then stops its process. Its pane on screen stays, empty; the other form's goes.
    func close(_ id: UUID) {
        if closeRequest == id { closeRequest = nil }
        guard let thread = thread(id) else { return }
        let (fullBefore, compactBefore) = (fullLayout, compactLayout)
        let group = shelfIds.first { $0.contains(id) } ?? []
        let index = group.firstIndex(of: id) ?? 0
        let order = shelfOrder.map(\.id)
        let shelfIndex = order.firstIndex(of: id) ?? 0
        let empty = UUID()
        if isCompact {
            compactLayout.clear(id, leaving: empty)
            fullLayout.removePane(id)
        } else {
            fullLayout.clear(id, leaving: empty)
            compactLayout.removePane(id)
        }
        recentThreadIds.removeAll { $0 == id }
        threads.removeAll { $0.id == id }
        activities[id] = nil
        if focusedPaneId == id {
            focusedPaneId = layout.panes.contains(empty) ? empty : nil
            if !showsHub { focusRequest = focusedPaneId ?? layout.visiblePanes.first }
        }
        remember(.thread(
            thread,
            previous: index > 0 ? group[index - 1] : nil,
            next: index + 1 < group.count ? group[index + 1] : nil,
            shelfPrevious: shelfIndex > 0 ? order[shelfIndex - 1] : nil,
            full: Layouts(before: fullBefore, after: fullLayout),
            compact: isCompact ? Layouts(before: compactBefore, after: compactLayout) : nil
        ))
    }

    // MARK: Ask box (⌘L)

    /// Last on the shelf in `threads.json`, where it shows if Shoji quits before the chat is closed.
    func openAsk(in folder: String, at now: Date = .now) -> UUID {
        let last = shelfOrder.last
        let thread = ShojiThread(folder: folder, group: last?.group ?? 0, order: (last?.order ?? -1) + 1)
        activities[thread.id] = ThreadActivity(launchedAt: now)
        askId = thread.id
        askHasStarted = false
        threads.append(thread)
        return thread.id
    }

    /// Joins the shelf after the focused card, like a quick terminal still running something.
    func keepAsk() {
        guard let id = askId else { return }
        askId = nil
        askIsKey = false
        var groups = shelfIds.map { $0.filter { $0 != id } }.filter { !$0.isEmpty }
        if let neighbour = focusedThreadId ?? recentThreadIds.first, let place = position(of: neighbour, in: groups) {
            groups[place.group].insert(id, at: place.index + 1)
        } else if groups.isEmpty {
            groups = [[id]]
        } else {
            groups[groups.count - 1].append(id)
        }
        arrange(groups)
    }

    /// Closing never stops work: a chat still working, waiting for you or not heard from joins the shelf. One that has
    /// answered ends, and ⇧⌘T brings it back.
    func closeAsk() {
        guard let askId, let thread = thread(askId) else { return }
        let hasAnswered = thread.resumeId != nil && [.done, .idle].contains(activity(for: askId).status)
        if hasAnswered || askHasEnded { removeAsk() } else { keepAsk() }
    }

    /// Nothing runs in the chat's shell any more.
    var askHasEnded: Bool {
        guard let askId, let thread = thread(askId) else { return true }
        let activity = activity(for: askId)
        return !activity.isAlive || (askHasStarted && activity.agent == nil && thread.command == nil)
    }

    private func removeAsk() {
        guard let id = askId, let thread = thread(id) else { return }
        let hadKeyboard = askIsKey
        defer { if hadKeyboard { refocus() } }
        if thread.resumeId != nil {
            // By way of the shelf, so ⇧⌘T knows a place for it.
            keepAsk()
            close(id)
        } else {
            askId = nil
            askIsKey = false
            threads.removeAll { $0.id == id }
            activities[id] = nil
        }
    }

    // MARK: Shelf

    /// Cards in shelf order, grouped; the shelf draws a bar between groups.
    var shelf: [[ShojiThread]] {
        Dictionary(grouping: threads.filter { $0.id != askId }, by: \.group)
            .sorted { $0.key < $1.key }
            .map { $0.value.sorted { $0.order < $1.order } }
    }

    var shelfOrder: [ShojiThread] {
        shelf.flatMap { $0 }
    }

    private var shelfAndAsk: [ShojiThread] {
        shelfOrder + (askId.flatMap(thread).map { [$0] } ?? [])
    }

    func numbered(_ keys: NumberKeys) -> [ShojiThread] {
        Array(shelfOrder.filter { $0.mark == keys.mark }.prefix(9))
    }

    /// Badges while ⌘ is held: "1" for ⌘1, "⌥1" for ⌥⌘1.
    var cardNumbers: [UUID: String] {
        guard showsCardNumbers else { return [:] }
        let labels = [(NumberKeys.command, ""), (.optionCommand, "⌥")].flatMap { keys, prefix in
            numbered(keys).enumerated().map { ($1.id, "\(prefix)\($0 + 1)") }
        }
        return Dictionary(uniqueKeysWithValues: labels)
    }

    private var shelfIds: [[UUID]] {
        shelf.map { $0.map(\.id) }
    }

    func canMove(_ id: UUID, by offset: Int) -> Bool {
        let order = shelfOrder
        guard let index = order.firstIndex(where: { $0.id == id }) else { return false }
        return order.indices.contains(index + offset)
    }

    /// Moves a card one place along the shelf; across a bar it joins the neighbouring group.
    func move(_ id: UUID, by offset: Int) {
        var groups = shelfIds
        guard let place = position(of: id, in: groups) else { return }
        let target = place.index + offset
        if groups[place.group].indices.contains(target) {
            groups[place.group].swapAt(place.index, target)
        } else if groups.indices.contains(place.group + offset) {
            groups[place.group].remove(at: place.index)
            if offset > 0 { groups[place.group + offset].insert(id, at: 0) } else { groups[place.group + offset].append(id) }
            groups.removeAll(where: \.isEmpty)
        } else {
            return
        }
        arrange(groups)
    }

    /// Drag and drop: puts the card just before or after another one, in that card's group.
    func place(_ id: UUID, nextTo target: UUID, after: Bool) {
        guard id != target else { return }
        var groups = shelfIds
        guard let from = position(of: id, in: groups) else { return }
        groups[from.group].remove(at: from.index)
        guard let to = position(of: target, in: groups) else { return }
        groups[to.group].insert(id, at: to.index + (after ? 1 : 0))
        groups.removeAll(where: \.isEmpty)
        arrange(groups)
    }

    func hasBarBefore(_ id: UUID) -> Bool {
        guard let place = position(of: id, in: shelfIds) else { return false }
        return place.index == 0 && place.group > 0
    }

    /// Splits the group before the card, or merges the card's group into the left one.
    func toggleBarBefore(_ id: UUID) {
        var groups = shelfIds
        guard let place = position(of: id, in: groups) else { return }
        if place.index > 0 {
            groups.insert(Array(groups[place.group][place.index...]), at: place.group + 1)
            groups[place.group].removeSubrange(place.index...)
        } else if place.group > 0 {
            groups[place.group - 1] += groups[place.group]
            groups.remove(at: place.group)
        } else {
            return
        }
        arrange(groups)
    }

    func toggleMini(_ id: UUID) {
        guard let index = threads.firstIndex(where: { $0.id == id }) else { return }
        threads[index].isMini = threads[index].isMini == true ? nil : true
    }

    func setMark(_ id: UUID, to mark: CardMark?) {
        guard let index = threads.firstIndex(where: { $0.id == id }) else { return }
        threads[index].mark = mark
    }

    private func position(of id: UUID, in groups: [[UUID]]) -> (group: Int, index: Int)? {
        for (group, ids) in groups.enumerated() {
            if let index = ids.firstIndex(of: id) { return (group, index) }
        }
        return nil
    }

    /// Writes `group` and `order` from the arrangement, numbering both from zero.
    private func arrange(_ groups: [[UUID]]) {
        var placement: [UUID: (group: Int, order: Int)] = [:]
        for (group, ids) in groups.enumerated() {
            for (order, id) in ids.enumerated() { placement[id] = (group, order) }
        }
        if let askId { placement[askId] = (max(groups.count - 1, 0), groups.last?.count ?? 0) }
        threads = threads.map { thread in
            guard let place = placement[thread.id] else { return thread }
            var thread = thread
            thread.group = place.group
            thread.order = place.order
            return thread
        }
    }

    // MARK: Panes

    /// Into an empty pane (yours first), else your pane, else the least recently used one not waiting for you.
    /// On screen: focus only; gone: ignored.
    func open(_ id: UUID) {
        guard thread(id) != nil else { return }
        guard id != askId else { return askFocusRequest += 1 }
        if layout.panes.contains(id), id != focusedThreadId {
            paneGlow = PaneGlow(threadId: id, serial: (paneGlow?.serial ?? 0) + 1)
        }
        let panes = layout.panes
        let notWaiting = panes.filter { !wantsYou($0) }
        let empties = panes.filter { thread($0) == nil }
        let replaced = empties.first { $0 == focusedPaneId } ?? empties.first
            ?? panes.first { $0 == focusedPaneId }
            ?? (notWaiting.isEmpty ? panes : notWaiting).reversed().max { recency($0) < recency($1) }
        layout.show(id, replacing: replaced)
        focusRequest = id
    }

    /// Into your pane, trading places when it's on screen elsewhere.
    func bringHere(_ id: UUID) {
        guard let focusedPaneId, focusedPaneId != id, layout.panes.contains(focusedPaneId) else { return open(id) }
        show(id, inPaneOf: focusedPaneId)
    }

    /// Drag and drop onto a pane: the thread takes that pane.
    func show(_ id: UUID, inPaneOf target: UUID) {
        layout.put(id, inPaneOf: target)
        focusRequest = id
    }

    /// Position in `recentThreadIds`; threads never focused count as oldest.
    private func recency(_ id: UUID) -> Int {
        recentThreadIds.firstIndex(of: id) ?? .max
    }

    /// Keeps your pane on screen and fills new panes from recent threads, then the shelf.
    func arrange(_ preset: PaneLayout.Preset) {
        guard !isCompact || preset == .single else { return }
        var ids = layout.panes
        if let focused = focusedPaneId, let index = ids.firstIndex(of: focused), index >= preset.capacity {
            ids.swapAt(index, preset.capacity - 1)
        }
        ids = Array(ids.prefix(preset.capacity))
        for id in recentThreadIds + shelfOrder.map(\.id) where ids.count < preset.capacity && !ids.contains(id) {
            ids.append(id)
        }
        layout.root = preset.tree(ids)
        layout.maximizedPaneId = nil
    }

    /// The new pane shows your most recent hidden thread, else a new shell. False when the pane is gone or too small.
    @discardableResult
    func split(_ target: UUID? = nil, side: PaneLayout.Side) -> Bool {
        guard let target = target ?? focusedPaneId, canSplit(target, side: side) else { return false }
        let id = (recentThreadIds + shelfOrder.map(\.id)).first { !layout.panes.contains($0) }
            ?? addThread(after: target)
        layout.split(target, side: side, with: id)
        focusRequest = id
        return true
    }

    /// A card dropped on a pane's edge.
    @discardableResult
    func split(_ target: UUID, side: PaneLayout.Side, showing id: UUID) -> Bool {
        guard id != target, canSplit(target, side: side) else { return false }
        layout.split(target, side: side, with: id)
        focusRequest = id
        return true
    }

    /// The thread keeps running on the shelf; the last pane stays.
    func closePane(_ id: UUID) {
        guard layout.panes.count > 1, let taker = layout.root?.sibling(of: id)?.panes.first else { return }
        let before = layout
        layout.removePane(id)
        if thread(id) != nil {
            remember(.pane(id, isCompact: isCompact, layouts: Layouts(before: before, after: layout)))
        }
        if focusedPaneId == id {
            focusedPaneId = nil
            focusRequest = taker
        }
    }

    /// What `split` checks, so a drop only previews a split that would happen.
    func canSplit(_ target: UUID, side: PaneLayout.Side) -> Bool {
        guard layout.panes.contains(target) else { return false }
        if isCompact, side == .left || side == .right || layout.panes.count > 1 { return false }
        guard paneAreaSize != .zero else { return true }
        guard let rect = PaneTiles(layout.root, in: CGRect(origin: .zero, size: paneAreaSize)).panes[target] else { return false }
        let minimum = Self.minimumPaneSize
        return side == .left || side == .right
            ? (rect.width - PaneTiles.gap) / 2 >= minimum.width
            : (rect.height - PaneTiles.gap) / 2 >= minimum.height
    }

    /// Only while a level is left that way, so steps never pile up; `by: nil` puts it back.
    func stepTextSize(of id: UUID, by step: Int?, global: Double) {
        guard let index = threads.firstIndex(where: { $0.id == id }) else { return }
        let current = threads[index].textSteps ?? 0
        guard let step else { return threads[index].textSteps = nil }
        guard TextZoom.level(global, steps: current + step) != TextZoom.level(global, steps: current) else { return }
        threads[index].textSteps = current + step == 0 ? nil : current + step
    }

    func toggleMaximize(_ id: UUID) {
        layout.toggleMaximize(id)
        focusRequest = id
    }

    // MARK: Reopening

    /// A form's panes just before and just after a close.
    struct Layouts: Equatable {
        var before: PaneLayout
        var after: PaneLayout
    }

    enum Closed: Equatable {
        case pane(UUID, isCompact: Bool, layouts: Layouts)
        /// `previous` and `next` are its neighbours in its group; a group of its own follows `shelfPrevious`'s.
        /// `compact` when closed in the compact form.
        case thread(ShojiThread, previous: UUID?, next: UUID?, shelfPrevious: UUID?, full: Layouts, compact: Layouts?)
    }

    /// What ⇧⌘T puts back, newest last; this session only.
    private(set) var closed: [Closed] = []

    private func remember(_ item: Closed) {
        closed = Array((closed + [item]).suffix(20))
    }

    var canReopenClosed: Bool {
        closed.contains(where: canReopen)
    }

    /// A closed pane only while its thread is still around and off screen.
    private func canReopen(_ item: Closed) -> Bool {
        guard case .pane(let id, _, _) = item else { return true }
        return thread(id) != nil && !layout.panes.contains(id)
    }

    /// Undoes the latest close that still can be: the thread comes back where it was and relaunches like after a
    /// quit (its agent resumed, a command left at the prompt), and a pane goes back to its spot in the split.
    func reopenClosed(at now: Date = .now) {
        while let item = closed.popLast() {
            guard canReopen(item) else { continue }
            switch item {
            case .pane(let id, let wasCompact, let layouts):
                putBack(id, layouts, exactly: wasCompact == isCompact)
            case .thread(let thread, let previous, let next, let shelfPrevious, let full, let compact):
                reinsert(thread, previous: previous, next: next, shelfPrevious: shelfPrevious, now: now)
                if isCompact, fullLayout == full.after { fullLayout = full.before }
                if let layouts = isCompact ? compact : full, layouts.before.panes.contains(thread.id) {
                    putBack(thread.id, layouts, exactly: true)
                }
            }
            return
        }
    }

    /// The panes as they were if nothing changed since; else into the pane its close left empty, else split beside its
    /// old neighbour, else opened.
    private func putBack(_ id: UUID, _ layouts: Layouts, exactly: Bool) {
        let left = layouts.after.panes.first { !layouts.before.panes.contains($0) && layout.panes.contains($0) && thread($0) == nil }
        if exactly, layout == layouts.after {
            layout = layouts.before
            focusRequest = id
        } else if let left {
            show(id, inPaneOf: left)
        } else if let spot = layouts.before.root?.placement(of: id), split(spot.anchor, side: spot.side, showing: id) {
            return
        } else {
            open(id)
        }
    }

    private func reinsert(_ thread: ShojiThread, previous: UUID?, next: UUID?, shelfPrevious: UUID?, now: Date) {
        var groups = shelfIds
        if let previous, let at = position(of: previous, in: groups) {
            groups[at.group].insert(thread.id, at: at.index + 1)
        } else if let next, let at = position(of: next, in: groups) {
            groups[at.group].insert(thread.id, at: at.index)
        } else if let shelfPrevious, let at = position(of: shelfPrevious, in: groups) {
            groups.insert([thread.id], at: at.group + 1)
        } else {
            groups.insert([thread.id], at: 0)
        }
        activities[thread.id] = ThreadActivity(launchedAt: now)
        threads.append(thread)
        arrange(groups)
    }

    // MARK: Keyboard navigation

    func openThread(at index: Int, keys: NumberKeys = .command) {
        let order = numbered(keys)
        guard order.indices.contains(index) else { return }
        open(order[index].id)
    }

    /// Opens the next thread in shelf order that wants the user, wrapping around. False when none does.
    @discardableResult
    func openNextNeedingYou() -> Bool {
        let order = shelfAndAsk
        let current = askIsKey ? askId : focusedThreadId
        let start = order.firstIndex { $0.id == current }.map { $0 + 1 } ?? 0
        let rotated = order[start...] + order[..<start]
        guard let next = rotated.first(where: { wantsYou($0.id) }) else { return false }
        open(next.id)
        return true
    }

    func focusPane(offset: Int) {
        let visible = layout.visiblePanes
        guard !visible.isEmpty else { return }
        let current = visible.firstIndex { $0 == focusedPaneId } ?? (offset > 0 ? -1 : 0)
        focusRequest = visible[(current + offset + visible.count) % visible.count]
    }

    /// Hands the keyboard back to your pane; never pulls a hidden one on screen or leaves the Hub.
    func refocus() {
        guard !showsHub, let focusedPaneId, layout.visiblePanes.contains(focusedPaneId) else { return }
        focusRequest = focusedPaneId
    }

    // MARK: Recent threads

    /// `serial` changes on every go-to, so the same pane can glow twice in a row.
    struct PaneGlow: Equatable {
        let threadId: UUID
        let serial: Int
    }

    struct RecentSwitch: Equatable {
        /// The thread you're in first, then the others in the order you last used them.
        var threadIds: [UUID]
        var index: Int
        var selected: UUID { threadIds[index] }
    }

    /// The first step picks the previous thread; `finishRecentSwitch` opens the pick.
    func stepRecent(by offset: Int) {
        if var current = recentSwitch {
            current.index = (current.index + offset + current.threadIds.count) % current.threadIds.count
            recentSwitch = current
            return
        }
        var ids = focusedThreadId.map { [$0] } ?? []
        for id in recentThreadIds + shelfOrder.map(\.id) where !ids.contains(id) { ids.append(id) }
        let start = focusedThreadId == nil ? 0 : 1
        guard ids.count > start else { return }
        recentSwitch = RecentSwitch(threadIds: ids, index: offset > 0 ? start : ids.count - 1)
    }

    func finishRecentSwitch() {
        guard let recentSwitch else { return }
        self.recentSwitch = nil
        if thread(recentSwitch.selected) != nil { open(recentSwitch.selected) }
    }

    func cancelRecentSwitch() {
        if recentSwitch != nil { recentSwitch = nil }
    }

    // MARK: Saving

    /// Coalesces bursts (a split drag changes the layout every frame) into one write.
    private func scheduleSave() {
        guard fileURL != nil else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard let fileURL else { return }
        do {
            try ThreadFile(threads: threads, layout: fullLayout).write(to: fileURL)
        } catch {
            Logger(subsystem: "fi.yan.shoji", category: "threads").error("Couldn't save \(fileURL.path, privacy: .public): \(error)")
        }
    }
}

enum NumberKeys {
    case command, optionCommand

    var mark: CardMark? { self == .optionCommand ? .moon : nil }
}
