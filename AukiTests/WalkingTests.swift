import Foundation
import Testing
@testable import Auki

/// Walking times: the web's rules of `lib/walking.ts` (PLAN.md 7.1, step 5), with Apple asked
/// where the web asks its own server. No test reaches Apple: the model is given a source of its own.
struct WalkingRuleTests {
    func found(_ id: String, _ meters: Double) -> Found {
        Found(pharmacy: TilePharmacy(id: id, lat: 60.17, lon: 24.94, name: id, street: nil, country: "FI", zone: "Europe/Helsinki", generated: 0, windowFrom: 0, windowUntil: 1, hours: .missing), meters: meters)
    }

    @Test func anAnswerIsUsedAgainOnlyForAboutTheSamePlaceAndForTenMinutes() {
        let here = LatLon(lat: 60.16892, lon: 24.93168)
        let kept = Walking.Remembered(from: here, answer: .walk(Walk(meters: 400, seconds: 300)), at: 1000)
        #expect(Walking.reusable(kept, from: here, now: 1000 + 599) == kept.answer)
        #expect(Walking.reusable(kept, from: LatLon(lat: here.lat + 0.0002, lon: here.lon), now: 1000) == kept.answer)
        // About 45 m away, or ten minutes later: asked again.
        #expect(Walking.reusable(kept, from: LatLon(lat: here.lat + 0.0004, lon: here.lon), now: 1000) == nil)
        #expect(Walking.reusable(kept, from: here, now: 1000 + 600) == nil)
        #expect(Walking.reusable(Walking.Remembered(from: here, answer: .noRoute, at: 1000), from: here, now: 1001) == .noRoute)
        #expect(Walking.reusable(Walking.Remembered(from: here, answer: .unknown, at: 1000), from: here, now: 1001) == nil)
        #expect(Walking.reusable(nil, from: here, now: 1000) == nil)
    }

    @Test func minutesAreWholeAndRoundedUpAndNeverZero() {
        #expect(Walking.minutes(0) == 1)
        #expect(Walking.minutes(59) == 1)
        #expect(Walking.minutes(60) == 1)
        #expect(Walking.minutes(61) == 2)
        #expect(Walking.minutes(180) == 3)
        #expect(Walking.minutes(.nan) == 1)
    }

    @Test func aWalkIsNeverShorterThanTheStraightLineAtWalkingSpeed() {
        // 500 m in a straight line take 360 s at 5 km/h: a shorter answer is raised to it.
        #expect(Walking.atLeastStraight(Walk(meters: 420, seconds: 300), straight: 500) == Walk(meters: 500, seconds: 360))
        #expect(Walking.atLeastStraight(Walk(meters: 900, seconds: 700), straight: 500) == Walk(meters: 900, seconds: 700))
    }

    @Test func thePositionIsRoundedToAboutAMetre() {
        #expect(Walking.rounded(LatLon(lat: 60.1689234, lon: 24.9316789)) == LatLon(lat: 60.16892, lon: 24.93168))
    }

    @Test func everyAnswerReadOrNoWalkingOrderAtAll() {
        let candidates = [found("a", 100), found("b", 200), found("c", 300)]
        let walk = Walk(meters: 400, seconds: 300)

        let all = Walking.walks([.walk(walk), .noRoute, .walk(walk)], for: candidates)
        #expect(all?.keys.sorted() == ["a", "c"])

        // One that didn't come, or can't be read: the whole list is by straight line.
        #expect(Walking.walks([.walk(walk), .unknown, .walk(walk)], for: candidates) == nil)
        #expect(Walking.walks([.walk(walk), .walk(Walk(meters: .nan, seconds: 1)), .walk(walk)], for: candidates) == nil)
        #expect(Walking.walks([.walk(walk), .walk(walk)], for: candidates) == nil)
        // No walking route to any of them: there is no walking order to show.
        #expect(Walking.walks([.noRoute, .noRoute, .noRoute], for: candidates) == nil)
    }

