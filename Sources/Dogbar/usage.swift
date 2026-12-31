import Foundation

/// Claude's plan limits, as `claude -p "/usage"` prints them. No AppKit, so the tests reach it.

struct UsageLimit: Equatable {
    /// "Current session", "Current week (all models)", "Current week (Fable)".
    var name: String
    var used: Int
    var resets: Date?

    /// The `!` and amber from here on.
    var isNear: Bool { used >= 80 }

    /// How much of a window that long has gone by, 0 to 1; nil without a reset time.
    func elapsed(of window: TimeInterval, now: Date) -> Double? {
        resets.map { min(max(1 - $0.timeIntervalSince(now) / window, 0), 1) }
    }
}

struct UsageReport: Equatable {
    var session: UsageLimit
    var week: UsageLimit?
    /// A model's own week: named on hover, not drawn.
    var others: [UsageLimit] = []

    static let sessionLength: TimeInterval = 5 * 3600

    /// Past its reset the session's number is an old one.
    func isOver(now: Date) -> Bool { session.resets.map { $0 <= now } ?? false }

    /// Nil when the text has no session line: an API key, a failed request, or new wording.
    init?(text: String, now: Date = Date()) {
        let limits = text.split(separator: "\n").compactMap { Self.limit(String($0), now: now) }
        guard let session = limits.first(where: { $0.name.lowercased().contains("session") }) else { return nil }
        self.session = session
        let weeks = limits.filter { $0.name.lowercased().contains("week") }
        week = weeks.first { $0.name.lowercased().contains("all models") || !$0.name.contains("(") }
        others = limits.filter { $0 != session && $0 != week }
    }

    init(session: UsageLimit, week: UsageLimit?, others: [UsageLimit] = []) {
        self.session = session
        self.week = week
        self.others = others
    }

    /// `Current session: 30% used · 4h of 5h · resets Dec 30 at 2:20pm (Europe/Helsinki)`
    private static func limit(_ line: String, now: Date) -> UsageLimit? {
        guard let match = line.firstMatch(of: /^\s*([^:]+):\s*(\d+)(?:\.\d+)?% used/), let used = Int(match.2) else { return nil }
        return UsageLimit(name: String(match.1), used: used, resets: resetDate(line, now: now))
    }

    /// The day is left out, or the minutes, when they say nothing; there is never a year.
    static func resetDate(_ line: String, now: Date) -> Date? {
        guard let match = line.firstMatch(of: /resets (?:([A-Z][a-z]{2}) (\d{1,2})(?:,| at)? )?(\d{1,2})(?::(\d{2}))?\s?([ap]m)(?: \(([^)]+)\))?/),
              let hour = Int(match.3), (1...12).contains(hour) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = match.6.flatMap { TimeZone(identifier: String($0)) } ?? .current
        var parts = DateComponents(hour: hour % 12 + (match.5 == "pm" ? 12 : 0), minute: match.4.flatMap { Int($0) } ?? 0, second: 0)
        if let name = match.1, let day = match.2.flatMap({ Int($0) }) {
            let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            guard let month = months.firstIndex(of: String(name)) else { return nil }
            parts.month = month + 1
            parts.day = day
            let year = calendar.component(.year, from: now)
            return (year - 1...year + 1).compactMap { parts.year = $0; return calendar.date(from: parts) }
                .min { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) }
        }
        return calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime)
    }
}

/// What one run of the command said.
enum UsageAnswer: Equatable {
    case report(UsageReport)
    case nothing
    /// `/usage` went to the model as a prompt, which costs usage: not to be asked again.
    case prompted

    init(json: String, now: Date = Date()) {
        struct Output: Decodable {
            var result: String?
            var num_turns: Int?
        }
        // A login shell's own greeting may come first.
        let line = json.split(separator: "\n").last { $0.hasPrefix("{") } ?? ""
        guard let output = try? JSONDecoder().decode(Output.self, from: Data(line.utf8)) else { self = .nothing; return }
        if let turns = output.num_turns, turns > 0 { self = .prompted; return }
        self = output.result.flatMap { UsageReport(text: $0, now: now) }.map(Self.report) ?? .nothing
    }
}

enum UsageLook: String, CaseIterable {
    case walk, bowl, ink, surprise

    static let drawn: [UsageLook] = [.walk, .bowl, .ink]

    /// The drawing for an island just opened; a surprise is never the last one again.
    func pick(after last: UsageLook?) -> UsageLook {
        self == .surprise ? Self.drawn.filter { $0 != last }.randomElement() ?? .walk : self
    }
}

/// The card at the end of the island's Home: one of its pages, or tucked away.
enum HomeCard: String {
    case note, usage, hidden

    /// v0.17.2 had only the memo, switched by `homeMemo`.
    init(saved: String?, homeMemo: Bool?) {
        self = saved.flatMap(HomeCard.init(rawValue:)) ?? (homeMemo == false ? .hidden : .note)
    }

    static func pages(note: Bool, usage: Bool) -> [HomeCard] { (note ? [.note] : []) + (usage ? [.usage] : []) }

    /// What shows of `pages`: a page switched off in Settings gives way to the other. Nil without any.
    func shown(among pages: [HomeCard], canHide: Bool) -> HomeCard? {
        self == .hidden && canHide && !pages.isEmpty ? .hidden : pages.contains(self) ? self : pages.first
    }
}

/// A page of the card, in the order a click or a scroll turns them: the memo, then each drawing of the usage.
enum CardPage: Hashable {
    case note, usage(UsageLook)

    static func pages(of cards: [HomeCard]) -> [CardPage] {
        cards.flatMap { $0 == .usage ? UsageLook.drawn.map(CardPage.usage) : [.note] }
    }

    /// The page a click turns to: the first again after the last. With no usage to draw its pages look the same, and `only` stands for all three.
    func next(among pages: [CardPage], only drawing: UsageLook? = nil) -> CardPage {
        let ring = drawing.map { look in pages.filter { $0 == .note || $0 == .usage(look) } } ?? pages
        return ring.firstIndex(of: self).map { ring[($0 + 1) % ring.count] } ?? self
    }
}
