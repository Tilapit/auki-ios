import CoreGraphics
import Testing
@testable import Auki

/// Which pharmacy a tap on the map picks: the one whose disc the tap is in, and no other.
struct MarkerPickTests {
    let markers = [
        MarkerPick.Marker(id: "a", centre: CGPoint(x: 100, y: 100)),
        MarkerPick.Marker(id: "b", centre: CGPoint(x: 120, y: 100)),
        MarkerPick.Marker(id: "c", centre: CGPoint(x: 300, y: 300)),
    ]

    @Test func aTapOnADiscPicksItsPharmacy() {
        #expect(MarkerPick.marker(at: CGPoint(x: 300, y: 300), among: markers) == "c")
        // The disc is 30 points across: 15 from the middle is still on it.
        #expect(MarkerPick.marker(at: CGPoint(x: 315, y: 300), among: markers) == "c")
        #expect(MarkerPick.marker(at: CGPoint(x: 300, y: 289), among: markers) == "c")
    }

    @Test func aTapBesideADiscPicksNothing() {
        // 16 points away: outside the disc, though inside the 44 points the marker is laid out in.
        #expect(MarkerPick.marker(at: CGPoint(x: 316, y: 300), among: markers) == nil)
        // In the halo, which reaches 44 points from the middle.
        #expect(MarkerPick.marker(at: CGPoint(x: 300, y: 330), among: markers) == nil)
        #expect(MarkerPick.marker(at: CGPoint(x: 200, y: 200), among: markers) == nil)
        #expect(MarkerPick.marker(at: CGPoint(x: 0, y: 0), among: []) == nil)
    }

    @Test func whereDiscsOverlapTheNearerMiddleWins() {
        #expect(MarkerPick.marker(at: CGPoint(x: 108, y: 100), among: markers) == "a")
        #expect(MarkerPick.marker(at: CGPoint(x: 112, y: 100), among: markers) == "b")
    }

    @Test func ofTwoAsNearTheOneDrawnLaterWinsAsItLiesOnTop() {
        #expect(MarkerPick.marker(at: CGPoint(x: 110, y: 100), among: markers) == "b")
        #expect(MarkerPick.marker(at: CGPoint(x: 110, y: 100), among: markers.reversed()) == "a")
    }

    @Test func thePickedMarkerIsLargerAndSoIsWhatATapOnItReaches() {
        // Picked, the disc is 40 points across with a ring 4 points outside it.
        let picked = [MarkerPick.Marker(id: "c", centre: CGPoint(x: 300, y: 300), selected: true)]
        #expect(MarkerPick.marker(at: CGPoint(x: 324, y: 300), among: picked) == "c")
        #expect(MarkerPick.marker(at: CGPoint(x: 325, y: 300), among: picked) == nil)
        #expect(MarkerPick.radius(selected: false) == 15)
    }

    @Test func aTapOffEveryMarkerIsOnBareMap() {
        let markers = [MarkerPick.Marker(id: "a", centre: CGPoint(x: 100, y: 100)), MarkerPick.Marker(id: "b", centre: CGPoint(x: 300, y: 100), selected: true)]
        #expect(MarkerPick.isOff(CGPoint(x: 200, y: 100), among: markers))
        #expect(MarkerPick.isOff(CGPoint(x: 100, y: 131), among: markers))
        // Beside a disc, where a finger may have missed it: neither a pick nor off.
        #expect(!MarkerPick.isOff(CGPoint(x: 120, y: 100), among: markers))
        #expect(MarkerPick.marker(at: CGPoint(x: 120, y: 100), among: markers) == nil)
        #expect(!MarkerPick.isOff(CGPoint(x: 100, y: 100), among: markers))
        #expect(MarkerPick.isOff(CGPoint(x: 5, y: 5), among: []))
    }
}