    @Test func theOrderIsByWalkingTimeThenDistanceAndThoseWithoutARouteComeLast() {
        let candidates = [found("a", 100), found("b", 200), found("c", 300), found("d", 400), found("e", 500)]
        let walks = [
            "a": Walk(meters: 900, seconds: 700),
            "b": Walk(meters: 300, seconds: 240),
            // The same time as b, a shorter way.
            "d": Walk(meters: 290, seconds: 240),
            "e": Walk(meters: 600, seconds: 500),
        ]
        #expect(Walking.ordered(candidates, by: walks).map(\.pharmacy.id) == ["d", "b", "e", "a", "c"])
        // Without walking times the straight-line order stands.
        #expect(Walking.ordered(candidates, by: nil).map(\.pharmacy.id) == ["a", "b", "c", "d", "e"])
    }
}

/// What the results show with walking times: the minutes, ehditkö in the card, the next open one.
struct WalkingListingTests {
    // Monday 23 November 2026, 00:00 in Helsinki.
    let midnight = 1_795_384_800
    func at(_ hour: Int, _ minute: Int = 0) -> Int { midnight + hour * 3600 + minute * 60 }

    func pharmacy(_ id: String, open: (Int, Int)?) -> TilePharmacy {
        TilePharmacy(
            id: id, lat: 60.17, lon: 24.94, name: "Apteekki \(id)", street: nil, country: "FI", zone: "Europe/Helsinki",
            generated: midnight + 3600, windowFrom: midnight, windowUntil: midnight + 8 * 86_400,
            hours: open.map { .parsed(open: [Interval(from: $0.0, to: $0.1)], unknown: [], raw: nil) } ?? .missing
        )
    }

    @Test func theRowsCarryTheirWalksAndTheCardItsTimeline() {
        let found = [
            Found(pharmacy: pharmacy("n1", open: (at(8), at(21))), meters: 180),
            Found(pharmacy: pharmacy("n2", open: (at(8), at(24))), meters: 300),
        ]
        let walks = ["n1": Walk(meters: 230, seconds: 170), "n2": Walk(meters: 380, seconds: 290)]
        let listing = Listing(found: found, walks: walks, now: at(20, 41))
        #expect(listing.onFoot)
        #expect(listing.rows.map { $0.walk?.minutes } == [3, 5])
        #expect(listing.lead?.id == "n1")
        // 20.41 and three minutes: there at 20.44, sixteen minutes before it closes.
        #expect(listing.ehditko == .timeline(arrives: at(20, 44), closes: at(21), slackMin: 16))
        #expect(listing.nextOpen?.id == "n2")
        #expect(listing.rows.allSatisfy { !$0.tooLate })
    }

    @Test func withoutWalksTheCardSaysNothingOfEhditko() {
        let found = [Found(pharmacy: pharmacy("n1", open: (at(8), at(21))), meters: 180)]
        let listing = Listing(found: found, now: at(20, 41))
        #expect(!listing.onFoot)
        #expect(listing.rows[0].walk == nil)
        #expect(listing.ehditko == .none)
    }

    @Test func tooLateForTheNearestOpenOneTheNextOneInTimeIsOffered() {
        let found = [
            Found(pharmacy: pharmacy("n1", open: (at(8), at(21))), meters: 500),
            Found(pharmacy: pharmacy("n2", open: (at(9), at(18))), meters: 600),
            Found(pharmacy: pharmacy("n3", open: (at(8), at(24))), meters: 900),
        ]
        // Eleven minutes to the first: at 21.01 the door is locked.
        let walks = ["n1": Walk(meters: 700, seconds: 640), "n2": Walk(meters: 750, seconds: 700), "n3": Walk(meters: 1100, seconds: 800)]
        let listing = Listing(found: found, walks: walks, now: at(20, 50))
        #expect(listing.lead?.id == "n1")
        #expect(listing.rows[0].tooLate)
        #expect(listing.ehditko == .tooLate(arrives: at(21, 1), closes: at(21)))
        #expect(listing.nextOpen?.id == "n3")
        #expect(listing.all.map(\.id) == ["n1", "n2", "n3"])
    }

    @Test func tooLateForEveryOpenOneTheFartherOpenOneIsOffered() {
        let found = [Found(pharmacy: pharmacy("n1", open: (at(8), at(21))), meters: 500)]
        let far = Found(pharmacy: pharmacy("n9", open: (at(7), at(26))), meters: 2400)
        let walks = ["n1": Walk(meters: 700, seconds: 640)]
        let listing = Listing(found: found, farOpen: far, walks: walks, now: at(20, 50))
        #expect(listing.lead?.id == "n1")
        #expect(!listing.leadIsFar)
        #expect(listing.nextOpen?.id == "n9")
        // The far one has no walk: its distance is a straight line, labelled as such.
        #expect(listing.nextOpen?.walk == nil)
        #expect(listing.all.map(\.id) == ["n1", "n9"])
    }

