import AppKit
import EventKit
import SwiftUI
import UniformTypeIdentifiers

/// Each field writes straight to Dogbar's defaults, or Shoji's for its options; tokens are only checked for, never read here.
enum SettingsTab: Hashable { case shoji, dogbar, connections }

@MainActor
final class SettingsModel: ObservableObject {
    @Published var tab = SettingsTab.shoji
    @Published var owners = "" { didSet { save("githubOwners", list(owners)) } }
    @Published var team = "" { didSet { save("githubTeam", team) } }
    @Published var primaryRepo = "" { didSet { save("primaryRepo", primaryRepo) } }
    @Published var linearWorkspace = "" { didSet { save("linearWorkspace", linearWorkspace) } }
    @Published var worktreesFolder = "" { didSet { save("worktreesFolder", worktreesFolder) } }
    @Published var cloneLeft = "" { didSet { saveClones() } }
    @Published var cloneRight = "" { didSet { saveClones() } }
    @Published var calendarClick = CalendarClick.calendar { didSet { save("calendarClick", calendarClick == .calendar ? "" : calendarClick.rawValue) } }
    @Published var calendarApp = "" { didSet { save("calendarApp", calendarApp) } }
    @Published var calendarAddress = "" { didSet { save("calendarAddress", calendarAddress) } }
    @Published var calendarBrowser = "" { didSet { save("calendarBrowser", calendarBrowser) } }
    @Published private(set) var github = false
    @Published private(set) var linear = false
    @Published private(set) var calendar = EKEventStore.authorizationStatus(for: .event)
    /// The last fetch's errors: a token in the keychain can still be wrong or expired.
    @Published var fetchErrors: (github: String?, linear: String?) = (nil, nil)
    @Published var hachiOnFinish = true { didSet { setShoji(ShojiOptions.hachiOnFinish, hachiOnFinish) } }
    @Published var notifyWhenAway = true { didSet { setShoji(ShojiOptions.notifyWhenAway, notifyWhenAway) } }
    @Published var markdownApp = "" { didSet { setShoji(ShojiOptions.markdownApp, markdownApp) } }
    /// As typed or stepped, applied after a pause: on the way to 10 or up from 0, a passing 1 could put agents to sleep.
    @Published var sleepDaysText = "" { didSet { if !loading, sleepDaysText != oldValue { scheduleSleepDays() } } }
    private var pendingSleepDays: Task<Void, Never>?
    @Published private(set) var markdownApps: [InstalledApp] = []
    @Published private(set) var browsers: [InstalledApp] = []
    @Published var hachiCommand = "" { didSet { setShoji(ShojiOptions.hachiCommand, hachiCommand.trimmingCharacters(in: .whitespaces)) } }
    @Published private(set) var markdownReaderFound = false
    @Published private(set) var notificationsDenied = false
    private let shoji = shojiID.flatMap(UserDefaults.init(suiteName:))
    private var loading = false
    var onApply: () -> Void = {}

    init() {
        reload()
        DistributedNotificationCenter.default().addObserver(forName: ShojiOptions.published, object: shojiID, queue: .main) { [weak self] note in
            let values = note.userInfo as? [String: Bool] ?? [:]
            MainActor.assumeIsolated {
                self?.markdownReaderFound = values[ShojiOptions.markdownReaderFound] ?? false
                self?.notificationsDenied = values[ShojiOptions.notificationsDenied] ?? false
            }
        }
    }

