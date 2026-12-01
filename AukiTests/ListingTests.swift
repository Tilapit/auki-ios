import Testing
@testable import Auki

/// What the results lead with at a given moment.
struct ListingTests {
    // Monday 23 November 2026, 00:00 in Helsinki.
    let midnight = 1_795_384_800
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Int { midnight + day * 86_400 + hour * 3600 + minute * 60 }

    func pharmacy(_ id: String, name: String? = "Apteekki", street: String? = nil, open: [(Int, Int)]?, generated: Int? = nil) -> TilePharmacy {
        TilePharmacy(
            id: id, lat: 60.17, lon: 24.94, name: name, street: street, country: "FI", zone: "Europe/Helsinki",
            generated: generated ?? midnight + 3600, windowFrom: midnight, windowUntil: midnight + 8 * 86_400,
            hours: open.map { .parsed(open: $0.map { Interval(from: $0.0, to: $0.1) }, unknown: [], raw: nil) } ?? .missing
        )
    }

    @Test func theNearestOpenOneLeadsEvenWhenACloserOneIsClosed() {
        let found = [
            Found(pharmacy: pharmacy("n1", name: "Lähin", open: [(at(1, 8), at(1, 18))]), meters: 100),
            Found(pharmacy: pharmacy("n2", name: "Auki", open: [(at(0, 8), at(0, 24))]), meters: 300),
            Found(pharmacy: pharmacy("n3", name: "Toinen auki", open: [(at(0, 8), at(0, 22))]), meters: 500),
        ]
        let listing = Listing(found: found, now: at(0, 20, 41))
        #expect(listing.lead?.id == "n2")
        #expect(!listing.leadIsFar)
        #expect(listing.openCount == 2)
        #expect(listing.firstToOpen == nil)
        #expect(listing.others.map(\.id) == ["n1", "n3"])
        #expect(listing.rows.map(\.glyph) == [.closed, .open, .open])
    }

    @Test func nothingOpenNearbyTheOneThatOpensFirstIsNamed() {
        let found = [
            Found(pharmacy: pharmacy("n1", open: [(at(1, 9), at(1, 18))]), meters: 100),
            Found(pharmacy: pharmacy("n2", open: [(at(1, 7, 30), at(1, 18))]), meters: 300),
            Found(pharmacy: pharmacy("n3", open: nil), meters: 400),
        ]
        let listing = Listing(found: found, now: at(0, 23))
        #expect(listing.lead == nil)
        #expect(listing.openCount == 0)
        #expect(listing.firstToOpen?.id == "n2")
        // The card shows it: the list doesn't repeat it, as on the web.
        #expect(listing.others.map(\.id) == ["n1", "n3"])
    }

    @Test func theFartherOpenOneLeadsOnlyWhileItIsOpen() {
        let near = [Found(pharmacy: pharmacy("n1", open: [(at(1, 8), at(1, 18))]), meters: 100)]
        let far = Found(pharmacy: pharmacy("n9", name: "Yöapteekki", open: [(at(0, 20), at(1, 2))]), meters: 2300)

        let atNight = Listing(found: near, farOpen: far, now: at(0, 23))
        #expect(atNight.lead?.id == "n9")
        #expect(atNight.leadIsFar)
        #expect(atNight.openCount == 0)
        #expect(atNight.firstToOpen?.id == "n1")
        #expect(atNight.others.isEmpty, "The far one and the first to open are both in the card")
        #expect(atNight.all.map(\.id) == ["n1", "n9"])

        // The clock moves on with the results on screen: once the far one has closed, it no longer leads.
        let later = Listing(found: near, farOpen: far, now: at(1, 2))
        #expect(later.lead == nil)
        #expect(!later.leadIsFar)
    }

    @Test func aStatusTurnsWithTheClockWithoutANewSearch() {
        let found = [Found(pharmacy: pharmacy("n1", open: [(at(0, 8), at(0, 21))]), meters: 100)]
        #expect(Listing(found: found, now: at(0, 20, 29)).rows[0].status == .open(closes: at(0, 21)))
        #expect(Listing(found: found, now: at(0, 20, 31)).rows[0].status == .soon(closes: at(0, 21)))
        #expect(Listing(found: found, now: at(0, 21)).rows[0].status == .closed(opens: nil))
    }

    @Test func dataThatIsTooOldLeadsWithNothing() {
        let found = [
            Found(pharmacy: pharmacy("n1", open: [(midnight, midnight + 8 * 86_400)]), meters: 100),
            Found(pharmacy: pharmacy("n2", open: nil), meters: 200),
        ]
        // Eight days after the fetch.
        let listing = Listing(found: found, now: midnight + 3600 + 8 * 86_400)
        #expect(listing.isStale)
        #expect(listing.lead == nil)
        #expect(listing.openCount == 0)
        #expect(listing.rows.allSatisfy { $0.status == .stale })
        #expect(listing.fetched == midnight + 3600)
    }

