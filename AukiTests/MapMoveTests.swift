import CoreGraphics
import Testing
@testable import Auki

/// When the map moves for a pharmacy: only when it would otherwise not show, and no farther than it takes.
struct MapMoveTests {
    /// An iPhone 17 with a pharmacy's sheet at half the screen: the bar ends at 120 points, the sheet begins at 411.
    let window = CGRect(x: 0, y: 120, width: 402, height: 291)

    private func answer(_ pharmacy: CGPoint, _ position: CGPoint? = CGPoint(x: 286, y: 300)) -> MapMove.Answer {
        MapMove.answer(pharmacy: pharmacy, position: position, window: window)
    }

    @Test func aPharmacyThatShowsMovesNothing() {
        #expect(answer(CGPoint(x: 123, y: 207)) == .stays)
        // Also where the position itself is under the sheet or off the screen.
        #expect(answer(CGPoint(x: 123, y: 207), CGPoint(x: 286, y: 700)) == .stays)
        #expect(answer(CGPoint(x: 123, y: 207), CGPoint(x: -900, y: 300)) == .stays)
        #expect(answer(CGPoint(x: 123, y: 207), nil) == .stays)
        // To the very edges of the room its ring and its name take.
        #expect(answer(CGPoint(x: MapMove.side, y: 120 + MapMove.above)) == .stays)
    }

    @Test func oneUnderTheSheetMovesUpByWhatItTakes() {
        // The room ends 46 points above the sheet, at 365.
        #expect(answer(CGPoint(x: 93, y: 460)) == .pans(CGSize(width: 0, height: -95)))
        // Half under the sheet, or with its name under it, counts as hidden.
        #expect(answer(CGPoint(x: 93, y: 380)) == .pans(CGSize(width: 0, height: -15)))
    }

    @Test func oneUnderTheBarOrOffTheSideMovesIn() {
        #expect(answer(CGPoint(x: 200, y: 100)) == .pans(CGSize(width: 0, height: 54)))
        #expect(answer(CGPoint(x: 10, y: 250)) == .pans(CGSize(width: 24, height: 0)))
        #expect(answer(CGPoint(x: 420, y: 250), CGPoint(x: 286, y: 300)) == .pans(CGSize(width: -52, height: 0)))
        // Both ways at once.
        #expect(answer(CGPoint(x: 10, y: 400)) == .pans(CGSize(width: 24, height: -35)))
    }

    @Test func whenItMovesThePositionStaysInViewToo() {
        // The pharmacy alone would need 95 points; the position, under the sheet as well, needs 120.
        #expect(answer(CGPoint(x: 93, y: 460), CGPoint(x: 200, y: 485)) == .pans(CGSize(width: 0, height: -120)))
    }

    @Test func farApartTheyAreFramedAnew() {
        // The position at the top and the pharmacy far below: no pan holds both at this scale.
        #expect(answer(CGPoint(x: 93, y: 460), CGPoint(x: 286, y: 160)) == .frames)
        #expect(answer(CGPoint(x: 2000, y: 250)) == .frames)
        // Without a position, one a few screens away is framed, one nearby is panned to.
        #expect(answer(CGPoint(x: 2000, y: 250), nil) == .frames)
        #expect(answer(CGPoint(x: 500, y: 250), nil) == .pans(CGSize(width: -132, height: 0)))
    }

    @Test func noRoomAtAllFramesAnew() {
        #expect(MapMove.answer(pharmacy: CGPoint(x: 100, y: 100), position: nil, window: CGRect(x: 0, y: 120, width: 402, height: 60)) == .frames)
    }
}