    func reload() {
        finishSleepDays()
        loading = true
        markdownApps = InstalledApp.openingMarkdown()
        browsers = InstalledApp.browsers()
        owners = (UserDefaults.standard.stringArray(forKey: "githubOwners") ?? []).joined(separator: ", ")
        team = setting("githubTeam")
        primaryRepo = setting("primaryRepo")
        linearWorkspace = setting("linearWorkspace")
        worktreesFolder = setting("worktreesFolder")
        let clones = UserDefaults.standard.stringArray(forKey: "watchedClones") ?? []
        cloneLeft = clones.first ?? ""
        cloneRight = clones.count > 1 ? clones[1] : ""
        calendarClick = .current
        calendarApp = setting("calendarApp")
        calendarAddress = setting("calendarAddress")
        calendarBrowser = setting("calendarBrowser")
        if let shojiID { CFPreferencesAppSynchronize(shojiID as CFString) }
        hachiOnFinish = shojiOption(ShojiOptions.hachiOnFinish)
        notifyWhenAway = shojiOption(ShojiOptions.notifyWhenAway)
        markdownApp = ShojiOptions.markdownApp(in: shoji)
        sleepDaysText = String(ShojiOptions.sleepAfterDays(in: shoji))
        hachiCommand = shoji?.string(forKey: ShojiOptions.hachiCommand) ?? ""
        markdownReaderFound = shoji?.bool(forKey: ShojiOptions.markdownReaderFound) ?? false
        notificationsDenied = shoji?.bool(forKey: ShojiOptions.notificationsDenied) ?? false
        loading = false
        checkConnections()
    }

    func checkConnections() {
        github = githubToken() != nil
        linear = linearToken() != nil
        calendar = EKEventStore.authorizationStatus(for: .event)
    }

    func shows(_ part: Part) -> Binding<Bool> {
        Binding(get: { part.isOn }, set: { [weak self] in
            UserDefaults.standard.set($0, forKey: part.key)
            self?.objectWillChange.send()
            self?.onApply()
        })
    }

    func allowCalendar() {
        calendarStore.requestFullAccessToEvents { @Sendable [weak self] _, _ in
            DispatchQueue.main.async {
                self?.checkConnections()
                self?.onApply()
            }
        }
    }

    /// Nil while the field holds no number.
    var sleepDays: Int? { Int(sleepDaysText.trimmingCharacters(in: .whitespaces)).map(ShojiOptions.clampedSleepDays) }

    func stepSleepDays(_ step: Int) {
        sleepDaysText = String(ShojiOptions.clampedSleepDays((sleepDays ?? ShojiOptions.sleepAfterDays(in: shoji)) + step))
    }

