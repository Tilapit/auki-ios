import CoreGraphics
import Testing
@testable import Auki

/// Where the results' sheet rests: under a whole section, in at most 60 % of the screen.
struct SheetFoldTests {
    /// Kamppi on an iPhone 15: the card ends at 250 points, "Muut lähellä" at 298.
    let home: [SheetFold.Section: CGFloat] = [.head: 96, .card: 250, .others: 298]

    @Test func theSheetRestsUnderTheOthersRowWhenEverythingAboveItFits() {
        let heights = SheetFold.heights(ends: home, screen: 852)
        #expect(heights.card == CGFloat(22 + 298 + 8))
        // The lowest place shows the head alone.
        #expect(heights.peek == CGFloat(22 + 96 + 8))
    }

    @Test func overAHomeIndicatorTheSystemCountsTheHeightFromAboveIt() {
        // The sheet's content goes on down through the 34 points: the row ends 12 points above the sheet's edge.
        let heights = SheetFold.heights(ends: home, screen: 852, inset: 34)
        #expect(heights.card == CGFloat(22 + 298 + 12 - 34))
        #expect(heights.peek == CGFloat(22 + 96 + 12 - 34))
    }

    @Test func abroadItRestsUnderTheLastWholeSectionThatFits() {
        // Tallinn: the counter row and the banner come before the others.
        let abroad: [SheetFold.Section: CGFloat] = [.head: 96, .card: 250, .counter: 330, .banner: 640, .others: 688]
        // 60 % of 852 is 511: the banner doesn't fit, the counter row does.
        #expect(SheetFold.heights(ends: abroad, screen: 852).card == CGFloat(22 + 330 + 8))
        // On a taller screen everything fits again.
        #expect(SheetFold.heights(ends: abroad, screen: 1200).card == CGFloat(22 + 688 + 8))
    }

    @Test func aCardTallerThanItsShareStopsAtTheShare() {
        // The largest text sizes: the card alone is taller than 60 % of the screen.
        let tall: [SheetFold.Section: CGFloat] = [.head: 300, .card: 900, .others: 990]
        let heights = SheetFold.heights(ends: tall, screen: 852)
        #expect(heights.card == 511)
        #expect(heights.peek == CGFloat(22 + 300 + 8))
        // And the lowest place is always clearly lower than the card's.
        let short: [SheetFold.Section: CGFloat] = [.head: 140, .card: 150, .others: 198]
        #expect(SheetFold.heights(ends: short, screen: 852).peek == CGFloat(22 + 198 + 8 - 60))
    }

    @Test func beforeAnythingIsMeasuredTheSheetHasAPlaceToStart() {
        let heights = SheetFold.heights(ends: [:], screen: 852)
        #expect(heights.card == 300)
        #expect(heights.peek < heights.card)
    }

    @Test func itAlsoStopsAtHalfTheScreenWhereThatIsClearlyAboveTheCard() {
        // Kamppi, over a home indicator: the card's place is 317 of 874 points, half the screen about 463.
        let card = SheetFold.heights(ends: home, screen: 874, inset: 34).card
        #expect(SheetFold.stopsAtHalf(card: card, screen: 874, inset: 34))
        // Counted as the card's height is: without the home indicator's points.
        #expect(abs(SheetFold.half(screen: 874, inset: 34) - (874 * MapMove.detailsShare - 34)) < 0.01)
        // A card that ends 60 points under it still leaves room for a stop of its own; one a point taller doesn't.
        let half = SheetFold.half(screen: 874, inset: 34)
        #expect(SheetFold.stopsAtHalf(card: half - 60, screen: 874, inset: 34))
        #expect(!SheetFold.stopsAtHalf(card: half - 59, screen: 874, inset: 34))
        // The largest text sizes: the card's own place is at 60 % of the screen, over the half.
        let tall: [SheetFold.Section: CGFloat] = [.head: 300, .card: 900, .others: 990]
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

    @Test func underAPharmacysSheetItIsNeverTallerThanThatSheet() {
        // Abroad with a picked pharmacy's taller card: under the counter row it would stand at 60 %, over the sheet above it.
        let abroad: [SheetFold.Section: CGFloat] = [.head: 96, .card: 330, .counter: 440, .banner: 720, .others: 768]
        #expect(SheetFold.heights(ends: abroad, screen: 874, inset: 34).card == CGFloat(22 + 440 + 12 - 34))
        // Under the sheet: the last whole section that fits in half the screen.
        let under = SheetFold.heights(ends: abroad, screen: 874, inset: 34, share: SheetFold.underDetails)
        #expect(under.card == CGFloat(22 + 330 + 12 - 34))
        #expect(under.card + 34 < 874 * MapMove.detailsShare, "Lower than the pharmacy's sheet over it")
        // At home everything fits both ways.
        #expect(SheetFold.heights(ends: home, screen: 874, inset: 34, share: SheetFold.underDetails).card == SheetFold.heights(ends: home, screen: 874, inset: 34).card)
    }
}