    @Test func theStreetIsShownWhereTheNameDoesNotTellPharmaciesApart() {
        let found = [
            Found(pharmacy: pharmacy("n1", name: "Benu", street: "Katu 1", open: nil), meters: 100),
            Found(pharmacy: pharmacy("n2", name: "BENU", street: "Katu 2", open: nil), meters: 200),
            Found(pharmacy: pharmacy("n3", name: "Keskustan apteekki", street: "Katu 3", open: nil), meters: 300),
            Found(pharmacy: pharmacy("n4", name: nil, street: "Katu 4", open: nil), meters: 400),
        ]
        let listing = Listing(found: found, now: at(0, 12))
        #expect(listing.rows.map(\.showsStreet) == [true, true, false, true])
        #expect(listing.rows.map(\.glyph) == [.unknown, .unknown, .unknown, .unknown])
    }

    @Test func aPickedPharmacyTakesTheCardOnlyWhenItIsAnotherThanTheOneThatLeads() {
        // At noon on Monday n1 is closed, n2 and n3 are open: n2 leads.
        let found = [
            Found(pharmacy: pharmacy("n1", open: [(at(0, 14), at(0, 20))]), meters: 100),
            Found(pharmacy: pharmacy("n2", open: [(at(0, 8), at(0, 20))]), meters: 200),
            Found(pharmacy: pharmacy("n3", open: [(at(0, 8), at(0, 20))]), meters: 300),
        ]
        let listing = Listing(found: found, now: at(0, 12))
        #expect(listing.headed?.id == "n2")
        // Nothing picked, or the card's own pharmacy picked: the card stays as it is.
        #expect(listing.picked(nil) == nil)
        #expect(listing.picked("n2") == nil)
        // Another one, open or closed: the card is its, until the pick is let go.
        #expect(listing.picked("n3")?.id == "n3")
        #expect(listing.picked("n1")?.id == "n1")
        // A pick that the results no longer hold is no pick.
        #expect(listing.picked("gone") == nil)

        // With nothing open the card leads with the one that opens first, and a pick of another takes it.
        let night = Listing(found: found, now: at(0, 22))
        #expect(night.lead == nil)
        #expect(night.headed?.id == night.firstToOpen?.id)
        #expect(night.picked(night.firstToOpen?.id) == nil)
        let other = found.map(\.pharmacy.id).first { $0 != night.firstToOpen?.id }
        #expect(night.picked(other)?.id == other)
    }

    @Test func theWayBackSaysWhereItLeadsAndTheMapSaysWhoseRouteItDraws() {
        #expect(Texts(.fi).backToNearestOpen == "Palaa lähimpään auki olevaan")
        #expect(Texts(.en).backToFirstToOpen == "Back to the one that opens first")
        #expect(Texts(.fi).picked == "Valitsemasi apteekki")
        #expect(Texts(.fi).routeOnMap("Kampin apteekki") == "Kävelyreitti: Kampin apteekki")
        #expect(Texts(.en).routeOnMap("Kampin apteekki") == "Walking route: Kampin apteekki")
    }

    @Test func theNextOpenOneIsNamedUnderTheCardAndInEveryPharmacysDetails() {
        let found = [
            Found(pharmacy: pharmacy("n1", name: "Lähin", open: [(at(0, 8), at(0, 22))]), meters: 100),
            Found(pharmacy: pharmacy("n2", name: "Kiinni", open: [(at(1, 8), at(1, 18))]), meters: 200),
            Found(pharmacy: pharmacy("n3", name: "Toinen", open: [(at(0, 8), at(0, 21))]), meters: 300),
        ]
        let listing = Listing(found: found, now: at(0, 12))
        #expect(listing.nextOpen?.id == "n3")
        #expect(listing.nextOpen(after: listing.rows[0])?.id == "n3")
        #expect(listing.nextOpen(after: listing.rows[1])?.id == "n1")
        #expect(listing.nextOpen(after: listing.rows[2])?.id == "n1")
        // The row's second line, as the web's: the name, how far, and the status in the middle of a sentence.
        let fi = Texts(.fi)
        #expect(fi.nextDetails(listing.rows[2], now: at(0, 12), deviceZone: "Europe/Helsinki") == "Toinen, 300\u{00A0}m, auki klo\u{00A0}21 asti")
        #expect(Texts(.en).nextDetails(listing.rows[2], now: at(0, 12), deviceZone: "Europe/Helsinki") == "Toinen, 300\u{00A0}m, open until 21:00")
        // On another clock than the pharmacy's, its times are said to be its own.
        #expect(fi.nextDetails(listing.rows[2], now: at(0, 12), deviceZone: "UTC") == "Toinen, 300\u{00A0}m, auki klo\u{00A0}21 asti paikallista aikaa")
        // One alone has no next.
        #expect(Listing(found: [found[0]], now: at(0, 12)).nextOpen == nil)
    }

