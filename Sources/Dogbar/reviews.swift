import Foundation

/// A PR you or your team have a part in reviewing, with what GitHub's `review-requested` searches forget at the first review.
struct Involvement {
    var slug: String
    /// Oldest first. A submitted review ends a request without an event, so only a withdrawal shows as one.
    var requests: [(reviewer: String, withdrawn: Bool)] = []
    /// Each approval still standing: who gave it, and the teams it was given for.
    var approvals: [(author: String, teams: [String])] = []
    /// You reviewed it in any way, a review not yet submitted included.
    var youReviewed = false
}

/// Keeps a PR in the queue until you or your team approve it; logins and team slugs compare without case.
struct ReviewQueue {
    var you: String
    /// `org/team`, or empty.
    var team: String
    /// Empty when the token can't list them; approvals given for the team still count.
    var members: [String]

    /// Slugs for the Me and Team groups. `me` and `team` are the open requests, listed whatever approvals they have: being
    /// asked again counts anew.
    func groups(me: [String], team teamRequests: [String], involved: [Involvement]) -> (me: [String], team: [String]) {
        let known = Dictionary(involved.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        var mine = me, others: [String] = []
        for slug in teamRequests where !mine.contains(slug) {
            if let pr = known[slug], isYours(pr) { mine.append(slug) } else { others.append(slug) }
        }
        let open = Set(mine + others)
        for pr in involved where !open.contains(pr.slug) && wasAsked(pr) && !isApproved(pr) {
            if isYours(pr) { mine.append(pr.slug) } else { others.append(pr.slug) }
        }
        return (mine, others)
    }

    /// Asked of you by name, or reviewed by you and not approved.
    private func isYours(_ pr: Involvement) -> Bool {
        isAsked(you, in: pr) || (pr.youReviewed && !pr.approvals.contains { same($0.author, you) })
    }

    private func wasAsked(_ pr: Involvement) -> Bool {
        if isAsked(you, in: pr) { return true }
        // With no team set, Me lists what any of your teams was asked, so one you reviewed counts as asked.
        return team.isEmpty ? pr.youReviewed && pr.requests.contains { $0.reviewer.contains("/") && isAsked($0.reviewer, in: pr) } : isAsked(team, in: pr)
    }

    private func isAsked(_ reviewer: String, in pr: Involvement) -> Bool {
        pr.requests.last { same($0.reviewer, reviewer) }.map { !$0.withdrawn } ?? false
    }

    private func isApproved(_ pr: Involvement) -> Bool {
        pr.approvals.contains { approval in
            same(approval.author, you)
                || (!team.isEmpty && (members.contains { same($0, approval.author) } || approval.teams.contains { same($0, team) }))
        }
    }

    private func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }
}

/// The row the arrows are on, kept by its id: a refresh that moves the rows never puts another PR under Return.
struct RowPick: Equatable {
    var id: String?

    func index(in rows: [String]) -> Int? { id.flatMap(rows.firstIndex) }

    /// Stops at the ends; with nothing picked, or a pick that is gone, starts from the end it comes from.
    mutating func move(_ step: Int, in rows: [String]) {
        guard !rows.isEmpty else { id = nil; return }
        id = rows[index(in: rows).map { min(max($0 + step, 0), rows.count - 1) } ?? (step > 0 ? 0 : rows.count - 1)]
    }
}
