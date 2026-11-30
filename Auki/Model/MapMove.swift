import CoreGraphics

/// When the map moves for a pharmacy, and how far. Pure: the map gives the points, this answers.
///
/// Opening a pharmacy moves one thing, its sheet. The map moves with it only when the pharmacy
/// would otherwise be under the sheet, under the bar or off the screen, and then no farther than
/// it takes.
enum MapMove {
    /// Room around a marker's middle for what it shows: the picked one's ring is 24 points from
    /// it, and its name stands under that.
    static let side: CGFloat = 34
    static let above: CGFloat = 34
    static let below: CGFloat = 46

    /// How much of the screen a pharmacy's sheet covers at half the screen. The system's medium
    /// place is a little more than half: 459 of 874 points on an iPhone 17 with iOS 27.2.
    static let detailsShare: CGFloat = 0.53

    enum Answer: Equatable {
        /// The pharmacy shows where it is: the map stands still.
        case stays
        /// The map's content moves by this much, at the same scale.
        case pans(CGSize)
        /// Too far away to pan to at this scale: the map looks at the pharmacy and the position anew.
        case frames
    }

    /// `window` is the part of the screen the map shows in, between the bar and the sheet;
    /// `pharmacy` and `position` are where the two are on the screen now.
    static func answer(pharmacy: CGPoint, position: CGPoint?, window: CGRect) -> Answer {
        // (A rectangle's negative height reads as its positive one: asked of the window itself.)
        guard window.width > 2 * side, window.height > above + below else { return .frames }
        let room = CGRect(x: window.minX + side, y: window.minY + above, width: window.width - 2 * side, height: window.height - above - below)
        if room.contains(pharmacy) { return .stays }
        // It has to move: then the position stays in view too, where both fit at this scale.
        var both = CGRect(origin: pharmacy, size: .zero)
        if let position {
            both = both.union(CGRect(origin: position, size: .zero))
            if both.width > room.width || both.height > room.height { return .frames }
        } else if abs(pharmacy.x - room.midX) > 2 * window.width || abs(pharmacy.y - room.midY) > 2 * window.height {
            return .frames
        }
        return .pans(CGSize(width: inside(both.minX, both.maxX, room.minX, room.maxX), height: inside(both.minY, both.maxY, room.minY, room.maxY)))
    }

    /// The least move that takes what lies between `low` and `high` inside the room.
    private static func inside(_ low: CGFloat, _ high: CGFloat, _ roomLow: CGFloat, _ roomHigh: CGFloat) -> CGFloat {
        if low < roomLow { return roomLow - low }
        if high > roomHigh { return roomHigh - high }
        return 0
    }
}
