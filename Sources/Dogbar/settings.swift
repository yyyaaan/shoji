import AppKit
import EventKit
import SwiftUI

/// Each field writes straight to Dogbar's defaults; tokens are only checked for, never read here.
@MainActor
final class SettingsModel: ObservableObject {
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
    private var loading = false
    var onApply: () -> Void = {}

    init() { reload() }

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

    var body: some View {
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
            Section("Show") {
                ForEach(Part.allCases, id: \.self) { Toggle($0.title, isOn: m.shows($0)) }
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
        .frame(width: 500, height: 680)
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
    SettingsView(m: SettingsModel())
}
