import Testing
@testable import Auki

/// The walking route on the map and the halo: which pharmacy each goes to, and the line from
/// the answer Apple already gave. The web's `routeTo` (`components/ResultsView.tsx`) and
/// `routeLine` (`lib/walking.ts`).
struct RouteLineTests {
    let listings = ListingTests()
    var midnight: Int { listings.midnight }
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Int { listings.at(day, hour, minute) }

    let way = [LatLon(lat: 60.1691, lon: 24.9318), LatLon(lat: 60.1695, lon: 24.9330), LatLon(lat: 60.1699, lon: 24.9341)]
    func walk(_ seconds: Double, path: [LatLon]? = nil) -> Walk { Walk(meters: seconds * 1.3, seconds: seconds, path: path ?? way) }

    /// At 20.00 on Monday: c1 is closed, o1 open until 24, o2 open until 22.
    func found(o1Meters: Double = 300) -> [Found] {
        [
            Found(pharmacy: listings.pharmacy("c1", open: [(at(1, 8), at(1, 18))]), meters: 100),
            Found(pharmacy: listings.pharmacy("o1", open: [(at(0, 8), at(0, 24))]), meters: o1Meters),
            Found(pharmacy: listings.pharmacy("o2", open: [(at(0, 8), at(0, 22))]), meters: 500),
        ]
    }

    @Test func withNothingPickedTheRouteGoesToTheNearestOpenOne() {
        let listing = Listing(found: found(), walks: ["c1": walk(90), "o1": walk(300), "o2": walk(420)], now: at(0, 20))
        #expect(RouteLine.target(in: listing, selectedID: nil)?.id == "o1")
        #expect(RouteLine.halo(in: listing)?.id == "o1")
    }

    @Test func aPickedPharmacyHasTheRouteWhateverItsStatusAndTheHaloStays() {
        let listing = Listing(found: found(), walks: ["c1": walk(90), "o1": walk(300), "o2": walk(420)], now: at(0, 20))
        #expect(RouteLine.target(in: listing, selectedID: "c1")?.id == "c1")
        #expect(RouteLine.target(in: listing, selectedID: "o2")?.id == "o2")
        // The halo marks the nearest open one, not the pick.
        #expect(RouteLine.halo(in: listing)?.id == "o1")
    }

    @Test func aPickedPharmacyWithoutAWalkingRouteHasNoLineAndNoOtherIsDrawnInstead() {
        // o2: Apple has no walking route there.
        let listing = Listing(found: found(), walks: ["c1": walk(90), "o1": walk(300)], now: at(0, 20))
        #expect(RouteLine.target(in: listing, selectedID: "o2") == nil)
        // An answer without a line, or with an empty one, draws nothing either.
        let lineless = Listing(found: found(), walks: ["c1": walk(90), "o1": Walk(meters: 400, seconds: 300), "o2": walk(420, path: [])], now: at(0, 20))
        #expect(RouteLine.target(in: lineless, selectedID: nil) == nil)
        #expect(RouteLine.target(in: lineless, selectedID: "o2") == nil)
    }

    @Test func noRouteWithoutWalkingTimes() {
        // The list is by straight line: there is no answer to draw from.
        let listing = Listing(found: found(), now: at(0, 20))
        #expect(RouteLine.target(in: listing, selectedID: nil) == nil)
        #expect(RouteLine.target(in: listing, selectedID: "o1") == nil)
        // The halo needs no walking time: it marks the nearest open one.
        #expect(RouteLine.halo(in: listing)?.id == "o1")
    }

    @Test func withNothingPickedNoRouteToAPharmacyThatClosesBeforeTheWalkEnds() {
        // At 23.50 o1 closes in ten minutes, and the walk there takes fifteen.
        let found = [
            Found(pharmacy: listings.pharmacy("o1", open: [(at(0, 8), at(0, 24))]), meters: 300),
            Found(pharmacy: listings.pharmacy("o3", open: [(at(0, 8), at(1, 2))]), meters: 900),
        ]
        let listing = Listing(found: found, walks: ["o1": walk(900), "o3": walk(800)], now: at(0, 23, 50))
        #expect(listing.lead?.tooLate == true)
        #expect(RouteLine.target(in: listing, selectedID: nil) == nil)
        // Picked, it has its route all the same, as on the web.
        #expect(RouteLine.target(in: listing, selectedID: "o1")?.id == "o1")
        #expect(RouteLine.halo(in: listing)?.id == "o1")
    }

    @Test func noRouteBeyondAWalk() {
        // 3.2 km in a straight line: the route button names no way of travel there, and the map draws no walk.
        let listing = Listing(found: found(o1Meters: 3200), walks: ["c1": walk(90), "o1": walk(2600), "o2": walk(420)], now: at(0, 20))
        #expect(RouteLine.target(in: listing, selectedID: nil) == nil)
        #expect(RouteLine.target(in: listing, selectedID: "o1") == nil)
    }