    @Test func theTextsSayHowTheDistanceWasMeasured() {
        let row = Row(pharmacy: pharmacy("n1", open: nil), meters: 1080, status: .missing, walk: Walk(meters: 1240, seconds: 1000))
        let fi = Texts(.fi), en = Texts(.en)
        let nbsp = Format.nbsp
        #expect(fi.travel(row) == Travel(primary: "17\(nbsp)min", secondary: "1,2\(nbsp)km kävellen", distance: "1,2\(nbsp)km", line: "17\(nbsp)min kävellen", spoken: "17\(nbsp)minuuttia kävellen, 1,2\(nbsp)km"))
        #expect(en.travel(row).secondary == "1.2\(nbsp)km on foot")
        #expect(en.travel(row).spoken == "17\(nbsp)minutes on foot, 1.2\(nbsp)km")

        var straight = row
        straight.walk = nil
        #expect(fi.travel(straight) == Travel(primary: "1,1\(nbsp)km", secondary: "linnuntietä", distance: nil, line: "1,1\(nbsp)km linnuntietä", spoken: "1,1\(nbsp)km linnuntietä"))

        #expect(fi.format.minutes(1, spoken: true) == "1\(nbsp)minuutti")
        #expect(en.format.minutes(1, spoken: true) == "1\(nbsp)minute")
        #expect(fi.slack(16) == "16\(nbsp)min pelivaraa")
        #expect(fi.tooLateDetail(closes: "klo\(nbsp)21", arrive: "21.01") == "Sulkeutuu klo\(nbsp)21, olisit perillä 21.01.")
        #expect(fi.timelineSpoken(arrive: "20.44", closes: "21.00", slackMin: 16) == "Perillä 20.44. Sulkeutuu 21.00. 16\(nbsp)minuuttia pelivaraa.")
    }
}

/// The search with walking times from a source the test controls.
@MainActor
struct WalkingSearchTests {
    /// Answers as it is told, after as long as it is told, and remembers what it was asked.
    final class Source: WalkingSource, @unchecked Sendable {
        private let lock = NSLock()
        private let answers: [Walking.Answer]
        private let delay: Double
        private var asked: (from: LatLon, to: [LatLon])?
        private var count = 0
        private var cancelled = false

        init(_ answers: [Walking.Answer], after delay: Double = 0) {
            self.answers = answers
            self.delay = delay
        }

        var request: (from: LatLon, to: [LatLon])? { lock.withLock { asked } }
        var calls: Int { lock.withLock { count } }
        var wasCancelled: Bool { lock.withLock { cancelled } }

        func walks(from position: LatLon, to destinations: [LatLon]) async -> [Walking.Answer] {
            lock.withLock {
                asked = (position, destinations)
                count += 1
            }
            try? await Task.sleep(for: .seconds(delay))
            if Task.isCancelled { lock.withLock { cancelled = true } }
            return answers
        }
    }

    let stores = TileStoreTests()
    // Monday 23 November 2026 at noon in Helsinki: the tile's pharmacies are open 8.00 to 21.00.
    var noon: Int { stores.midnight + 12 * 3600 }

    /// Three pharmacies, nearest first by straight line: n1, n2, n3.
    func store() -> TileStore {
        let home = Tiles.tile(of: stores.position)
        let host = TileStoreTests.Host([
            Tiles.indexPath: stores.index(grid: ["ccc", "cdc", "ccc"], x0: home.x - 1, y0: home.y - 1),
            Tiles.path(home): stores.tile(home, rows: [
                #"["n1",60.1692,24.9320,"Ensimmäinen","Kampinkuja 2",0,0,0]"#,
                #"["n2",60.1700,24.9400,"Toinen","Mannerheimintie 5",0,0,0]"#,
                #"["n3",60.1730,24.9450,"Kolmas","Fredrikinkatu 1",0,0,0]"#,
            ]),
        ])
        return TileStore(origin: stores.origin, fetch: host.fetch)
    }

