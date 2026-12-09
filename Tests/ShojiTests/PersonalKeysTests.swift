import Testing
@testable import Shoji

struct PersonalKeysTests {
    @Test func readsTheUsersListAsGroups() {
        let groups = PersonalKeys.parse("""
            stray    before any group
            # Zed
            ⇧⌘E    Files · reveal
            C 1–9\tChrome
            ⌘P Files
              ⌃-   Back  \n
            ## Empty

            # Mac
            fn⌃F3  Dock
            """)
        // A single space stays inside the caps; a line with no gap, and a group with no keys, are left out.
        #expect(groups.map(\.title) == ["Zed", "Mac"])
        #expect(groups[0].keys == [
            .init(caps: "⇧⌘E", label: "Files · reveal"), .init(caps: "C 1–9", label: "Chrome"), .init(caps: "⌃-", label: "Back"),
        ])
        #expect(groups[1].keys == [.init(caps: "fn⌃F3", label: "Dock")])

        // Until there's a keys.txt, the starter list.
        let starter = PersonalKeys.parse(PersonalKeys.starter)
        #expect(starter.map(\.title) == ["Mac", "Zed"])
        #expect(starter[1].keys.count == 14)
    }

    @Test func showsTheFirstKeysOfALongList() {
        let key = KeyGroup.Key(caps: "⌘X", label: "Cut")
        let groups = [KeyGroup(title: "A", keys: Array(repeating: key, count: 3)), KeyGroup(title: "B", keys: Array(repeating: key, count: 4))]
        let shown = PersonalKeys.capped(groups, to: 5)
        #expect(shown.groups.map(\.keys.count) == [3, 2])
        #expect(shown.hidden == 2)
        #expect(PersonalKeys.capped(groups, to: 3).groups.map(\.title) == ["A"])
    }
}