    @Test func noHaloWhenNothingIsOpenAndTheFartherOpenOneHasItButNoRoute() {
        let closed = [Found(pharmacy: listings.pharmacy("c1", open: [(at(1, 8), at(1, 18))]), meters: 100)]
        let none = Listing(found: closed, walks: ["c1": walk(90)], now: at(0, 23))
        #expect(RouteLine.halo(in: none) == nil)
        #expect(RouteLine.target(in: none, selectedID: nil) == nil)

        let far = Found(pharmacy: listings.pharmacy("n9", open: [(at(0, 20), at(1, 2))]), meters: 2300)
        let withFar = Listing(found: closed, farOpen: far, walks: ["c1": walk(90)], now: at(0, 23))
        #expect(RouteLine.halo(in: withFar)?.id == "n9")
        // The farther one has no walking time, so no line to draw.
        #expect(RouteLine.target(in: withFar, selectedID: nil) == nil)
        #expect(RouteLine.target(in: withFar, selectedID: "n9") == nil)
    }

    @Test func theLineIsJoinedToThePositionAndToThePharmacy() {
        let here = LatLon(lat: 60.1689, lon: 24.9316)
        let there = LatLon(lat: 60.1700, lon: 24.9343)
        #expect(RouteLine.line(from: here, path: way, to: there) == [here] + way + [there])
        // A point that is no point is left out, not drawn.
        #expect(RouteLine.line(from: here, path: [way[0], LatLon(lat: .nan, lon: 24.93), way[2]], to: there) == [here, way[0], way[2], there])
    }

    @Test func theLineOutlivesTheFloorOfTheStraightLine() {
        // A walk raised to the straight line at walking speed keeps Apple's way.
        #expect(Walking.atLeastStraight(Walk(meters: 420, seconds: 300, path: way), straight: 500) == Walk(meters: 500, seconds: 360, path: way))
    }
}

/// The halo comes in once, as the web's keyframes: hidden until its marker is there, at 118 %
/// and full strength 40 % of the way, then at its size.
struct HaloMotionTests {
    @Test func itComesInOnceAndThenStays() {
        #expect(HaloMotion.at(0) == (0.7, 0))
        #expect(HaloMotion.at(0.18) == (0.7, 0))
        let peak = HaloMotion.at(0.18 + 0.4 * 1.4)
        #expect(abs(peak.scale - 1.18) < 0.001 && abs(peak.opacity - 1) < 0.001)
        #expect(HaloMotion.at(0.18 + 1.4) == (1, 1))
        #expect(HaloMotion.at(3600) == (1, 1))
        #expect(!HaloMotion.done(1.5))
        #expect(HaloMotion.done(1.58))
        // On the way it never goes past 118 %, and never fades once it is there.
        var lastOpacity = 0.0
        for step in 0...158 {
            let now = HaloMotion.at(Double(step) / 100)
            #expect(now.scale >= 0.7 && now.scale <= 1.18 + 1e-9)
            #expect(now.opacity >= lastOpacity - 1e-9)
            lastOpacity = now.opacity
        }
    }
}

/// The line comes with the walking times: the same answers, no request of its own.
@MainActor
struct RouteLineSearchTests {
    let search = WalkingSearchTests()
    let way = [LatLon(lat: 60.1693, lon: 24.9340), LatLon(lat: 60.1699, lon: 24.9395)]

    @Test func theLineIsInTheAnswerTheListAlreadyWaitedFor() async throws {
        let source = WalkingSearchTests.Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650, path: way)), .noRoute])
        let model = search.model(source)
        try await model.find(from: search.stores.position)
        let listing = model.listing(at: search.noon)

        let target = RouteLine.target(in: listing, selectedID: nil)
        #expect(target?.id == "n2")
        #expect(target?.walk?.path == way)
        // Picking another pharmacy asks Apple for nothing: n1's answer had no line, so there is none to draw.
        #expect(RouteLine.target(in: listing, selectedID: "n1") == nil)
        #expect(source.calls == 1)
    }

    @Test func aSearchFromAboutTheSamePlaceKeepsTheLineItRemembered() async throws {
        let source = WalkingSearchTests.Source([.walk(Walk(meters: 1400, seconds: 1100, path: way)), .walk(Walk(meters: 900, seconds: 650, path: way)), .noRoute])
        let model = search.model(source)
        try await model.find(from: search.stores.position)
        try await model.find(from: LatLon(lat: search.stores.position.lat + 0.0001, lon: search.stores.position.lon))

        #expect(source.calls == 1)
        #expect(model.walks?["n2"]?.path == way)
    }
}
