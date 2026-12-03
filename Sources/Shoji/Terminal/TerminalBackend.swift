import AppKit

struct TerminalLaunch: Equatable, Sendable {
    var executable: String
    var arguments: [String]
    var environment: [String: String]
    var directory: String
}

enum TerminalEvent: Equatable, Sendable {
    case title(String)
    case bell
    case input
    case focused
    case commandStarted(String)
    case commandFinished(Int32)
    case directory(String)
    /// A hook's JSON input from an agent in a container (`ContainerHooks`).
    case hook(Agent, Data)
    case exited(code: Int32?)
}

extension TerminalEvent {
    /// Reads a report from Shoji's zsh integration (`scripts/shoji.zsh`) or a container's hook, which arrives as the payload
    /// of an iTerm2-style `OSC 1337 ; ShojiEvent=<kind>;<value>` sequence.
    init?(shojiReport content: String) {
        guard content.hasPrefix("ShojiEvent=") else { return nil }
        let parts = content.dropFirst("ShojiEvent=".count).split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        let value = parts.count > 1 ? String(parts[1]) : ""
        switch parts.first {
        case "cmd":
            self = .commandStarted(value)
        case "done":
            guard let code = Int32(value) else { return nil }
            self = .commandFinished(code)
        case "cwd" where !value.isEmpty:
            self = .directory(value)
        case "hook":
            let fields = value.split(separator: ";", maxSplits: 1)
            guard fields.count == 2, let agent = Agent(rawValue: String(fields[0])),
                  let payload = Data(base64Encoded: String(fields[1]))
            else { return nil }
            self = .hook(agent, payload)
        default:
            return nil
        }
    }
}

/// The terminal engine as the rest of the app sees it; only `Terminal/` knows it is SwiftTerm.
@MainActor
protocol TerminalBackend: AnyObject {
    var view: NSView { get }
    var onEvent: ((TerminalEvent) -> Void)? { get set }
    /// A clicked link or path; true when Shoji handled it, else it opens as usual.
    var onOpenLink: ((String) -> Bool)? { get set }
    func start(_ launch: TerminalLaunch)
    /// Asks the process to quit (SIGTERM); `exited` follows once it has.
    func terminate()
    /// Brings its window to the keyboard and focuses it there.
    func focus()
    /// Anything runs under the shell, foreground or background.
    var hasChildProcesses: Bool { get }
    func setFontSize(_ size: CGFloat)
    /// The default background only; text and cells with their own background stay opaque.
    func setBackgroundOpacity(_ opacity: Double)
    /// A paste, bracketed when the program asked for it.
    func paste(_ text: String)
    /// The live screen's rows as text, whatever the user scrolled to; for a glance, never for status.
    func screenLines() -> [String]
}
