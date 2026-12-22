import AppKit
import EventKit
import SwiftUI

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
    @Published private(set) var github = false
    @Published private(set) var linear = false
    @Published private(set) var calendar = EKEventStore.authorizationStatus(for: .event)
    /// The last fetch's errors: a token in the keychain can still be wrong or expired.
    @Published var fetchErrors: (github: String?, linear: String?) = (nil, nil)
    @Published var hachiOnFinish = true { didSet { setShoji(ShojiOptions.hachiOnFinish, hachiOnFinish) } }
    @Published var notifyWhenAway = true { didSet { setShoji(ShojiOptions.notifyWhenAway, notifyWhenAway) } }
    @Published var readsMarkdown = false { didSet { setShoji(ShojiOptions.readsMarkdown, readsMarkdown) } }
    @Published var sleepsIdleAgents = true { didSet { setShoji(ShojiOptions.sleepsIdleAgents, sleepsIdleAgents) } }
    @Published var askFolder = "" { didSet { setAskFolder() } }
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
        loading = true
        owners = (UserDefaults.standard.stringArray(forKey: "githubOwners") ?? []).joined(separator: ", ")
        team = setting("githubTeam")
        primaryRepo = setting("primaryRepo")
        linearWorkspace = setting("linearWorkspace")
        worktreesFolder = setting("worktreesFolder")
        let clones = UserDefaults.standard.stringArray(forKey: "watchedClones") ?? []
        cloneLeft = clones.first ?? ""
        cloneRight = clones.count > 1 ? clones[1] : ""
        if let shojiID { CFPreferencesAppSynchronize(shojiID as CFString) }
        hachiOnFinish = shojiOption(ShojiOptions.hachiOnFinish)
        notifyWhenAway = shojiOption(ShojiOptions.notifyWhenAway)
        readsMarkdown = shojiOption(ShojiOptions.readsMarkdown)
        sleepsIdleAgents = shojiOption(ShojiOptions.sleepsIdleAgents)
        askFolder = shoji?.string(forKey: ShojiOptions.askFolder) ?? ""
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

    /// Written for a Shoji that isn't running, and posted for one that is.
    private func setShoji(_ key: String, _ value: Bool) {
        guard !loading, let shojiID else { return }
        shoji?.set(value, forKey: key)
        ShojiOptions.post(ShojiOptions.changed, [key: value], shojiID: shojiID)
    }

    private func setAskFolder() {
        guard !loading, let shojiID else { return }
        let folder = askFolder.trimmingCharacters(in: .whitespaces)
        shoji?.set(folder, forKey: ShojiOptions.askFolder)
        ShojiOptions.post(ShojiOptions.changed, [ShojiOptions.askFolder: folder], shojiID: shojiID)
    }

    private var askFolderURL: URL { URL(filePath: (askFolder.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath, directoryHint: .isDirectory) }

    var askFolderExists: Bool {
        !askFolder.trimmingCharacters(in: .whitespaces).isEmpty && (try? askFolderURL.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// Opens the Ask folder's `CLAUDE.md`, starting one if there is none.
    func editInstructions() {
        let url = askFolderURL.appending(path: "CLAUDE.md")
        if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            let starter = """
            # Ask

            Short questions and errands from Shoji's Ask box (⌘L).

            - Answer first, in a few lines. Decide small things yourself and say what you assumed.
            - My projects live in:

            """
            try? starter.write(to: url, atomically: true, encoding: .utf8)
        }
        SharedFiles.openInTextEdit(url)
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
                folder("Folder", $m.askFolder, prompt: "where Claude answers from")
                HStack {
                    Text("Instructions")
                    Spacer()
                    Button("Edit Instructions") { m.editInstructions() }
                        .disabled(!m.askFolderExists)
                }
            } header: {
                Text("Ask Claude (⌘L)")
            } footer: {
                Text("Claude Code runs in this folder and reads its CLAUDE.md (your instructions), .claude/settings.json (what it may do without asking) and .claude/skills. Best a folder of its own.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Put unused agents to sleep after 3 days", isOn: $m.sleepsIdleAgents)
            } header: {
                Text("Agents")
            } footer: {
                Text("A Claude Code or Codex thread you haven't typed into, opened or heard from in 3 days is stopped, its resume left at the prompt: press Return to wake it.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Read Markdown with mdv", isOn: $m.readsMarkdown)
                    .disabled(!m.markdownReaderFound)
            } header: {
                Text("Markdown")
            } footer: {
                Text(m.markdownReaderFound
                     ? "⌘-click a .md path in a pane to read it in a floating window; off, it opens as before."
                     : "Needs mdv on your login shell's PATH; Shoji looks for it when it starts.")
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
