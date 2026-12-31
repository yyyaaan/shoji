import Testing

struct ReviewQueueTests {
    private let queue = ReviewQueue(you: "Akita", team: "acme/devs", members: ["akita", "shiba"])

    private func groups(_ pr: Involvement, in queue: ReviewQueue? = nil) -> [[String]] {
        let result = (queue ?? self.queue).groups(me: [], team: [], involved: [pr])
        return [result.me, result.team]
    }

    @Test func staysUntilYouOrYourTeamApprove() {
        // A comment-only review ended the request; the PR stays yours.
        var pr = Involvement(slug: "web#1", requests: [("akita", false)], youReviewed: true)
        #expect(groups(pr) == [["web#1"], []])
        pr.approvals = [("outsider", ["acme/experts"])]
        #expect(groups(pr) == [["web#1"], []])
        pr.approvals = [("Shiba", [])]
        #expect(groups(pr) == [[], []])
        pr.approvals = [("akita", ["acme/devs"])]
        #expect(groups(pr) == [[], []])

        // Asked of the team: a teammate's comment leaves it the team's, yours makes it yours.
        pr = Involvement(slug: "web#2", requests: [("Acme/Devs", false)])
        #expect(groups(pr) == [[], ["web#2"]])
        pr.youReviewed = true
        #expect(groups(pr) == [["web#2"], []])
        pr.approvals = [("newcomer", ["Acme/Devs"])]
        #expect(groups(pr) == [[], []])
    }

    @Test func onlyWhatWasAskedAndNotWithdrawn() {
        #expect(groups(Involvement(slug: "web#1", youReviewed: true)) == [[], []])
        #expect(groups(Involvement(slug: "web#1", requests: [("acme/experts", false)], youReviewed: true)) == [[], []])
        #expect(groups(Involvement(slug: "web#1", requests: [("akita", false), ("akita", true)])) == [[], []])
        #expect(groups(Involvement(slug: "web#1", requests: [("akita", true), ("akita", false)])) == [["web#1"], []])
    }

    @Test func withoutATeamOnlyYourApprovalCounts() {
        let alone = ReviewQueue(you: "akita", team: "", members: [])
        var pr = Involvement(slug: "web#1", requests: [("akita", false)], approvals: [("shiba", [""])], youReviewed: true)
        #expect(groups(pr, in: alone) == [["web#1"], []])
        pr.approvals.append(("akita", []))
        #expect(groups(pr, in: alone) == [[], []])
        #expect(groups(Involvement(slug: "web#2", requests: [("", false)]), in: alone) == [[], []])
        // Asked of a team of yours, then reviewed by you with a comment.
        #expect(groups(Involvement(slug: "web#3", requests: [("acme/devs", false)], youReviewed: true), in: alone) == [["web#3"], []])
        #expect(groups(Involvement(slug: "web#3", requests: [("acme/devs", false)]), in: alone) == [[], []])
    }

    @Test func openRequestsAlwaysShowAndEachPROnce() {
        // Asked again after an approval, and one asked of both you and the team.
        let approved = Involvement(slug: "web#1", requests: [("acme/devs", false)], approvals: [("akita", [])], youReviewed: true)
        let both = Involvement(slug: "web#2", requests: [("akita", false), ("acme/devs", false)])
        let result = queue.groups(me: ["web#3"], team: ["web#1", "web#2", "web#3"], involved: [approved, both])
        #expect(result.me == ["web#3", "web#2"])
        #expect(result.team == ["web#1"])
    }

    @Test func aPickedRowIsFollowedWhenTheListChanges() {
        var pick = RowPick()
        pick.move(1, in: ["web#1", "web#2", "web#3"])
        #expect(pick.id == "web#1")
        // A refresh puts a new PR on top.
        let refreshed = ["api#9", "web#1", "web#2"]
        #expect(pick.index(in: refreshed) == 1)
        pick.move(1, in: refreshed)
        #expect(pick.id == "web#2")
        pick.move(1, in: refreshed)
        #expect(pick.id == "web#2")

        // Approved meanwhile: nothing is picked, and the arrows start again from the end they come from.
        #expect(pick.index(in: ["api#9", "web#1"]) == nil)
        pick.move(1, in: ["api#9", "web#1"])
        #expect(pick.id == "api#9")
        pick.id = nil
        pick.move(-1, in: ["api#9", "web#1"])
        #expect(pick.id == "web#1")
        pick.move(1, in: [])
        #expect(pick.id == nil)
    }
}