    func model(_ source: Source, wait: Double = Walking.waitSeconds) -> SearchModel {
        let noon = noon
        return SearchModel(store: store(), walking: source, walkingWait: wait, clock: { noon })
    }

    @Test func walkingTimesThatComeInTimeOrderTheListOnce() async throws {
        // Across a railway: the nearest by straight line is the farthest on foot, and the third has no way at all.
        let source = Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute])
        let model = model(source)
        try await model.find(from: stores.position)

        #expect(model.found.map(\.pharmacy.id) == ["n2", "n1", "n3"])
        let listing = model.listing(at: noon)
        #expect(listing.onFoot)
        #expect(listing.rows.map { $0.walk?.minutes } == [11, 19, nil])
        #expect(listing.lead?.id == "n2")

        // What Apple was asked: the position to about a metre, and the three pharmacies nearest first by straight line.
        let request = try #require(source.request)
        #expect(request.from == LatLon(lat: 60.16892, lon: 24.93168))
        #expect(request.to == [LatLon(lat: 60.1692, lon: 24.9320), LatLon(lat: 60.1700, lon: 24.9400), LatLon(lat: 60.1730, lon: 24.9450)])
    }

    @Test func walkingTimesThatComeLateLeaveTheStraightLineAndAreDropped() async throws {
        // The answers would come after a minute, the list waits a fifth of a second.
        let source = Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute], after: 60)
        let model = model(source, wait: 0.2)
        let started = ContinuousClock.now
        try await model.find(from: stores.position)

        // Not waited for: far less than the minute. (Not a measure of the wait itself: a busy CI runner takes seconds over the tiles alone.)
        #expect(started.duration(to: .now) < .seconds(30))
        #expect(model.found.map(\.pharmacy.id) == ["n1", "n2", "n3"])
        #expect(model.walks == nil)
        #expect(!model.listing(at: noon).onFoot)
        // The question was called off: nothing that comes later can reorder the list.
        #expect(source.wasCancelled)
    }

    /// As Apple's directions are: called off on their way, they never answer.
    struct NeverAnswers: WalkingSource {
        func walks(from position: LatLon, to destinations: [LatLon]) async -> [Walking.Answer] {
            await Stubborn.never()
            return []
        }
    }

    @Test func walkingTimesThatNeverComeAndCanNotBeCalledOffLeaveTheStraightLineOnTime() async throws {
        let noon = noon
        let model = SearchModel(store: store(), walking: NeverAnswers(), walkingWait: 0.2, clock: { noon })
        let started = ContinuousClock.now
        try await model.find(from: stores.position)

        // The search ends: before, it waited for the source to end, which this one never does.
        #expect(started.duration(to: .now) < .seconds(30))
        #expect(model.phase == .results)
        #expect(model.found.map(\.pharmacy.id) == ["n1", "n2", "n3"])
        #expect(model.walks == nil)
        #expect(!model.listing(at: noon).onFoot)
    }

    @Test func aSecondSearchFromAboutTheSamePlaceAsksAppleForNothing() async throws {
        let source = Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute])
        let model = model(source)
        try await model.find(from: stores.position)
        // Ten metres away, as a fix taken again where one stands.
        try await model.find(from: LatLon(lat: stores.position.lat + 0.00009, lon: stores.position.lon))
        #expect(source.calls == 1)
        #expect(model.found.map(\.pharmacy.id) == ["n2", "n1", "n3"])
        #expect(model.walks != nil)

        // A hundred metres away: asked again.
        try await model.find(from: LatLon(lat: stores.position.lat + 0.0009, lon: stores.position.lon))
        #expect(source.calls == 2)
    }

    @Test func oneAnswerThatCanNotBeReadLeavesTheStraightLine() async throws {
        let model = model(Source([.walk(Walk(meters: 1400, seconds: 1100)), .unknown, .noRoute]))
        try await model.find(from: stores.position)
        #expect(model.found.map(\.pharmacy.id) == ["n1", "n2", "n3"])
        #expect(model.walks == nil)
    }

    @Test func noWalkingRouteToAnyOfThemLeavesTheStraightLine() async throws {
        let model = model(Source([.noRoute, .noRoute, .noRoute]))
        try await model.find(from: stores.position)
        #expect(model.found.map(\.pharmacy.id) == ["n1", "n2", "n3"])
        #expect(model.walks == nil)
    }
}
