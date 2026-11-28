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
