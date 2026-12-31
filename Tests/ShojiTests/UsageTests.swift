import Foundation
import Testing
@testable import Shoji

/// Claude's usage on the island's Home: what `/usage` prints, and the card it shares with the memo.
struct UsageTests {
    private let text = """
        You are currently using your subscription to power your Claude Code usage

        Current session: 42% used · 3h 3m of 5h · resets Dec 30 at 3:40pm (Europe/Helsinki)
        Current week (all models): 35% used · day 4 of 7 · resets Jan 2 at 3pm (Europe/Helsinki)
        Current week (Fable): 81% used · resets Jan 2 at 3pm (Europe/Helsinki)

        What's contributing to your usage?
        Last 24h · 988 requests · 13 sessions
          78%  Start fresh when you switch tasks · run /clear
        """
    private let now = date("2026-12-30T11:40:00Z")

    private static func date(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

    @Test func theLimitsAreReadFromTheText() throws {
        let report = try #require(UsageReport(text: text, now: now))
        #expect(report.session == UsageLimit(name: "Current session", used: 42, resets: Self.date("2026-12-30T13:40:00Z")))
        // A reset past New Year is next year's.
        #expect(report.week == UsageLimit(name: "Current week (all models)", used: 35, resets: Self.date("2027-01-02T13:00:00Z")))
        #expect(report.others.map(\.name) == ["Current week (Fable)"])
        #expect(!report.session.isNear && report.others[0].isNear)
        #expect(report.session.elapsed(of: UsageReport.sessionLength, now: now) == 0.6)
        #expect(!report.isOver(now: now) && report.isOver(now: now.addingTimeInterval(7200)))
    }

    @Test func aResetWithoutADayIsTheNextOne() {
        #expect(UsageReport.resetDate("resets 3:40pm (Europe/Helsinki)", now: now) == Self.date("2026-12-30T13:40:00Z"))
        #expect(UsageReport.resetDate("resets 12am (Europe/Helsinki)", now: now) == Self.date("2026-12-30T22:00:00Z"))
        #expect(UsageReport.resetDate("resets soon", now: now) == nil)
    }

    @Test func whatIsNotUsageIsNeverShownAsUsage() throws {
        func json(_ result: String, turns: Int) throws -> String {
            String(decoding: try JSONSerialization.data(withJSONObject: ["result": result, "num_turns": turns]), as: UTF8.self)
        }
        let report = try #require(UsageReport(text: text, now: now))
        #expect(UsageAnswer(json: try json(text, turns: 0), now: now) == .report(report))
        #expect(UsageAnswer(json: "Welcome back\n" + (try json(text, turns: 0)), now: now) == .report(report))
        // Answered by the model: it cost usage, whatever it says.
        #expect(UsageAnswer(json: try json(text, turns: 1), now: now) == .prompted)
        #expect(UsageAnswer(json: try json("Usage is not available", turns: 0), now: now) == .nothing)
        #expect(UsageAnswer(json: "zsh:1: command not found: claude", now: now) == .nothing)
    }

    @Test func aSurpriseIsNeverTheLastDrawingAgain() {
        for last in UsageLook.drawn {
            for _ in 0..<20 {
                let next = UsageLook.surprise.pick(after: last)
                #expect(next != last && UsageLook.drawn.contains(next))
            }
        }
        #expect(UsageLook.bowl.pick(after: .bowl) == .bowl)
    }

    @Test func theCardShowsWhatIsSwitchedOn() {
        // A memo folded away before there were pages stays so.
        #expect(HomeCard(saved: nil, homeMemo: false) == .hidden)
        #expect(HomeCard(saved: nil, homeMemo: nil) == .note)
        #expect(HomeCard(saved: "usage", homeMemo: false) == .usage)

        let both = HomeCard.pages(note: true, usage: true)
        #expect(HomeCard.usage.shown(among: both, canHide: true) == .usage)
        #expect(HomeCard.usage.shown(among: [.note], canHide: true) == .note)
        #expect(HomeCard.hidden.shown(among: both, canHide: true) == .hidden)
        // With nothing else on Home, there is nothing to give the room to.
        #expect(HomeCard.hidden.shown(among: both, canHide: false) == .note)
        #expect(HomeCard.hidden.shown(among: [], canHide: true) == nil)

        // A click goes round the memo and every drawing; alone, the memo has nowhere to turn.
        let ring = CardPage.pages(of: both)
        #expect(ring == [.note, .usage(.walk), .usage(.bowl), .usage(.ink)])
        #expect(ring.map { $0.next(among: ring) } == [.usage(.walk), .usage(.bowl), .usage(.ink), .note])
        #expect(CardPage.note.next(among: CardPage.pages(of: [.note])) == .note)
        // With no usage to draw, one drawing's page stands for the three.
        #expect([CardPage.note, .usage(.bowl)].map { $0.next(among: ring, only: .bowl) } == [.usage(.bowl), .note])
        #expect(CardPage.usage(.bowl).next(among: CardPage.pages(of: [.usage]), only: .bowl) == .usage(.bowl))
    }
}
