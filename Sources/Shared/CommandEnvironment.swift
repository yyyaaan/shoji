import Foundation

extension [String: String] {
    /// For what the user runs (threads, the Hachi command): without what Xcode, launchd, a parent Claude Code or a Shoji set for the app itself.
    var forCommands: [String: String] {
        var environment = filter { name, _ in !["DYLD_", "__XCODE", "__CF", "XPC_", "CLAUDECODE", "CLAUDE_CODE_", "SHOJI_"].contains { name.hasPrefix($0) } }
        environment["LANG"] = environment["LANG"] ?? "en_US.UTF-8"
        return environment
    }
}