    @Test func anAddressSaysItsTownOnlyWhenThatIsNotThePlaceTheResultsAreNamedBy() {
        func found(_ towns: [String?]) -> [Found] {
            towns.enumerated().map { index, town in
                var pharmacy = pharmacy("p\(index)", street: "Katu \(index)", open: [(at(0, 8), at(0, 22))])
                pharmacy.city = town
                return Found(pharmacy: pharmacy, meters: Double(100 * (index + 1)))
            }
        }
        let listing = Listing(found: found(["Helsinki", "Helsinki", "Helsinki", "Espoo", nil]), now: at(0, 12))
        #expect(listing.address(of: listing.rows[0], searched: nil, in: .fi) == "Katu 0")
        #expect(listing.address(of: listing.rows[3], searched: nil, in: .fi) == "Katu 3, Espoo")
        #expect(listing.address(of: listing.rows[4], searched: nil, in: .fi) == "Katu 4")
        // A searched place names the results: a town of another name is said.
        #expect(listing.address(of: listing.rows[0], searched: "Kamppi", in: .fi) == "Katu 0, Helsinki")
        #expect(listing.address(of: listing.rows[0], searched: "Helsinki", in: .fi) == "Katu 0")
    }

    @Test func theDutyLookupsPlaceIsDecidedByTheDoorsNearby() {
        let openNow = [(at(0, 8), at(0, 22))], closed = [(at(1, 8), at(1, 18))]
        func listing(_ hours: [[(Int, Int)]?], far: Bool = false) -> Listing {
            let found = hours.enumerated().map { Found(pharmacy: pharmacy("n\($0.offset)", open: $0.element), meters: Double(100 * ($0.offset + 1))) }
            return Listing(found: found, farOpen: far ? Found(pharmacy: pharmacy("far", open: openNow), meters: 9000) : nil, now: at(0, 12))
        }
        // In the daytime a closed door or two on the way mean nothing.
        #expect(listing([openNow, closed]).dutyPlace == nil)
        #expect(listing([closed, closed, openNow]).dutyPlace == nil)
        // From three closed nearer ones on, a row under our own answer.
        #expect(listing([closed, closed, closed, openNow]).dutyPlace == .row)
        #expect(listing([closed, closed, closed, openNow]).closerClosed == 3)
        // Nothing nearby is open: the lookup leads, also over a farther open one.
        #expect(listing([closed, closed]).dutyPlace == .lead)
        #expect(listing([closed, closed], far: true).dutyPlace == .lead)
        // Nearer ones whose hours aren't known: the one that leads is only the nearest known to be open.
        #expect(listing([nil, closed, openNow]).closerUnknown == 1)
        #expect(listing([openNow, nil]).closerUnknown == 0)
    }

    @Test func aTownHasItsNameInTheAppsLanguageAsOnTheWeb() {
        #expect(TownNames.name("Berlin", in: .fi) == "Berliini")
        #expect(TownNames.name("Berlin", in: .en) == "Berlin")
        #expect(TownNames.name("Rīga", in: .fi) == "Riika")
        #expect(TownNames.name("RIGA", in: .en) == "Riga")
        #expect(TownNames.name("København K", in: .fi) == "Kööpenhamina")
        #expect(TownNames.name("København SV", in: .en) == "Copenhagen")
        #expect(TownNames.name("'s-Gravenhage", in: .en) == "The Hague")
        #expect(TownNames.name("Λευκωσία", in: .fi) == "Nikosia")
        #expect(TownNames.name("София", in: .en) == "Sofia")
        // Everything else keeps its spelling.
        #expect(TownNames.name("Helsinki", in: .en) == "Helsinki")
        #expect(TownNames.name("Praha", in: .fi) == "Praha")
        #expect(TownNames.name("", in: .fi) == "")

        var pharmacy = pharmacy("p", street: "Rathausstraße 5", open: [(at(0, 8), at(0, 22))])
        pharmacy.city = "Berlin"
        let listing = Listing(found: [Found(pharmacy: pharmacy, meters: 100)], now: at(0, 12))
        #expect(listing.place(searched: nil, in: .fi) == "Berliini")
        #expect(listing.address(of: listing.rows[0], searched: nil, in: .fi) == "Rathausstraße 5")
        #expect(listing.address(of: listing.rows[0], searched: "Mitte", in: .fi) == "Rathausstraße 5, Berliini")
    }
}