    private func scheduleSleepDays() {
        pendingSleepDays?.cancel()
        pendingSleepDays = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { self?.applySleepDays() }
        }
    }

    private func applySleepDays() {
        pendingSleepDays = nil
        if let sleepDays { setShoji(ShojiOptions.sleepAfterDays, sleepDays) }
    }

    /// Leaving the window doesn't wait for the pause, and shows the number that counts when the field holds none or too many.
    func finishSleepDays() {
        if let pending = pendingSleepDays {
            pending.cancel()
            applySleepDays()
        }
        let days = String(sleepDays ?? ShojiOptions.sleepAfterDays(in: shoji))
        guard sleepDaysText != days else { return }
        loading = true
        sleepDaysText = days
        loading = false
    }

    /// Written for a Shoji that isn't running, and posted for one that is.
    private func setShoji(_ key: String, _ value: Any) {
        guard !loading, let shojiID else { return }
        shoji?.set(value, forKey: key)
        ShojiOptions.post(ShojiOptions.changed, [key: value], shojiID: shojiID)
    }

    private func shojiOption(_ key: String) -> Bool {
        shoji?.object(forKey: key) as? Bool ?? ShojiOptions.defaults[key] ?? false
    }

    /// Shoji writes this build's hooks at each launch.
    func copyHooks(_ key: String) {
        guard let text = shoji?.string(forKey: key) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// A running Shoji answers with `published`.
    func askShoji() {
        if let shojiID { ShojiOptions.post(ShojiOptions.changed, [:], shojiID: shojiID) }
    }

    func hasHooks(_ key: String) -> Bool { shoji?.string(forKey: key) != nil }

    private func list(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
    }

    /// An empty value removes the key, so unset reads the same as never set.
    private func save(_ key: String, _ value: String) {
        let value = value.trimmingCharacters(in: .whitespaces)
        write(key, value.isEmpty ? nil : value)
    }

    private func save(_ key: String, _ value: [String]) { write(key, value.isEmpty ? nil : value) }

    private func write(_ key: String, _ value: Any?) {
        guard !loading else { return }
        if let value { UserDefaults.standard.set(value, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
    }

    private func saveClones() {
        save("watchedClones", [cloneLeft, cloneRight].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }
}

struct SettingsView: View {
    @ObservedObject var m: SettingsModel
    @ObservedObject var s: Store

    var body: some View {
        TabView(selection: $m.tab) {
            shojiTab.tabItem { Label("Shoji", systemImage: "macwindow") }.tag(SettingsTab.shoji)
            dogbarTab.tabItem { Label("Dogbar", systemImage: "dog") }.tag(SettingsTab.dogbar)
            connectionsTab.tabItem { Label("Connections", systemImage: "link") }.tag(SettingsTab.connections)
        }
        .frame(width: 520, height: 720)
    }

    private var shojiTab: some View {
        Form {
            Section {
                Toggle("Show Hachi when an agent finishes", isOn: $m.hachiOnFinish)
                if m.notificationsDenied {
                    HStack {
                        Text("Notify me when Shoji is away")
                        Spacer()
                        state(false, "", "Not allowed")
                        Button("Open System Settings") {
                            if let shojiID, let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(shojiID)") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                } else {
                    Toggle("Notify me when Shoji is away", isOn: $m.notifyWhenAway)
                }
            } header: {
                Text("Hachi")
            } footer: {
                Text("Hachi always comes when an agent needs you; with the first on, also when one finishes and you haven't looked. Notifications come while Shoji's window is out of sight.")
                    .foregroundStyle(.secondary)
            }
            Section {
                TextField("Command", text: $m.hachiCommand, prompt: Text("~/bin/hachi"))
            } header: {
                Text("Ask Hachi (⌘L)")
            } footer: {
                Text("Runs with your question as its last argument and shows what it prints. Exit code 0 means done, and a short reply then closes by itself; 3 means nothing found, any other a failure.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Put unused agents to sleep after") {
                    TextField("Days", text: $m.sleepDaysText)
                        .multilineTextAlignment(.trailing)
                        .labelsHidden()
                        .frame(width: 44)
                    Text(m.sleepDays == 0 ? "days (never)" : m.sleepDays == 1 ? "day" : "days")
                    Stepper("Days", onIncrement: { m.stepSleepDays(1) }, onDecrement: { m.stepSleepDays(-1) })
                        .labelsHidden()
                }
            } header: {
                Text("Agents")
            } footer: {
                Text("A Claude Code or Codex thread you haven't typed into, opened or heard from in that many days is stopped, its resume left at the prompt: press Return to wake it. 0 means never.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Picker("Open .md links in", selection: $m.markdownApp) {
                    Text("Default app").tag("")
                    if m.markdownReaderFound || m.markdownApp == ShojiOptions.mdv {
                        Text(m.markdownReaderFound ? "mdv, in a floating window" : "mdv (not found)").tag(ShojiOptions.mdv)
                    }
                    Divider()
                    apps(m.markdownApps, chosen: m.markdownApp == ShojiOptions.mdv ? "" : m.markdownApp)
                }
            } header: {
                Text("Markdown")
            } footer: {
                Text(m.markdownReaderFound
                     ? "⌘-click a .md path in a pane to open it."
                     : "⌘-click a .md path in a pane to open it. mdv is offered when it's on your login shell's PATH; Shoji looks when it starts.")
                    .foregroundStyle(.secondary)
            }
            Section {
                hooksRow("Claude Code", ShojiOptions.claudeContainerHooks)
                hooksRow("Codex", ShojiOptions.codexContainerHooks)
            } header: {
                Text("Agents in containers")
            } footer: {
                Text("Status from an agent in a devcontainer or `docker exec`: paste Claude Code's into the container's ~/.claude/settings.json, Codex's above the first table in its ~/.codex/config.toml.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// With the chosen one even when it isn't in the list, so the picker never shows blank.
    @ViewBuilder private func apps(_ list: [InstalledApp], chosen: String) -> some View {
        ForEach(list) { Text($0.name).tag($0.id) }
        if !chosen.isEmpty, !list.contains(where: { $0.id == chosen }) {
            Text(InstalledApp(id: chosen)?.name ?? "\(chosen) (not installed)").tag(chosen)
        }
    }

    private func hooksRow(_ agent: String, _ key: String) -> some View {
        HStack {
            Text("\(agent) hooks")
            Spacer()
            Button("Copy") { m.copyHooks(key) }
                .disabled(!m.hasHooks(key))
                .help(m.hasHooks(key) ? "" : "Open Shoji once first")
        }
    }

    private var connectionsTab: some View {
        Form {
            Section {
                connection("GitHub", account: "github", connected: m.github, error: m.fetchErrors.github, what: "a classic token with the repo and read:org scopes",
                           link: ("Create a token", "https://github.com/settings/tokens/new?scopes=repo,read:org&description=dogbar"))
                connection("Linear", account: "linear", connected: m.linear, error: m.fetchErrors.linear, what: "a personal API key",
                           link: ("Linear's security settings", "https://linear.app/settings/account/security"))
                calendarRow
            } header: {
                Text("Connections")
            } footer: {
                Text("Tokens stay in your keychain; Dogbar only reads them.").foregroundStyle(.secondary)
            }
            Section {
                TextField("Owners", text: $m.owners, prompt: Text("orgs and accounts, by commas"))
                TextField("Team", text: $m.team, prompt: Text("org/team"))
                TextField("Primary repo", text: $m.primaryRepo, prompt: Text("left off the PR chips"))
            } header: {
                Text("GitHub")
            } footer: {
                Text("With no owners, PRs come from everything the token can see; with no team, there's no Team group.").foregroundStyle(.secondary)
            }
            Section("Linear") {
                TextField("Workspace", text: $m.linearWorkspace, prompt: Text("the name after linear.app/"))
            }
        }
        .formStyle(.grouped)
    }

    private var dogbarTab: some View {
        Form {
            Section("Show") {
                ForEach(Part.allCases, id: \.self) { Toggle($0.title, isOn: m.shows($0)) }
            }
            // Just switched on, it is what the island's Home shows next.
            .onChange(of: Part.usage.isOn) { if $1 { s.homeCard = .usage } }
            Section {
                Picker("Show as", selection: $s.form) {
                    ForEach(DogForm.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                if s.form == .island {
                    Picker("The dog sits", selection: $s.dogPlace) {
                        ForEach(DogPlace.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                }
            } footer: {
                if s.form == .island {
                    Text(!NSScreen.screens.contains { $0.notch != nil } ? "No display here has a notch, so the dropdown stays."
                         : (s.dogInBar ? "The notch stays bare until you click the menu bar dog or press ⌃⌥D"
                            : "Click the dog or press ⌃⌥D")
                         + ", and ⌃⌥L asks Hachi from anywhere, as Shoji's ⌘L does on this display. A display without a notch keeps the menu bar dog and its dropdown.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Panel") {
                Picker("Open links in", selection: $s.browser) {
                    ForEach(Browser.allCases.filter(\.installed), id: \.self) { Text($0.name).tag($0) }
                }
                Picker("Open worktrees in", selection: $s.editor) {
                    ForEach(Editor.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                Picker("Meeting countdown", selection: $s.countdown) {
                    ForEach(Countdown.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                if Part.usage.isOn {
                    Picker("Claude usage", selection: $s.usageLook) {
                        ForEach(UsageLook.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                }
            }
            Section {
                Picker("Open", selection: $m.calendarClick) {
                    ForEach(CalendarClick.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                switch m.calendarClick {
                case .calendar: EmptyView()
                case .app:
                    LabeledContent("App") {
                        Text(m.calendarApp.isEmpty ? "None chosen" : InstalledApp(id: m.calendarApp)?.name ?? "Not installed")
                        Button("Choose…") { chooseCalendarApp() }
                    }
                case .web:
                    TextField("Address", text: $m.calendarAddress, prompt: Text("your calendar's web address"))
                    Picker("Browser", selection: $m.calendarBrowser) {
                        Text("Default browser").tag("")
                        Divider()
                        apps(m.browsers, chosen: m.calendarBrowser)
                    }
                }
            } header: {
                Text("Click on the next meeting")
            } footer: {
                if !calendarClickReady {
                    Text("Opens Calendar until this is filled in.").foregroundStyle(.secondary)
                }
            }
            Section {
                HStack {
                    Text("Keys that slip your mind, for any app")
                    Spacer()
                    Button("Edit in TextEdit") { PersonalKeys.edit() }
                }
            } header: {
                Text("Your shortcuts")
            } footer: {
                Text("Shown in the Keys module (K) and Shoji's ⌘/. One `# Group` line, then a line per shortcut: the keys, two spaces, what they do.")
                    .foregroundStyle(.secondary)
            }
            Section {
                folder("Worktrees", $m.worktreesFolder, prompt: "holds <repo>/<branch>")
                folder("Left clone", $m.cloneLeft, prompt: "its branch shows on the left")
                folder("Right clone", $m.cloneRight, prompt: "and this one on the right")
            } header: {
                Text("Folders")
            }
        }
        .formStyle(.grouped)
    }

    /// Never colour alone.
    private func state(_ on: Bool, _ onText: String, _ offText: String) -> some View {
        Label(on ? onText : offText, systemImage: on ? "checkmark.circle.fill" : "circle.dashed")
            .foregroundStyle(on ? AnyShapeStyle(Color.green) : AnyShapeStyle(.secondary))
    }

    private func connection(_ name: String, account: String, connected: Bool, error: String?, what: String, link: (String, String)) -> some View {
        let command = "security add-generic-password -s dogbar -a \(account) -U -w"
        let working = connected && error == nil
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name)
                Spacer()
                state(working, "Connected", connected ? "Token found" : "Not connected")
            }
            if let error, connected {
                Text("The last fetch failed: \(error)").font(.callout).foregroundStyle(.secondary)
            }
            if !working {
                Text(connected ? "To replace the token, run this in Terminal; it asks for the new one:" : "Add \(what) to your keychain from Terminal; it asks for the token:")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Text(verbatim: command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                    Spacer()
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(command, forType: .string)
                    }
                }
                HStack {
                    if let url = URL(string: link.1) { Link(link.0, destination: url) }
                    Spacer()
                    Button("Check Again") {
                        m.checkConnections()
                        m.onApply()
                    }
                }
            }
        }
    }

    private var calendarRow: some View {
        HStack {
            Text("Calendar")
            Spacer()
            switch m.calendar {
            case .fullAccess:
                state(true, "Allowed", "")
            case .notDetermined:
                Button("Allow…") { m.allowCalendar() }
            default:
                // macOS asks only once; after a no, only System Settings can change it.
                state(false, "", "Not allowed")
                Button("Open System Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }

    private var calendarClickReady: Bool {
        switch m.calendarClick {
        case .calendar: true
        case .app: InstalledApp(id: m.calendarApp) != nil
        case .web: webAddress(m.calendarAddress.trimmingCharacters(in: .whitespaces)) != nil
        }
    }

    private func chooseCalendarApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        if panel.runModal() == .OK, let app = panel.url.flatMap(InstalledApp.init) { m.calendarApp = app.id }
    }

    private func folder(_ title: String, _ path: Binding<String>, prompt: String) -> some View {
        HStack {
            TextField(title, text: path, prompt: Text(prompt))
            Button("Choose…") {
                let panel = NSOpenPanel()
                panel.canChooseFiles = false
                panel.canChooseDirectories = true
                panel.showsHiddenFiles = false
                if panel.runModal() == .OK, let url = panel.url {
                    path.wrappedValue = (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
                }
            }
        }
    }
}

#Preview {
    SettingsView(m: SettingsModel(), s: Store())
}
