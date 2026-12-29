import CoreGraphics
import Testing
@testable import Shoji

/// Noren, the dog's island: where its window goes around a notch.
struct NorenTests {
    /// A 14-inch MacBook Pro's built-in display, as `NSScreen` reports it.
    private let notch = Notch(screen: CGRect(x: 0, y: 0, width: 1800, height: 1169), left: CGSize(width: 790, height: 38), right: CGSize(width: 790, height: 38))

    @Test func theNotchIsWhatTheTwoAreasLeaveBetweenThem() throws {
        #expect(try #require(notch).rect == CGRect(x: 790, y: 1131, width: 220, height: 38))
        // Beside another display, the built-in one's own origin counts.
        let second = try #require(Notch(screen: CGRect(x: -1512, y: 100, width: 1512, height: 982), left: CGSize(width: 663, height: 32), right: CGSize(width: 663, height: 32)))
        #expect(second.rect == CGRect(x: -849, y: 1050, width: 186, height: 32))
        #expect(Notch(screen: CGRect(x: 0, y: 0, width: 2560, height: 1440), left: nil, right: nil) == nil)
        #expect(Notch(screen: CGRect(x: 0, y: 0, width: 2560, height: 1440), left: .zero, right: .zero) == nil)
    }

    @Test func theWindowIsNoLargerThanTheIsland() throws {
        let notch = try #require(notch)
        // Resting, the ear across from the dog opens only for a countdown.
        #expect(notch.frame(for: .ears(countdownWidth: nil)) == CGRect(x: 736, y: 1131, width: 282, height: 38))
        #expect(notch.frame(for: .ears(countdownWidth: 26)) == CGRect(x: 736, y: 1131, width: 328, height: 38))
        #expect(notch.frame(for: .ears(countdownWidth: nil, dogOnRight: true)) == CGRect(x: 782, y: 1131, width: 282, height: 38))
        #expect(notch.frame(for: .ears(countdownWidth: 26, dogOnRight: true)) == CGRect(x: 736, y: 1131, width: 328, height: 38))
        // With the dog kept in the menu bar, the notch and its shoulders.
        #expect(notch.frame(for: .bare) == CGRect(x: 782, y: 1131, width: 236, height: 38))
        let open = NorenShape.open(drop: 140)
        #expect(notch.body(of: open) == CGRect(x: 540, y: 991, width: 720, height: 178))
        #expect(notch.frame(for: open) == CGRect(x: 532, y: 991, width: 736, height: 178))
        // Between two shapes the window holds both.
        let both = NorenShape.ears(countdownWidth: 26).union(open.loose)
        #expect(both == NorenShape(left: 270, right: 270, drop: 160))
        #expect(open.union(.ears(countdownWidth: nil)) == open)
    }

    @Test func theIslandIsTheFormUntilTheDropdownIsChosen() {
        #expect(DogForm(saved: nil) == .island)
        #expect(DogForm(saved: "dropdown") == .dropdown)
        #expect(DogForm(saved: "something newer") == .island)
    }

    @Test func theDogRestsLeftUntilAnotherPlaceIsChosen() {
        #expect(DogPlace(saved: nil, inMenuBar: false) == .left)
        #expect(DogPlace(saved: "right", inMenuBar: false) == .right)
        // The switch v0.17.1 had counts until a place is saved.
        #expect(DogPlace(saved: nil, inMenuBar: true) == .menuBar)
        #expect(DogPlace(saved: "left", inMenuBar: true) == .left)
    }

    @Test func arrowsGoAroundTheTabsThatShow() {
        let shown: [NorenTab] = [.home, .reviews, .keys]
        #expect(NorenTab.home.next(1, among: shown) == .reviews)
        #expect(NorenTab.home.next(-1, among: shown) == .keys)
        #expect(NorenTab.keys.next(1, among: shown) == .home)
        // A tab switched off meanwhile falls back to the first.
        #expect(NorenTab.memo.next(1, among: shown) == .home)
        #expect(NorenStage.tray(.home).isOpen && NorenStage.ask.isOpen && !NorenStage.ears.isOpen)
    }
}
