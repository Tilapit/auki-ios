import CoreGraphics
import Testing
@testable import Auki

/// Where the sheet rests: under a whole section, in at most 60 % of the screen, with the way to the list in view.
struct SheetFoldTests {
    private let grabber = SheetFold.grabber
    /// Kamppi on an iPhone 17: the card's buttons end at 284 points, its one row at 356, "Muut lähellä" at 421.
    let home: [SheetFold.Section: CGFloat] = [.head: 140, .card: 284, .rows: 356, .lead: 356, .others: 421]
    /// Berlin: the rows are two, and the prescription's section comes before the list.
    let abroad: [SheetFold.Section: CGFloat] = [.head: 155, .card: 254, .rows: 408, .lead: 964, .others: 1029]

    @Test func theSheetRestsUnderTheWayToTheListWhichLiesUnderTheCardsButtons() {
        // The card's row would bring the sheet to half the screen, which is a place of its own: it waits under the way to the list.
        let places = SheetFold.heights(ends: home, screen: 874)
        #expect(places.card == grabber + 284 + 65 + 8)
        #expect(places.lifted == 284)
        // The lowest place shows the head alone.
        #expect(places.peek == grabber + 140 + 8)
        // On a screen with room for the row under half of it, the row is in view and the way to the list in its own place.
        let tall = SheetFold.heights(ends: home, screen: 1024)
        #expect(tall.card == grabber + 421 + 8)
        #expect(tall.lifted == nil)
    }

    @Test func overAHomeIndicatorTheSystemCountsTheHeightFromAboveIt() {
        // The sheet's content goes on down through the 34 points: the row ends 12 points above the sheet's edge.
        let places = SheetFold.heights(ends: home, screen: 874, inset: 34)
        #expect(places.card == grabber + 284 + 65 + 12 - 34)
        #expect(places.peek == grabber + 140 + 12 - 34)
    }

    @Test func abroadTheWayToTheListLiesUnderTheLastWholeSectionThatFits() {
        // The prescription's section and the card's rows are a pull up away, as on the web in Safari.
        let places = SheetFold.heights(ends: abroad, screen: 874, inset: 34)
        #expect(places.card == grabber + 254 + 65 + 12 - 34)
        #expect(places.lifted == 254)
        // What it lies over: the rows and the prescription's section, not the card's buttons.
        #expect(!places.covers(.card))
        #expect(places.covers(.rows) && places.covers(.lead))
        // A smaller screen, where that stands at about half: in 60 % of it, and still with the way to the list.
        let small = SheetFold.heights(ends: abroad, screen: 667)
        #expect(small.card == grabber + 254 + 65 + 8)
        #expect(small.lifted == 254)
        // A wide one has room for the rows.
        #expect(SheetFold.heights(ends: abroad, screen: 1194).lifted == 408)
        // On a taller one everything fits again, and it lies in its own place.
        let tall = SheetFold.heights(ends: abroad, screen: 2200)
        #expect(tall.card == grabber + 1029 + 8)
        #expect(tall.lifted == nil)
        #expect(!tall.covers(.lead), "Nothing is covered")
    }

    @Test func aSecondPharmacyInTheCardStaysWholeWhereItFits() {
        // Too late for the first: "Seuraava auki" with its own buttons, then the prescription's section.
        let late: [SheetFold.Section: CGFloat] = [.head: 120, .card: 220, .second: 400, .keep: 400, .lead: 900, .others: 965]
        let places = SheetFold.heights(ends: late, screen: 874, inset: 34)
        #expect(places.lifted == 400)
        #expect(places.card == grabber + 400 + 65 + 12 - 34)
        // The way to the list is never over what must be seen first: without room for both, it waits.
        let long: [SheetFold.Section: CGFloat] = [.head: 120, .card: 220, .second: 470, .keep: 470, .lead: 900, .others: 965]
        #expect(SheetFold.heights(ends: long, screen: 874, inset: 34).lifted == nil)
        #expect(SheetFold.heights(ends: long, screen: 874, inset: 34).card == grabber + 470 + 12 - 34)
    }

    @Test func aCardTallerThanItsShareStopsAtTheShare() {
        // The largest text sizes: the card alone is taller than 60 % of the screen.
        let tall: [SheetFold.Section: CGFloat] = [.head: 300, .card: 900, .lead: 900, .others: 990]
        let places = SheetFold.heights(ends: tall, screen: 852)
        #expect(places.card == 511)
        #expect(places.lifted == nil)
        #expect(places.peek == grabber + 300 + 8)
        // One that fits only without the way to the list stands whole by itself.
        let nearly: [SheetFold.Section: CGFloat] = [.head: 200, .card: 450, .lead: 450, .others: 540]
        #expect(SheetFold.heights(ends: nearly, screen: 852).card == grabber + 450 + 8)
        // And the lowest place is always clearly lower than the card's.
        let short: [SheetFold.Section: CGFloat] = [.head: 140, .card: 150, .lead: 150, .others: 198]
        #expect(SheetFold.heights(ends: short, screen: 852).peek == grabber + 198 + 8 - 60)
    }

    @Test func withNoOthersTheSheetRestsUnderTheCard() {
        let alone: [SheetFold.Section: CGFloat] = [.head: 120, .card: 240, .lead: 240]
        let places = SheetFold.heights(ends: alone, screen: 874, inset: 34)
        #expect(places.card == grabber + 240 + 12 - 34)
        #expect(places.lifted == nil)
    }

