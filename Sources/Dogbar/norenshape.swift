import CoreGraphics

/// Noren's sizes and where its window goes. No AppKit, so the tests reach it.

enum NorenTab: Int, CaseIterable {
    case home, reviews, worktrees, memo, keys

    /// The tab `step` away among those shown, around the ends.
    func next(_ step: Int, among shown: [NorenTab]) -> NorenTab {
        guard let index = shown.firstIndex(of: self) else { return shown.first ?? self }
        return shown[((index + step) % shown.count + shown.count) % shown.count]
    }
}

enum NorenStage: Equatable {
    /// At rest: the dog beside the camera, on the side the user chose, a countdown on the other when a meeting is near.
    case ears
    case tray(NorenTab)
    case translate
    case ask

    var isOpen: Bool { self != .ears }
}

/// Where the dog rests with the island: in an ear beside the notch, or among the menu bar's status items, the notch bare.
enum DogPlace: String, CaseIterable {
    case left, right, menuBar

    init(saved: String?, inMenuBar: Bool) {
        self = saved.flatMap(DogPlace.init(rawValue:)) ?? (inMenuBar ? .menuBar : .left)
    }
}

/// The island around the notch: how far it reaches to each side of it, and below.
struct NorenShape: Equatable {
    var left: CGFloat
    var right: CGFloat
    var drop: CGFloat

    /// The curve joining the island to the screen's top edge, outside `left` and `right`.
    static let shoulder: CGFloat = 8
    static let ear: CGFloat = 46
    static let wing: CGFloat = 250
    /// Room for the spring to overshoot while the island changes size, and for the glow of its edge.
    static let slack: CGFloat = 20

    /// Resting: the ear across from the dog only opens for a countdown, so it covers nothing of the menu bar for nothing.
    static func ears(countdownWidth: CGFloat?, dogOnRight: Bool = false) -> NorenShape {
        let other = countdownWidth.map { $0 + 20 } ?? 0
        return NorenShape(left: dogOnRight ? other : ear, right: dogOnRight ? ear : other, drop: 0)
    }

    /// Resting with the dog kept in the menu bar: the notch alone.
    static let bare = NorenShape(left: 0, right: 0, drop: 0)

    static func open(drop: CGFloat) -> NorenShape { NorenShape(left: wing, right: wing, drop: drop) }

    var loose: NorenShape { NorenShape(left: left + Self.slack, right: right + Self.slack, drop: drop + Self.slack) }

    /// Holds both, for the time one becomes the other.
    func union(_ other: NorenShape) -> NorenShape {
        NorenShape(left: max(left, other.left), right: max(right, other.right), drop: max(drop, other.drop))
    }
}

/// The notch of a display, in screen coordinates (origin bottom left).
struct Notch: Equatable {
    var rect: CGRect

    /// From a screen's frame and the sizes of its two areas beside the notch; nil for a display without one.
    init?(screen: CGRect, left: CGSize?, right: CGSize?) {
        guard let left, let right, left.height > 0, screen.width - left.width - right.width > 0 else { return nil }
        rect = CGRect(x: screen.minX + left.width, y: screen.maxY - left.height, width: screen.width - left.width - right.width, height: left.height)
    }

    /// The island's own rect, without the shoulders.
    func body(of shape: NorenShape) -> CGRect {
        CGRect(x: rect.minX - shape.left, y: rect.minY - shape.drop, width: shape.left + rect.width + shape.right, height: rect.height + shape.drop)
    }

    /// The window that holds `shape`: no wider than the island and its shoulders, so nothing beside it loses its clicks.
    func frame(for shape: NorenShape) -> CGRect {
        body(of: shape).insetBy(dx: -NorenShape.shoulder, dy: 0)
    }
}
