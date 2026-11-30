import Foundation
import Testing
@testable import Auki

/// The place search, with a finder the test answers: no test reaches Apple's search.
@MainActor
struct PlaceSearchTests {
    /// Answers as it is told, and remembers the names it was asked for.
    final class Finder: PlaceFinding, @unchecked Sendable {
        private let lock = NSLock()
        private let answer: PlaceFinder.Answer
        private var names: [String] = []

        init(_ answer: PlaceFinder.Answer) {
            self.answer = answer
        }

        var asked: [String] { lock.withLock { names } }

        func place(named query: String) async -> PlaceFinder.Answer {
            lock.withLock { names.append(query) }
            return answer
        }
    }

    let walking = WalkingSearchTests()
    // Kampintori, in the square of the test's tile.
    let kamppi = Place(name: "Kamppi, Helsinki", position: LatLon(lat: 60.1689234, lon: 24.9316789))

    func model(_ finder: Finder, walks: WalkingSearchTests.Source = WalkingSearchTests.Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute])) -> SearchModel {
        let noon = walking.noon
        return SearchModel(store: walking.store(), walking: walks, places: finder, clock: { noon })
    }

    @Test func aPlaceThatIsFoundLeadsToTheSameResultsAsAPosition() async throws {
        let finder = Finder(.found(kamppi))
        let walks = WalkingSearchTests.Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute])
        let model = model(finder, walks: walks)
        model.openPlaceSearch()
        #expect(model.phase == .place(nil))

        await model.searchPlace("  Kamppi ")
        // The name as typed, without the spaces around it, and nothing else.
        #expect(finder.asked == ["Kamppi"])
        #expect(model.phase == .results)
        #expect(model.place == kamppi)
        #expect(model.searchedByName)
        #expect(!model.positionIsApproximate)
        #expect(model.lookup == .idle)
        // Walking times from the place, as from a position: the list in walking order.
        #expect(model.found.map(\.pharmacy.id) == ["n2", "n1", "n3"])
        #expect(walks.request?.from == LatLon(lat: 60.16892, lon: 24.93168))
    }

    @Test func aNameThatIsNotFoundStaysAndTheViewSaysWhichNameItLookedFor() async {
        let model = model(Finder(.notFound))
        model.openPlaceSearch()
        await model.searchPlace("Qwxzvyy")
        #expect(model.phase == .place(nil))
        #expect(model.lookup == .notFound("Qwxzvyy"))
        #expect(Texts(.fi).lookupNote(model.lookup)?.title == "Paikkaa ”Qwxzvyy” ei löytynyt")
        #expect(Texts(.en).lookupNote(model.lookup)?.title == "No place found for “Qwxzvyy”")
        #expect(model.place == nil)
    }

    @Test func noConnectionAndAFailedSearchEachSaySo() async {
        let offline = model(Finder(.offline))
        offline.openPlaceSearch()
        await offline.searchPlace("Kamppi")
        #expect(offline.lookup == .offline("Kamppi"))
        #expect(Texts(.fi).lookupNote(offline.lookup)?.title == "Ei verkkoyhteyttä")

        let failed = model(Finder(.failed))
        failed.openPlaceSearch()
        await failed.searchPlace("Kamppi")
        #expect(failed.lookup == .failed("Kamppi"))
        #expect(Texts(.fi).lookupNote(failed.lookup)?.title == "Paikan haku ei onnistunut juuri nyt")
    }

    /// Never answers the first times it is asked, and can't be called off; then answers as it is told.
    final class SlowFinder: PlaceFinding, @unchecked Sendable {
        private let lock = NSLock()
        private var silent: Int
        private let answer: PlaceFinder.Answer
        private var names: [String] = []

        init(silentFor times: Int, then answer: PlaceFinder.Answer) {
            silent = times
            self.answer = answer
        }

        var asked: [String] { lock.withLock { names } }

        func place(named query: String) async -> PlaceFinder.Answer {
            let hangs = lock.withLock {
                names.append(query)
                silent -= 1
                return silent >= 0
            }
            if hangs { await Stubborn.never() }
            return answer
        }
    }

    @Test func aSearchThatDoesNotAnswerIsGivenUpOnTimeAndSaysSo() async {
        let noon = walking.noon
        let finder = SlowFinder(silentFor: 1, then: .found(kamppi))
        let model = SearchModel(store: walking.store(), walking: WalkingSearchTests.Source([.noRoute, .noRoute, .noRoute]), places: finder, placeLimit: 0.2, clock: { noon })
        model.openPlaceSearch()
        let started = ContinuousClock.now
        await model.searchPlace("Stockholm")

        // "Haetaan paikkaa…" doesn't stand there for good.
        #expect(started.duration(to: .now) < .seconds(30))
        #expect(model.phase == .place(nil))
        #expect(model.lookup == .timedOut("Stockholm"))
        #expect(Texts(.fi).lookupNote(model.lookup)?.title == "Haku ei vastannut ajoissa")
        #expect(Texts(.fi).lookupNote(model.lookup)?.body == "Yhteys voi olla hidas. Yritä uudelleen.")
        #expect(Texts(.en).lookupNote(model.lookup)?.title == "The search didn't answer in time")
        #expect(model.place == nil)

        // "Yritä uudelleen": the same name again, and this time Apple answers. The retry gets the
        // time it has in the app: a fifth of a second is too little for a slow machine's results (CI, 30 Nov 2026).
        model.placeLimit = Config.placeSearchSeconds
        await model.searchPlace("Stockholm")
        #expect(finder.asked == ["Stockholm", "Stockholm"])
        #expect(model.phase == .results)
        #expect(model.place == kamppi)
        #expect(model.lookup == .idle)
    }

    @Test func theTimeCoversThePharmaciesAroundThePlaceAndWhatComesLateIsDropped() async throws {
        // The place is found at once; the data host answers after half a second, and the search is given a fifth.
        let noon = walking.noon
        let home = Tiles.tile(of: walking.stores.position)
        let host = TileStoreTests.Host([
            Tiles.indexPath: walking.stores.index(grid: ["ccc", "cdc", "ccc"], x0: home.x - 1, y0: home.y - 1),
            Tiles.path(home): walking.stores.tile(home, rows: [#"["n1",60.1692,24.9320,"Ensimmäinen","Kampinkuja 2",0,0,0]"#]),
        ])
        let slow: TileStore.Fetch = { url in
            await Stubborn.after(0.5)
            return try await host.fetch(url)
        }
        let model = SearchModel(
            store: TileStore(origin: walking.stores.origin, fetch: slow), walking: WalkingSearchTests.Source([.noRoute]),
            places: Finder(.found(kamppi)), placeLimit: 0.2, clock: { noon }
        )
        model.openPlaceSearch()
        await model.searchPlace("Kamppi")
        #expect(model.lookup == .timedOut("Kamppi"))
        #expect(model.phase == .place(nil))

        // The data host's answer comes now, to a search that was given up: nothing of it goes on screen.
        try await Task.sleep(for: .seconds(1.5))
        #expect(model.phase == .place(nil))
        #expect(model.lookup == .timedOut("Kamppi"))
        #expect(model.found.isEmpty)
        #expect(model.place == nil)
        #expect(!model.searchedByName)
    }

    @Test func aTownOfTheNameComesBeforeAnotherPlaceOfTheName() {
        // "Lissabon", as Apple answered it on 30 Nov 2026: a place in Simo first, the capital second.
        #expect(PlaceFinder.choice(among: [(name: "Lissabon", town: "Simo"), (name: "Lissabon", town: "Lissabon")]) == 1)
        // A district, a street, a station: the first of what Apple gives, as before.
        #expect(PlaceFinder.choice(among: [(name: "Kamppi", town: "Helsinki")]) == 0)
        #expect(PlaceFinder.choice(among: [(name: "Rautatieasema", town: "Helsinki"), (name: "Rautatieasema", town: "Tampere")]) == 0)
        #expect(PlaceFinder.choice(among: [(name: "Riika", town: "RIIKA"), (name: "Riika", town: "Riika")]) == 0)
        #expect(PlaceFinder.choice(among: [(name: nil, town: nil)]) == 0)
        #expect(PlaceFinder.choice(among: []) == nil)
    }

    @Test func nothingIsAskedForAnEmptyName() async {
        let finder = Finder(.found(kamppi))
        let model = model(finder)
        model.openPlaceSearch()
        await model.searchPlace("   ")
        #expect(finder.asked.isEmpty)
        #expect(model.lookup == .idle)
    }

    @Test func backLeadsToWhereTheSearchWasOpenedFrom() async {
        let model = model(Finder(.found(kamppi)))
        model.openPlaceSearch()
        model.closePlaceSearch()
        #expect(model.phase == .first)

        model.openPlaceSearch()
        await model.searchPlace("Kamppi")
        #expect(model.phase == .results)
        model.openPlaceSearch()
        model.closePlaceSearch()
        #expect(model.phase == .results)
        #expect(model.place == kamppi)
    }

    @Test func refreshLooksAroundTheSamePlaceAgainAndAsksAppleForNothingNew() async {
        let finder = Finder(.found(kamppi))
        let walks = WalkingSearchTests.Source([.walk(Walk(meters: 1400, seconds: 1100)), .walk(Walk(meters: 900, seconds: 650)), .noRoute])
        let model = model(finder, walks: walks)
        model.openPlaceSearch()
        await model.searchPlace("Kamppi")
        await model.refresh()
        #expect(model.phase == .results)
        #expect(model.place == kamppi)
        // The name is not looked up again, and the walks of a moment ago are used again.
        #expect(finder.asked == ["Kamppi"])
        #expect(walks.calls == 1)
        #expect(model.found.map(\.pharmacy.id) == ["n2", "n1", "n3"])
    }

    @Test func theResultsSayWhichPlaceTheyAreFrom() {
        // The time is on the device's clock, which differs between this Mac and CI: the line around it is what is tested.
        let instant = 1_795_384_800 + 20 * 3600 + 26 * 60
        let fi = Texts(.fi), en = Texts(.en)
        #expect(fi.placeUpdated("Riika", instant) == "Riika. Päivitetty \(fi.format.time(of: instant)).")
        #expect(en.placeUpdated("Riga", instant) == "Riga. Updated at \(en.format.time(of: instant)).")
        #expect(fi.updated(instant).hasPrefix("Päivitetty klo\(Format.nbsp)"))
    }
}