    @Test func beforeAnythingIsMeasuredTheSheetHasAPlaceToStart() {
        let places = SheetFold.heights(ends: [:], screen: 852)
        #expect(places.card == 300)
        #expect(places.peek < places.card)
    }

    @Test func aPharmacysDetailsRestUnderTheContactsWhereTheyFitAndElseUnderTheButtons() {
        // Kampin apteekki on an iPhone 17: the buttons end at 244 points, the hours and the contacts at 440.
        #expect(SheetFold.details(ends: [.actions: 244, .facts: 440], screen: 874, inset: 34) == grabber + 440 + 16 - 34)
        // A longer week, a doctor's email line: the contacts don't fit in 60 %, the buttons do.
        #expect(SheetFold.details(ends: [.actions: 244, .facts: 560], screen: 874, inset: 34) == grabber + 244 + 16 - 34)
        // Nothing listed but the name.
        #expect(SheetFold.details(ends: [.actions: 244], screen: 874) == grabber + 244 + 16)
        // The largest text sizes: at 60 %.
        #expect(SheetFold.details(ends: [.actions: 800, .facts: 1400], screen: 874, inset: 34) == CGFloat(524 - 34))
    }

    @Test func itAlsoStopsAtHalfTheScreenWhereThatIsClearlyAboveTheCard() {
        // A short card, over a home indicator, and half the screen about 463 of 874 points.
        let plain: [SheetFold.Section: CGFloat] = [.head: 110, .card: 230, .lead: 230, .others: 295]
        #expect(SheetFold.stopsAtHalf(card: SheetFold.heights(ends: plain, screen: 874, inset: 34).card, screen: 874, inset: 34))
        // Kamppi's too, with a line of old hours and a row that waits under the way to the list.
        #expect(SheetFold.stopsAtHalf(card: SheetFold.heights(ends: home, screen: 874, inset: 34).card, screen: 874, inset: 34))
        // Counted as the card's height is: without the home indicator's points.
        #expect(abs(SheetFold.half(screen: 874, inset: 34) - (874 * MapMove.halfShare - 34)) < 0.01)
        // A card that ends 60 points under it still leaves room for a stop of its own; one a point taller doesn't.
        let half = SheetFold.half(screen: 874, inset: 34)
        #expect(SheetFold.stopsAtHalf(card: half - 60, screen: 874, inset: 34))
        #expect(!SheetFold.stopsAtHalf(card: half - 59, screen: 874, inset: 34))
        // The largest text sizes: the card's own place is at 60 % of the screen, over the half.
        let tall: [SheetFold.Section: CGFloat] = [.head: 300, .card: 900, .lead: 900, .others: 990]
        #expect(!SheetFold.stopsAtHalf(card: SheetFold.heights(ends: tall, screen: 874, inset: 34).card, screen: 874, inset: 34))
    }

    @Test func aPressOnTheGrabberGoesOnePlaceUpAndFromTheListDownToTheCard() {
        func round(half: Bool) -> [ResultsView.Rest] {
            var place = ResultsView.Rest.peek
            return (0..<4).map { _ in place = place.next(half: half); return place }
        }
        #expect(round(half: true) == [.card, .half, .list, .card])
        #expect(round(half: false) == [.card, .list, .card, .list])
        // Half the screen is no place any more: up from where it was.
        #expect(ResultsView.Rest.half.next(half: false) == .list)
    }

    @Test func theBarNamesTheTownTheNearestThreeAgreeOn() {
        let listings = ListingTests()
        func found(_ towns: [String?]) -> [Found] {
            towns.enumerated().map { index, town in
                var pharmacy = listings.pharmacy("p\(index)", open: [(listings.at(0, 8), listings.at(0, 22))])
                pharmacy.city = town
                return Found(pharmacy: pharmacy, meters: Double(100 * (index + 1)))
            }
        }
        let now = listings.at(0, 12)
        #expect(Listing(found: found(["Helsinki", "Helsinki", "Helsinki", "Espoo"]), now: now).town == "Helsinki")
        // One that names no town says nothing against the others.
        #expect(Listing(found: found(["Helsinki", nil, "Helsinki"]), now: now).town == "Helsinki")
        #expect(Listing(found: found(["Helsinki", "Espoo", "Helsinki"]), now: now).town == nil)
        #expect(Listing(found: found([nil, nil]), now: now).town == nil)
    }

    @Test func theBarsSecondLineAndTheOthersCount() {
        // The time is on the device's clock, which differs between this Mac and CI: the line around it is what is tested.
        let instant = 1_795_384_800 + 20 * 3600 + 26 * 60
        let fi = Texts(.fi), en = Texts(.en)
        #expect(fi.openAt(14, instant) == "14 auki \(fi.format.time(of: instant))")
        #expect(fi.openAt(0, instant) == "Ei yhtään auki \(fi.format.time(of: instant))")
        #expect(en.openAt(2, instant) == "2 open at \(en.format.time(of: instant))")
        #expect(fi.pharmacyCount(19) == "19 apteekkia")
        #expect(fi.pharmacyCount(1) == "1 apteekki")
        #expect(en.pharmacyCount(5) == "5 pharmacies")
        #expect(fi.details("Kampin apteekki") == "Näytä tiedot: Kampin apteekki")
    }
}
